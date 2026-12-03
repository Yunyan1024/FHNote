import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';

/// 思维导图页 —— 幕布式大纲编辑 + 整图生成挖空卡。
class MindmapPage extends StatefulWidget {
  const MindmapPage({super.key, required this.state, required this.name});

  final AppState state;
  final String name;

  @override
  State<MindmapPage> createState() => _MindmapPageState();
}

class _MindmapPageState extends State<MindmapPage> {
  final TextEditingController _body = TextEditingController();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final note = await widget.state.readMindmap(widget.name);
    _body.text = note.body;
    if (!mounted) return;
    setState(() => _loaded = true);
  }

  Future<void> _save() => widget.state.writeMindmap(widget.name, _body.text);

  Future<void> _saveAndClose() async {
    await _save();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _makeCards() async {
    final deck = await promptText(
      context,
      title: '整图生成闪卡',
      hint: '卡组名称',
      initial: '默认',
    );
    if (deck == null || deck.isEmpty) return;
    final n = widget.state.makeClozeFromMindmap(
      source: 'Mindmaps/${widget.name}.md',
      deck: deck,
      text: _body.text,
    );
    if (n == 0) {
      toast(context, '没找到挖空节点。在节点文字里用 ==文字== 标出要背的部分。');
      return;
    }
    await widget.state.persistCards();
    if (!mounted) return;
    toast(context, '已生成 $n 张卡到卡组「$deck」');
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
        title: Text(widget.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome_outlined),
            tooltip: '整图生成闪卡',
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
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _body,
                      maxLines: null,
                      expands: true,
                      textAlignVertical: TextAlignVertical.top,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.75,
                        color: colors.text,
                        fontFamily: 'monospace',
                      ),
                      decoration: InputDecoration(
                        hintText: '幕布式大纲：每行一个节点，缩进表示层级。\n\n'
                            '- 中心主题\n  - 分支 1\n    - ==要背的点==\n  - 分支 2\n\n'
                            '把要背的用 ==文字== 包起来，点右上角 ✨ 整图生成闪卡。',
                        hintStyle: TextStyle(color: colors.text3),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
