import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../media_picker.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/editor_preview.dart';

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
  });

  final AppState state;
  final String notePath;

  /// 媒体选择器（测试注入假实现；为空时用系统相册）。
  final MediaPicker? mediaPicker;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final TextEditingController _body = TextEditingController();
  String _title = '';
  bool _loaded = false;

  /// 是否预览模式（true = 渲染视图，false = 源码编辑）。
  bool _preview = false;

  /// 媒体选择器（系统相册或测试注入）。
  late final MediaPicker _picker = widget.mediaPicker ?? GalleryMediaPicker();

  // 撤销/重做快照栈
  final List<String> _undo = [];
  final List<String> _redo = [];
  String _lastText = '';
  bool _applying = false;

  // 被隐藏的工具栏按钮 key
  Set<String> _hiddenKeys = {};

  @override
  void initState() {
    super.initState();
    _body.addListener(_onChanged);
    _load();
  }

  @override
  void dispose() {
    _body.removeListener(_onChanged);
    _body.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (_applying) return;
    final cur = _body.text;
    if (cur == _lastText) return;
    _undo.add(_lastText);
    if (_undo.length > 200) _undo.removeAt(0);
    _redo.clear();
    _lastText = cur;
  }

  Future<void> _load() async {
    final note = await widget.state.readNote(widget.notePath);
    _title = widget.notePath.split('/').last.replaceAll(RegExp(r'\.md$'), '');
    _applying = true;
    _body.text = note.body;
    _applying = false;
    _lastText = note.body;
    _undo.clear();
    _redo.clear();
    _hiddenKeys = await widget.state.loadHiddenToolbarKeys();
    if (!mounted) return;
    setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final note = await widget.state.readNote(widget.notePath);
    await widget.state.writeNote(
      nc.Note(
        path: widget.notePath,
        properties: note.properties,
        body: _body.text,
      ),
    );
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
    _insertMedia(rel);
    toast(context, '已插入 ${video ? '视频' : '图片'}：${rel.split('/').last}');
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
    _ToolbarAction('image', Icons.image_outlined, '插入图片', _pickImage),
    _ToolbarAction('video', Icons.movie_outlined, '插入视频', _pickVideo),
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
          IconButton(
            icon: Icon(
              _preview ? Icons.edit_outlined : Icons.visibility_outlined,
            ),
            tooltip: _preview ? '编辑' : '预览',
            onPressed: _loaded
                ? () => setState(() => _preview = !_preview)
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
                Expanded(
                  child: _preview
                      ? EditorPreview(
                          state: widget.state,
                          markdown: _body.text,
                          onOpenVideo: (url) =>
                              toast(context, '视频播放器在下一阶段（P10）接入'),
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
