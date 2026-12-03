import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import 'database_page.dart';
import 'editor_page.dart';
import 'mindmap_page.dart';

/// 文档页 —— 真实文件树 + 新建/删除。
class DocsPage extends StatefulWidget {
  const DocsPage({super.key, required this.state});

  final AppState state;

  @override
  State<DocsPage> createState() => _DocsPageState();
}

class _DocsPageState extends State<DocsPage> {
  List<nc.WorkspaceEntry> _entries = const [];
  final Set<String> _expanded = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final tree = await widget.state.listTree();
    if (!mounted) return;
    setState(() {
      _entries = tree;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NoteCode')),
      floatingActionButton: FloatingActionButton(
        onPressed: _showCreateMenu,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
                children: _entries.isEmpty
                    ? const [Center(child: Text('还没有内容，点右下角 + 新建'))]
                    : _buildList(_entries, 0),
              ),
            ),
    );
  }

  List<Widget> _buildList(List<nc.WorkspaceEntry> entries, int depth) {
    final widgets = <Widget>[];
    for (final e in entries) {
      if (e.isFolder) {
        if (e.relativePath.startsWith('Databases/')) {
          widgets.add(_leaf(
            icon: Icons.table_chart_outlined,
            name: e.name,
            depth: depth,
            onTap: () => _openDatabase(e.name),
            onLongPress: () => _delete(e.relativePath),
          ));
        } else {
          final expanded = _expanded.contains(e.relativePath);
          widgets.add(_folderRow(e, depth, expanded));
          if (expanded) widgets.addAll(_buildList(e.children, depth + 1));
        }
      } else {
        if (e.relativePath.startsWith('Databases/')) continue;
        if (e.relativePath.startsWith('Mindmaps/')) {
          final name = e.name.replaceAll(RegExp(r'\.md$'), '');
          widgets.add(_leaf(
            icon: Icons.hub_outlined,
            name: name,
            depth: depth,
            onTap: () => _openMindmap(name),
            onLongPress: () => _delete(e.relativePath),
          ));
        } else {
          widgets.add(_leaf(
            icon: Icons.description_outlined,
            name: e.name,
            depth: depth,
            onTap: () => _openNote(e.relativePath),
            onLongPress: () => _delete(e.relativePath),
          ));
        }
      }
    }
    return widgets;
  }

  Widget _folderRow(nc.WorkspaceEntry e, int depth, bool expanded) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return _row(
      depth: depth,
      colors: colors,
      icon: expanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_right,
      leading: Icons.folder_outlined,
      name: e.name,
      onTap: () => setState(() {
        expanded ? _expanded.remove(e.relativePath) : _expanded.add(e.relativePath);
      }),
      onLongPress: () => _delete(e.relativePath),
    );
  }

  Widget _leaf({
    required IconData icon,
    required String name,
    required int depth,
    required VoidCallback onTap,
    required VoidCallback onLongPress,
  }) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return _row(
      depth: depth,
      colors: colors,
      leading: icon,
      name: name,
      onTap: onTap,
      onLongPress: onLongPress,
    );
  }

  Widget _row({
    required int depth,
    required NoteColors colors,
    required String name,
    required VoidCallback onTap,
    required VoidCallback onLongPress,
    IconData? icon,
    IconData? leading,
  }) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: EdgeInsets.only(
          left: 8.0 + depth * 20.0,
          right: 8,
          top: 10,
          bottom: 10,
        ),
        child: Row(
          children: [
            if (icon != null)
              Icon(icon, size: 16, color: colors.text3)
            else
              const SizedBox(width: 16),
            const SizedBox(width: 6),
            Icon(leading, size: 18, color: colors.text2),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                name,
                style: TextStyle(fontSize: 14.5, color: colors.text),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── 打开 ──────────────────────────────────────
  void _openNote(String path) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EditorPage(state: widget.state, notePath: path),
      ),
    ).then((_) => _refresh());
  }

  void _openDatabase(String name) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DatabasePage(state: widget.state, dbName: name),
      ),
    );
  }

  void _openMindmap(String name) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MindmapPage(state: widget.state, name: name),
      ),
    );
  }

  // ── 删除 ──────────────────────────────────────
  Future<void> _delete(String relPath) async {
    final ok = await confirm(context, '删除', '确定删除「$relPath」吗？不可恢复。');
    if (!ok) return;
    await widget.state.deleteEntry(relPath);
    _refresh();
  }

  // ── 新建菜单 ──────────────────────────────────
  void _showCreateMenu() {
    showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.note_add_outlined),
              title: const Text('新建笔记'),
              onTap: () => Navigator.pop(ctx, 'note'),
            ),
            ListTile(
              leading: const Icon(Icons.create_new_folder_outlined),
              title: const Text('新建文件夹'),
              onTap: () => Navigator.pop(ctx, 'folder'),
            ),
            ListTile(
              leading: const Icon(Icons.table_chart_outlined),
              title: const Text('新建多维表格'),
              onTap: () => Navigator.pop(ctx, 'database'),
            ),
            ListTile(
              leading: const Icon(Icons.hub_outlined),
              title: const Text('新建思维导图'),
              onTap: () => Navigator.pop(ctx, 'mindmap'),
            ),
          ],
        ),
      ),
    ).then((kind) async {
      if (kind == null) return;
      switch (kind) {
        case 'note':
          final name = await promptText(context, title: '新建笔记', hint: '笔记名称');
          if (name == null || name.isEmpty) return;
          await widget.state.createNote('Notes/$name.md');
          _refresh();
          _openNote('Notes/$name.md');
          break;
        case 'folder':
          final name = await promptText(context, title: '新建文件夹', hint: '文件夹名称');
          if (name == null || name.isEmpty) return;
          await widget.state.createFolder('Notes/$name');
          _refresh();
          break;
        case 'database':
          final name = await promptText(context, title: '新建多维表格', hint: '表格名称');
          if (name == null || name.isEmpty) return;
          await widget.state.createDatabase(name);
          _refresh();
          _openDatabase(name);
          break;
        case 'mindmap':
          final name = await promptText(context, title: '新建思维导图', hint: '导图名称');
          if (name == null || name.isEmpty) return;
          await widget.state.createMindmap(name);
          _refresh();
          _openMindmap(name);
          break;
      }
    });
  }
}
