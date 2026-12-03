import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';

/// 笔记编辑页 —— 真实读写 Markdown + 底部悬浮工具栏 + 高亮制卡。
class EditorPage extends StatefulWidget {
  const EditorPage({super.key, required this.state, required this.notePath});

  final AppState state;
  final String notePath;

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final TextEditingController _body = TextEditingController();
  String _title = '';
  bool _loaded = false;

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
    final cursor = v.selection.isValid ? v.selection.extentOffset : v.text.length;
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
        _ToolbarAction('h2', Icons.title, '小标题', () => _apply(() => _linePrefix('## '))),
        _ToolbarAction('bold', Icons.format_bold, '加粗', () => _apply(() => _wrapSelection('**', '**'))),
        _ToolbarAction('italic', Icons.format_italic, '倾斜', () => _apply(() => _wrapSelection('*', '*'))),
        _ToolbarAction('strike', Icons.format_strikethrough, '删除线', () => _apply(() => _wrapSelection('~~', '~~'))),
        _ToolbarAction('highlight', Icons.border_color, '高亮', () => _apply(() => _wrapSelection('==', '=='))),
        _ToolbarAction('code', Icons.code, '行内代码', () => _apply(() => _wrapSelection('`', '`'))),
        _ToolbarAction('quote', Icons.format_quote, '引用块', () => _apply(() => _linePrefix('> '))),
        _ToolbarAction('link', Icons.link, '插入链接', () => _apply(() => _wrapSelection('[', '](https://)'))),
        _ToolbarAction('ul', Icons.format_list_bulleted, '无序列表', () => _apply(() => _linePrefix('- '))),
        _ToolbarAction('ol', Icons.format_list_numbered, '有序列表', () => _apply(() => _linePrefix('1. '))),
        _ToolbarAction('todo', Icons.check_box_outlined, '待办事项', () => _apply(() => _linePrefix('- [ ] '))),
        _ToolbarAction('indent', Icons.format_indent_increase, '缩进', () => _apply(() => _linePrefix('\t'))),
        _ToolbarAction('outdent', Icons.format_indent_decrease, '取消缩进', () => _apply(_outdentLine)),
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
                child: Text('自定义工具栏',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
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
    final visible =
        _allActions().where((a) => !_hiddenKeys.contains(a.key)).toList();
    return Container(
      decoration: BoxDecoration(
        color: colors.elev,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            children: [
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
              for (final a in visible)
                IconButton(
                  icon: Icon(a.icon),
                  tooltip: a.tooltip,
                  color: colors.text2,
                  onPressed: a.action,
                ),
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
                  child: Padding(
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
                        hintText: '开始写 Markdown…\n\n把要背的内容用 ==双等号== 包起来，\n点右上角 ✨ 一键做成闪卡。',
                        hintStyle: TextStyle(color: colors.text3),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                _buildToolbar(colors),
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
