
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../media_picker.dart';
import '../theme.dart';
import '../util.dart';
import '../video_engine.dart';
import '../widgets/editor_preview.dart';
import '../widgets/media_toolbar.dart';
import 'video_player_page.dart';
import '../platform/local_fs.dart';
import '../platform/caps.dart';

/// 笔记编辑页 —— 真实读写 Markdown + 底部悬浮工具栏 + 高亮制卡 + 预览。
///
/// 「编辑 ⇄ 预览」双模式：编辑是纯源码 TextField，预览把 Markdown 渲染成
/// 图片 / 视频块（见 [EditorPreview]）。
class EditorPage extends StatefulWidget {
  const EditorPage({
    super.key,
    required this.state,
    required this.notePath,
    this.mediaPicker,
    this.videoEngineBuilder,
  });

  final AppState state;
  final String notePath;

  /// 媒体选择器（测试注入假实现；为空时用系统相册）。
  final MediaPicker? mediaPicker;

  /// 视频播放引擎工厂（测试注入假实现；为空时用 video_player）。
  final VideoEngine Function(String url)? videoEngineBuilder;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage>
    with WidgetsBindingObserver {
  final TextEditingController _body = TextEditingController();
  String _title = '';
  bool _loaded = false;

  /// 是否预览模式（true = 渲染视图，false = 源码编辑）。
  bool _preview = false;

  /// 媒体选择器（系统相册或测试注入）。
  late final MediaPicker _picker = widget.mediaPicker ?? GalleryMediaPicker();

  /// 媒体排版侧车（宽度比例 / Live 配对）。
  nc.MediaIndex _mediaIndex = nc.MediaIndex();

  /// 是否处于「在当前文档移动位置」的排序模式。
  bool _sorting = false;

  /// 预览模式下正在就地编辑的块下标（v1.4）。
  int? _editingBlock;

  /// 就地编辑的输入框（内容为该块的 Markdown 源码）。
  final TextEditingController _blockEditor = TextEditingController();

  // 撤销/重做快照栈
  final List<String> _undo = [];
  final List<String> _redo = [];
  String _lastText = '';
  bool _applying = false;

  // ── v0.7.2：自动保存 + 保存状态 ────────────────
  /// 停止输入多久之后自动保存。
  static const Duration _autoSaveDelay = Duration(milliseconds: 600);

  Timer? _autoSave;
  bool _dirty = false;
  bool _saving = false;
  bool _saveFailed = false;

  /// 最后一次真正写进磁盘的正文（判断有没有变化用）。
  String _savedText = '';

  // 被隐藏的工具栏按钮 key
  Set<String> _hiddenKeys = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _body.addListener(_onChanged);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoSave?.cancel();
    // 兜底：系统返回手势/页面被销毁时，没保存的改动也要落盘
    _flushSave();
    _body.removeListener(_onChanged);
    _body.dispose();
    _blockEditor.dispose();
    super.dispose();
  }

