import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';

/// 笔记编辑页 —— 真实读写 Markdown + 高亮制卡。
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
    final note = await widget.state.readNote(widget.notePath);
    _title = widget.notePath.split('/').last.replaceAll(RegExp(r'\.md$'), '');
    _body.text = note.body;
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
                      ),
                      decoration: InputDecoration(
                        hintText: '开始写 Markdown…\n\n把要背的内容用 ==双等号== 包起来，\n点右上角 ✨ 一键做成闪卡。',
                        hintStyle: TextStyle(color: colors.text3),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '返回 / 右上角 ✓ 都会自动保存到本地 Markdown 文件',
                      style: TextStyle(fontSize: 11, color: colors.text3),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