  /// 切后台（锁屏、切应用）时先把改动写掉，别赌用户还会回来。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _flushSave();
    }
  }

  /// 预览里点某一块 → 该块原地变成输入框。
  void _startBlockEdit(int index) {
    final blocks = nc.parseMarkdown(_body.text).blocks;
    if (index < 0 || index >= blocks.length) return;
    _commitBlockEdit();
    setState(() {
      _blockEditor.text = blocks[index].raw;
      _editingBlock = index;
    });
  }

  /// 提交就地编辑：把改过的块源码写回正文，重新渲染。
  void _commitBlockEdit() {
    final index = _editingBlock;
    if (index == null) return;
    final newRaw = _blockEditor.text.trimRight();
    final blocks = nc.parseMarkdown(_body.text).blocks;
    if (index < blocks.length && newRaw != blocks[index].raw) {
      _body.text = _replaceBlockRaw(_body.text, blocks, index, newRaw);
    }
    setState(() => _editingBlock = null);
  }

  /// 用新的块源码替换正文里第 [index] 块的原文。
  String _replaceBlockRaw(
    String markdown,
    List<nc.Block> blocks,
    int index,
    String newRaw,
  ) {
    var cursor = 0;
    for (var i = 0; i < blocks.length; i++) {
      final at = markdown.indexOf(blocks[i].raw, cursor);
      if (at < 0) return markdown; // 兜底：找不到就保持原样
      if (i == index) {
        return markdown.substring(0, at) +
            newRaw +
            markdown.substring(at + blocks[i].raw.length);
      }
      cursor = at + blocks[i].raw.length;
    }
    return markdown;
  }

  void _onChanged() {
    if (_applying) return;
    final cur = _body.text;
    if (cur == _lastText) return;
    _undo.add(_lastText);
    if (_undo.length > 200) _undo.removeAt(0);
    _redo.clear();
    _lastText = cur;
    _markDirty();
  }

  /// 有改动就排一次自动保存（停手 600ms 后写盘）。
  void _markDirty() {
    if (_savedText == _body.text) return;
    if (mounted) {
      setState(() => _dirty = true);
    } else {
      _dirty = true;
    }
    _autoSave?.cancel();
    _autoSave = Timer(_autoSaveDelay, () => _save());
  }

  /// 不碰界面状态的落盘（dispose / 切后台用）。
  Future<void> _flushSave() async {
    final text = _body.text;
    if (text == _savedText) return;
    try {
      final note = await widget.state.readNote(widget.notePath);
      await widget.state.writeNote(
        nc.Note(
          path: widget.notePath,
          properties: note.properties,
          body: text,
        ),
      );
      _savedText = text;
    } catch (_) {
      // 这里没法提示用户（页面正在销毁），下次打开还能看到原文
    }
  }

  Future<void> _load() async {
    final note = await widget.state.readNote(widget.notePath);
    _title = widget.notePath.split('/').last.replaceAll(RegExp(r'\.md$'), '');
    _applying = true;
    _body.text = note.body;
    _applying = false;
    _lastText = note.body;
    _savedText = note.body;
    _undo.clear();
    _redo.clear();
    _hiddenKeys = await widget.state.loadHiddenToolbarKeys();
    _mediaIndex = await widget.state.readMediaIndex();
    if (!mounted) return;
    setState(() => _loaded = true);
  }

  /// 保存正文。自动保存、顶栏按钮、返回上一页都走这里。
  Future<void> _save() async {
    _autoSave?.cancel();
    _commitBlockEdit();
    if (_saving) return;
    final text = _body.text;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    try {
      final note = await widget.state.readNote(widget.notePath);
      await widget.state.writeNote(
        nc.Note(
          path: widget.notePath,
          properties: note.properties,
          body: text,
        ),
      );
      _savedText = text;
      if (!mounted) return;
      final stillDirty = _body.text != _savedText;
      setState(() {
        _saving = false;
        _dirty = stillDirty;
      });
      // 保存过程中又敲了字：再排一次
      if (stillDirty) {
        _autoSave?.cancel();
        _autoSave = Timer(_autoSaveDelay, () => _save());
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
    }
  }

  Future<void> _saveAndClose() async {
    await _save();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _makeCards() async {
    final deck = await promptText(
      context,
      title: '把高亮做成闪卡',
      hint: '卡组名称，例如「英语」',
      initial: '默认',
    );
    if (deck == null || deck.isEmpty) return;
    final n = widget.state.makeClozeCards(
      source: widget.notePath,
      deck: deck,
      body: _body.text,
    );
    if (n == 0) {
      toast(context, '没找到高亮。用 ==文字== 把要背的内容包起来，再点制卡。');
      return;
    }
    await widget.state.persistCards();
    if (!mounted) return;
    toast(context, '已生成 $n 张卡到卡组「$deck」');
  }

  // ── 插入图片 / 视频 ───────────────────────────
  Future<void> _pickImage() => _pickAndInsert(video: false);

  Future<void> _pickVideo() => _pickAndInsert(video: true);

  Future<void> _pickAndInsert({required bool video}) async {
    if (_preview) return; // 预览只读
    final picked = video
        ? await _picker.pickVideo()
        : await _picker.pickImage();
    if (picked == null) return; // 用户取消
    final rel = await widget.state.attachMedia(picked.path);
    if (!mounted) return;
    if (rel == null) {
      toast(context, '添加失败：读不到文件或没有写入权限');
      return;
    }

    // Live 实况照片：同目录下若有同名视频，一起复制进附件目录并记住配对关系。
    var live = false;
    if (!video) {
      final pair = nc.findLivePairVideo(
        picked.path,
        exists: fileExistsSync,
      );
      if (pair != null) {
        final videoRel = await widget.state.attachMedia(pair);
        if (!mounted) return;
        if (videoRel != null) {
          _mediaIndex.setLiveVideo(rel, videoRel);
          await _persistMedia();
          if (!mounted) return;
          live = true;
        }
      }
    }

    _insertMedia(rel);
    if (live) {
      toast(context, '已插入 Live 实况照片：${rel.split('/').last}');
    } else {
      toast(context, '已插入 ${video ? '视频' : '图片'}：${rel.split('/').last}');
    }
  }

  /// 在光标处插入 `![](相对路径)`（独占一行，预览时成为媒体块）。
  void _insertMedia(String rel) {
    final v = _body.value;
    final cursor = v.selection.isValid
        ? v.selection.extentOffset
        : v.text.length;
    final before = v.text.substring(0, cursor);
    final snippet =
        '${before.isEmpty || before.endsWith('\n') ? '' : '\n'}![]($rel)\n';
    _apply(() {
      _body.value = TextEditingValue(
        text: v.text.replaceRange(cursor, cursor, snippet),
        selection: TextSelection.collapsed(offset: cursor + snippet.length),
      );
    });
  }

  // ── 媒体工具栏 ───────────────────────────────
  /// 用新正文替换（可撤销）。
  void _applyText(String text) {
    _apply(() {
      _body.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });
  }

  Future<void> _persistMedia() => widget.state.writeMediaIndex(_mediaIndex);

  /// 长按媒体块 → 浮动工具栏。
  Future<void> _onMediaLongPress(String url, Offset globalPosition) async {
    final res = await showMediaToolbar(
      context,
      url: url,
      isVideo: nc.isVideoPath(url),
      globalPosition: globalPosition,
      currentWidth: _mediaIndex.widthOf(url),
    );
    if (res == null || !mounted) return;

    switch (res.action) {
      case MediaAction.play:
        toast(context, '视频播放器在下一阶段（P10）接入');
        break;
      case MediaAction.copy:
        final (out, ok) = nc.duplicateMediaLine(_body.text, url);
        if (ok) {
          _applyText(out);
          toast(context, '已复制一份媒体');
        }
        break;
      case MediaAction.delete:
        final (out, ok) = nc.removeMediaLine(_body.text, url);
        if (ok) {
          _applyText(out);
          // 正文里没有引用了才清掉侧车记录（附件文件保留，交给附件管理）
          if (nc.findMediaLines(out, url).isEmpty) {
            _mediaIndex.remove(url);
            await _persistMedia();
          }
          if (mounted) toast(context, '已删除媒体（附件文件保留）');
        }
        break;
      case MediaAction.moveToOtherNote:
        await _moveMediaToOtherNote(url);
        break;
      case MediaAction.moveInDoc:
        setState(() => _sorting = true);
        toast(context, '拖动每块左侧 ⠿ 调整位置，完成后点「完成」');
        break;
      case MediaAction.width:
        final w = res.width;
        if (w == null) return;
        setState(() => _mediaIndex.setWidth(url, w));
        await _persistMedia();
        break;
    }
  }

  /// 把媒体移到另一篇文档末尾。
  Future<void> _moveMediaToOtherNote(String url) async {
    final all = await widget.state.listNotePaths();
    if (!mounted) return;
    final targets = all.where((p) => p != widget.notePath).toList();
    if (targets.isEmpty) {
      toast(context, '没有其他文档，先去「文档」新建一篇笔记');
      return;
    }
    final target = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('移动到哪篇文档？'),
        children: [
          for (final p in targets)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(p),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(p, style: const TextStyle(fontSize: 14)),
              ),
            ),
        ],
      ),
    );
    if (target == null || !mounted) return;

    final note = await widget.state.readNote(target);
    final appended = nc.insertMediaLine(note.body, url);
    await widget.state.writeNote(
      nc.Note(path: target, properties: note.properties, body: appended),
    );
    if (!mounted) return;

    final (out, ok) = nc.removeMediaLine(_body.text, url);
    if (!ok) return;
    _applyText(out);
    toast(context, '已移动到「${target.split('/').last}」');
  }

  /// 排序模式里拖动后：按源码块拼回正文。
  void _onBlocksReordered(List<String> raws) {
    final text = raws.join('\n\n');
    if (text == _body.text) return;
    _applyText(text);
  }

  // ── 撤销 / 重做 ─────────────────────────────
  void _undoAction() {
    if (_undo.isEmpty) return;
    _redo.add(_body.text);
    final prev = _undo.removeLast();
    _applying = true;
    _body.text = prev;
    _body.selection = TextSelection.collapsed(offset: prev.length);
    _applying = false;
    _lastText = prev;
    setState(() {});
  }

  void _redoAction() {
    if (_redo.isEmpty) return;
    _undo.add(_body.text);
    final next = _redo.removeLast();
    _applying = true;
    _body.text = next;
    _body.selection = TextSelection.collapsed(offset: next.length);
    _applying = false;
    _lastText = next;
    setState(() {});
  }

  // ── Markdown 操作（直接改 _body.value） ─────
  void _wrapSelection(String open, String close) {
    final v = _body.value;
    final sel = v.selection;
    final start = sel.isValid ? sel.start : v.text.length;
    final end = sel.isValid ? sel.end : v.text.length;
    final collapsed = start == end;
    final selected = v.text.substring(start, end);
    final newText = v.text.replaceRange(start, end, '$open$selected$close');
    final cursor = collapsed
        ? start + open.length
        : start + open.length + selected.length + close.length;
    _body.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor),
    );
  }

  int _lineStartAt(int offset) {
    if (offset <= 0) return 0;
    final idx = _body.text.lastIndexOf('\n', offset - 1);
    return idx + 1;
  }

  void _linePrefix(String prefix) {
    final v = _body.value;
    final cursor = v.selection.isValid ? v.selection.start : v.text.length;
    final ls = _lineStartAt(cursor);
    final newText = v.text.replaceRange(ls, ls, prefix);
    _body.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: ls + prefix.length),
    );
  }

  void _outdentLine() {
    final v = _body.value;
    final cursor = v.selection.isValid ? v.selection.start : v.text.length;
    final ls = _lineStartAt(cursor);
    final rest = v.text.substring(ls);
    if (rest.startsWith('\t')) {
      _body.value = TextEditingValue(
        text: v.text.replaceRange(ls, ls + 1, ''),
        selection: TextSelection.collapsed(offset: ls),
      );
    } else if (rest.startsWith('  ')) {
      _body.value = TextEditingValue(
        text: v.text.replaceRange(ls, ls + 2, ''),
        selection: TextSelection.collapsed(offset: ls),
      );
    }
  }

  void _insertHr() {
    final v = _body.value;
    final cursor = v.selection.isValid
        ? v.selection.extentOffset
        : v.text.length;
    final newText = v.text.replaceRange(cursor, cursor, '\n---\n');
    _body.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor + 5),
    );
  }

  // 包一层「可撤销」：先压快照，再改文本。
  void _apply(VoidCallback mutate) {
    _undo.add(_body.text);
    if (_undo.length > 200) _undo.removeAt(0);
    _redo.clear();
    _applying = true;
    mutate();
    _lastText = _body.text;
    _applying = false;
    setState(() {});
  }

  List<_ToolbarAction> _allActions() => [
    // 网页版没有相册与本地视频（F-87）
    if (supportsLocalMedia) ...[
      _ToolbarAction('image', Icons.image_outlined, '插入图片', _pickImage),
      _ToolbarAction('video', Icons.movie_outlined, '插入视频', _pickVideo),
    ],
    _ToolbarAction(
      'h2',
      Icons.title,
      '小标题',
      () => _apply(() => _linePrefix('## ')),
    ),
    _ToolbarAction(
      'bold',
      Icons.format_bold,
      '加粗',
      () => _apply(() => _wrapSelection('**', '**')),
    ),
    _ToolbarAction(
      'italic',
      Icons.format_italic,
      '倾斜',
      () => _apply(() => _wrapSelection('*', '*')),
    ),
    _ToolbarAction(
      'strike',
      Icons.format_strikethrough,
      '删除线',
      () => _apply(() => _wrapSelection('~~', '~~')),
    ),
    _ToolbarAction(
      'highlight',
      Icons.border_color,
      '高亮',
      () => _apply(() => _wrapSelection('==', '==')),
    ),
    _ToolbarAction(
      'code',
      Icons.code,
      '行内代码',
      () => _apply(() => _wrapSelection('`', '`')),
    ),
    _ToolbarAction(
      'quote',
      Icons.format_quote,
      '引用块',
      () => _apply(() => _linePrefix('> ')),
    ),
    _ToolbarAction(
      'link',
      Icons.link,
      '插入链接',
      () => _apply(() => _wrapSelection('[', '](https://)')),
    ),
    _ToolbarAction(
      'ul',
      Icons.format_list_bulleted,
      '无序列表',
      () => _apply(() => _linePrefix('- ')),
    ),
    _ToolbarAction(
      'ol',
      Icons.format_list_numbered,
      '有序列表',
      () => _apply(() => _linePrefix('1. ')),
    ),
    _ToolbarAction(
      'todo',
      Icons.check_box_outlined,
      '待办事项',
      () => _apply(() => _linePrefix('- [ ] ')),
    ),
    _ToolbarAction(
      'indent',
      Icons.format_indent_increase,
      '缩进',
      () => _apply(() => _linePrefix('\t')),
    ),
    _ToolbarAction(
      'outdent',
      Icons.format_indent_decrease,
      '取消缩进',
      () => _apply(_outdentLine),
    ),
    _ToolbarAction('hr', Icons.horizontal_rule, '分割线', () => _apply(_insertHr)),
  ];

  Future<void> _showToolbarSettings() async {
    final actions = _allActions();
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  '自定义工具栏',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
              for (final a in actions)
                SwitchListTile(
                  title: Text(a.tooltip),
                  value: !_hiddenKeys.contains(a.key),
                  onChanged: (on) => setModalState(() {
                    if (on) {
                      _hiddenKeys.remove(a.key);
                    } else {
                      _hiddenKeys.add(a.key);
                    }
                  }),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted) return;
    setState(() {}); // 先立即刷新工具栏
    await widget.state.saveHiddenToolbarKeys(_hiddenKeys); // 再后台持久化
  }

  /// 排序模式提示条。
  Widget _buildSortBar(NoteColors colors) {
    return Material(
      color: colors.accent.withValues(alpha: 0.14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        child: Row(
          children: [
            Icon(Icons.swap_vert, size: 16, color: colors.accent2),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '拖动每块左侧 ⠿ 调整位置',
                style: TextStyle(fontSize: 12.5, color: colors.text2),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _sorting = false),
              child: const Text('完成'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolbar(NoteColors colors) {
    final visible = _allActions()
        .where((a) => !_hiddenKeys.contains(a.key))
        .toList();
    return Container(
      decoration: BoxDecoration(
        color: colors.elev,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52,
          child: Row(
            children: [
              // 撤销 / 重做固定在左侧
              IconButton(
                icon: const Icon(Icons.undo),
                tooltip: '撤销',
                color: colors.text2,
                onPressed: _undo.isEmpty ? null : _undoAction,
              ),
              IconButton(
                icon: const Icon(Icons.redo),
                tooltip: '重做',
                color: colors.text2,
                onPressed: _redo.isEmpty ? null : _redoAction,
              ),
              // 中间格式化按钮可横向滚动
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Row(
                    children: [
                      for (final a in visible)
                        IconButton(
                          icon: Icon(a.icon),
                          tooltip: a.tooltip,
                          color: colors.text2,
                          onPressed: a.action,
                        ),
                    ],
                  ),
                ),
              ),
              // 设置固定在右侧，永远可见
              IconButton(
                icon: const Icon(Icons.settings),
                tooltip: '工具栏设置',
                color: colors.text2,
                onPressed: _showToolbarSettings,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 顶栏保存状态：未保存 / 保存中… / 已保存 / 保存失败（点一下重试）。
  Widget _saveStatus(NoteColors colors) {
    late final String label;
    late final Color color;
    if (_saveFailed) {
      label = '保存失败';
      color = colors.bad;
    } else if (_saving) {
      label = '保存中…';
      color = colors.text3;
    } else if (_dirty) {
      label = '未保存';
      color = colors.warn;
    } else {
      label = '已保存';
      color = colors.good;
    }
    return InkWell(
      key: const Key('editor-save-status'),
      onTap: _saveFailed ? () => _save() : null,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 4),
            Text(
              label,
              key: const Key('editor-save-status-text'),
              style: TextStyle(fontSize: 11, color: color),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _saveAndClose,
        ),
        title: Text(_title),
        actions: [
          _saveStatus(colors),
          IconButton(
            icon: Icon(
              _preview ? Icons.edit_outlined : Icons.visibility_outlined,
            ),
            tooltip: _preview ? '编辑' : '预览',
            onPressed: _loaded
                ? () {
                    _commitBlockEdit();
                    setState(() {
                      _preview = !_preview;
                      if (!_preview) _sorting = false;
                    });
                  }
                : null,
          ),
          IconButton(
            icon: const Icon(Icons.auto_awesome_outlined),
            tooltip: '把 ==高亮== 做成闪卡',
            onPressed: _makeCards,
          ),
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: '保存',
            onPressed: () async {
              await _save();
              if (mounted) toast(context, '已保存');
            },
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_preview && _sorting) _buildSortBar(colors),
                Expanded(
                  child: _preview
                      ? EditorPreview(
                          state: widget.state,
                          markdown: _body.text,
                          mediaWidths: _mediaIndex.widths,
                          liveVideos: _mediaIndex.liveVideos,
                          sortMode: _sorting,
                          onOpenVideo: (url) => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => VideoPlayerPage(
                                state: widget.state,
                                url: url,
                                engine: widget.videoEngineBuilder?.call(url),
                              ),
                            ),
                          ),
                          onMediaLongPress: _onMediaLongPress,
                          onMediaWidthChanged: (url, f) =>
                              setState(() => _mediaIndex.setWidth(url, f)),
                          onMediaWidthChangeEnd: _persistMedia,
                          onBlocksReordered: _onBlocksReordered,
                          editingIndex: _editingBlock,
                          editingController: _blockEditor,
                          onBlockTap: _sorting ? null : _startBlockEdit,
                          onEditDone: _commitBlockEdit,
                        )
                      : Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: TextField(
                            controller: _body,
                            maxLines: null,
                            expands: true,
                            textAlignVertical: TextAlignVertical.top,
                            style: TextStyle(
                              fontSize: 15,
                              height: 1.75,
                              color: colors.text,
                            ),
                            decoration: InputDecoration(
                              hintText: '开始写 Markdown…\n\n把要背的内容用 ==双等号== 包起来，\n点右上角 ✨ 一键做成闪卡。\n点工具栏的图片按钮可以插入图片。',
                              hintStyle: TextStyle(color: colors.text3),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                ),
                if (!_preview) _buildToolbar(colors),
              ],
            ),
    );
  }
}

/// 工具栏按钮描述。
class _ToolbarAction {
  const _ToolbarAction(this.key, this.icon, this.tooltip, this.action);

  final String key;
  final IconData icon;
  final String tooltip;
  final VoidCallback action;
}
