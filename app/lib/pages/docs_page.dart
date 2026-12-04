import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import 'database_page.dart';
import 'editor_page.dart';
import 'mindmap_page.dart';

/// 文档页（v1.4）：工作区根目录平铺列表 + 长按拖动排序 + 每行 ⋮ 菜单。
///
/// - 不再固定显示 Notes / Databases / Mindmaps / Attachments 四个目录；
/// - 多维表格、思维导图以单行条目出现（图标区分）；
/// - 新笔记 / 新文件夹直接建在根目录。
/// 把工作区文件树整理成首页平铺条目：
/// - `Attachments/` 不展示；
/// - `Databases/`、`Mindmaps/` 目录本身不展示，里面的 `.md` 拆成单行条目；
/// - 其它根目录条目原样保留。
List<nc.WorkspaceEntry> homeEntriesFromTree(List<nc.WorkspaceEntry> tree) {
  final root = <nc.WorkspaceEntry>[];
  for (final e in tree) {
    if (!e.isFolder) {
      root.add(e);
      continue;
    }
    if (e.name == nc.attachmentsDirName) continue;
    if (e.name == 'Databases' || e.name == 'Mindmaps') {
      final type = e.name == 'Databases'
          ? nc.EntryType.database
          : nc.EntryType.mindmap;
      for (final child in e.children) {
        if (child.name.endsWith('.md')) {
          root.add(
            nc.WorkspaceEntry(
              name: child.name,
              type: type,
              relativePath: child.relativePath,
            ),
          );
        }
      }
      continue;
    }
    root.add(e);
  }
  return root;
}

/// 表格 / 导图条目只支持打开和删除（重命名会丢配套数据）。
bool supportsRenameAndCopy(nc.EntryType type) =>
    type != nc.EntryType.database && type != nc.EntryType.mindmap;

class DocsPage extends StatefulWidget {
  const DocsPage({super.key, required this.state});

  final AppState state;

  @override
  State<DocsPage> createState() => _DocsPageState();
}

class _DocsPageState extends State<DocsPage> {
  /// 首页根层级条目（已按保存的顺序排好）。
  List<nc.WorkspaceEntry> _root = const [];
  final Set<String> _expanded = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final tree = await widget.state.listTree();
    final order = await widget.state.readRootOrder();

    final root = homeEntriesFromTree(tree);

    if (!mounted) return;
    setState(() {
      _root = nc.sortEntriesByOrder(root, order);
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NoteCode')),
      floatingActionButton: FloatingActionButton(
        key: const Key('docs-fab'),
        onPressed: _showCreateMenu,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _refresh,
              child: _root.isEmpty ? _empty() : _list(),
            ),
    );
  }

  Widget _empty() {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    // 用可滚动容器包住，保证下拉刷新可用。
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 120, 24, 24),
      children: [
        Text(
          '还没有内容，点右下角 ＋ 新建',
          key: const Key('docs-empty'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: colors.text2, height: 1.6),
        ),
      ],
    );
  }

  Widget _list() {
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
      itemCount: _root.length,
      buildDefaultDragHandles: false,
      onReorder: _onReorder,
      itemBuilder: (context, i) {
        final e = _root[i];
        return ReorderableDelayedDragStartListener(
          key: ValueKey('root-${e.relativePath}'),
          index: i,
          child: _entryTile(e),
        );
      },
    );
  }

  NoteColors get _colors =>
      Theme.of(context).brightness == Brightness.dark
          ? NoteTheme.darkColors
          : NoteTheme.lightColors;

  IconData _iconFor(nc.WorkspaceEntry e) {
    switch (e.type) {
      case nc.EntryType.database:
        return Icons.table_chart_outlined;
      case nc.EntryType.mindmap:
        return Icons.hub_outlined;
      case nc.EntryType.folder:
        return Icons.folder_outlined;
      default:
        return Icons.description_outlined;
    }
  }

  String _displayName(nc.WorkspaceEntry e) {
    if (e.type == nc.EntryType.database || e.type == nc.EntryType.mindmap) {
      return e.name.replaceAll(RegExp(r'\.md$'), '');
    }
    return e.name;
  }

  Widget _entryTile(nc.WorkspaceEntry e) {
    final colors = _colors;
    final expanded = _expanded.contains(e.relativePath);
    final isFolder = e.isFolder;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () {
            if (isFolder) {
              setState(() {
                expanded
                    ? _expanded.remove(e.relativePath)
                    : _expanded.add(e.relativePath);
              });
            } else {
              _openEntry(e);
            }
          },
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
            child: Row(
              children: [
                SizedBox(
                  width: 18,
                  child: isFolder
                      ? Icon(
                          expanded
                              ? Icons.keyboard_arrow_down
                              : Icons.keyboard_arrow_right,
                          size: 16,
                          color: colors.text3,
                        )
                      : null,
                ),
                const SizedBox(width: 4),
                Icon(_iconFor(e), size: 18, color: colors.text2),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    _displayName(e),
                    style: TextStyle(fontSize: 14.5, color: colors.text),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  key: Key('entry-more-${e.relativePath}'),
                  icon: Icon(Icons.more_vert, size: 18, color: colors.text3),
                  visualDensity: VisualDensity.compact,
                  tooltip: '更多',
                  onPressed: () => _showEntryMenu(e),
                ),
              ],
            ),
          ),
        ),
        if (isFolder && expanded) ..._childTiles(e),
      ],
    );
  }

  List<Widget> _childTiles(nc.WorkspaceEntry folder) {
    final colors = _colors;
    return [
      for (final child in folder.children)
        InkWell(
          onTap: () {
            if (child.isFolder) {
              setState(() {
                _expanded.contains(child.relativePath)
                    ? _expanded.remove(child.relativePath)
                    : _expanded.add(child.relativePath);
              });
            } else {
              _openEntry(child);
            }
          },
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 4, 6),
            child: Row(
              children: [
                Icon(
                  child.isFolder
                      ? Icons.folder_outlined
                      : Icons.description_outlined,
                  size: 16,
                  color: colors.text2,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    child.name,
                    style: TextStyle(fontSize: 14, color: colors.text),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }

  // ── 打开 ──────────────────────────────────────
  Future<void> _onReorder(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final list = List<nc.WorkspaceEntry>.of(_root);
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);
    setState(() => _root = list);
    await widget.state.writeRootOrder(
      list.map((e) => e.relativePath).toList(),
    );
  }

  void _openEntry(nc.WorkspaceEntry e) {
    switch (e.type) {
      case nc.EntryType.database:
        _openDatabase(e);
      case nc.EntryType.mindmap:
        _openMindmap(e);
      case nc.EntryType.folder:
        break;
      default:
        _openNote(e.relativePath);
    }
  }

  void _openNote(String path) {
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => EditorPage(state: widget.state, notePath: path),
          ),
        )
        .then((_) => _refresh());
  }

  void _openDatabase(nc.WorkspaceEntry e) {
    final name = _displayName(e);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DatabasePage(state: widget.state, dbName: name),
      ),
    );
  }

  void _openMindmap(nc.WorkspaceEntry e) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MindmapPage(state: widget.state, name: _displayName(e)),
      ),
    );
  }

  // ── 行内 ⋮ 菜单 ────────────────────────────────
  Future<void> _showEntryMenu(nc.WorkspaceEntry e) async {
    final colors = _colors;
    final isDoc = !supportsRenameAndCopy(e.type);

    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('entry-open'),
              leading: Icon(Icons.open_in_new, color: colors.text2),
              title: const Text('打开'),
              onTap: () => Navigator.pop(ctx, 'open'),
            ),
            if (!isDoc)
              ListTile(
                key: const Key('entry-rename'),
                leading: Icon(Icons.drive_file_rename_outline,
                    color: colors.text2),
                title: const Text('重命名'),
                onTap: () => Navigator.pop(ctx, 'rename'),
              ),
            if (!isDoc)
              ListTile(
                key: const Key('entry-copy'),
                leading: Icon(Icons.copy_outlined, color: colors.text2),
                title: const Text('复制'),
                onTap: () => Navigator.pop(ctx, 'copy'),
              ),
            ListTile(
              key: const Key('entry-delete'),
              leading: Icon(Icons.delete_outline, color: colors.bad),
              title: Text('删除', style: TextStyle(color: colors.bad)),
              onTap: () => Navigator.pop(ctx, 'delete'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;

    switch (action) {
      case 'open':
        _openEntry(e);
      case 'rename':
        await _renameEntry(e);
      case 'copy':
        await _copyEntry(e);
      case 'delete':
        await _deleteEntry(e);
    }
  }

  Future<void> _renameEntry(nc.WorkspaceEntry e) async {
    final name = await promptText(
      context,
      title: '重命名',
      initial: _displayName(e),
    );
    if (name == null || !mounted) return;
    if (name.trim().isEmpty) {
      toast(context, '名称不能为空');
      return;
    }
    try {
      final newRel = await widget.state.renameEntry(e.relativePath, name);
      await _replaceInOrder(e.relativePath, newRel);
      await _refresh();
      if (mounted) toast(context, '已重命名为「$name」');
    } catch (_) {
      if (mounted) toast(context, '重命名失败');
    }
  }

  Future<void> _copyEntry(nc.WorkspaceEntry e) async {
    try {
      final newRel = await widget.state.copyEntry(e.relativePath);
      await _appendToOrder(newRel);
      await _refresh();
      if (mounted) toast(context, '已复制');
    } catch (_) {
      if (mounted) toast(context, '复制失败');
    }
  }

  Future<void> _deleteEntry(nc.WorkspaceEntry e) async {
    final ok = await confirm(
      context,
      '删除',
      '确定删除「${_displayName(e)}」吗？删除后不可恢复。',
    );
    if (!ok || !mounted) return;
    await widget.state.deleteEntry(e.relativePath);
    await _removeFromOrder(e.relativePath);
    await _refresh();
    if (mounted) toast(context, '已删除');
  }

  // ── 首页顺序维护 ───────────────────────────────
  Future<void> _replaceInOrder(String oldRel, String newRel) async {
    final order = List<String>.of(await widget.state.readRootOrder());
    final idx = order.indexOf(oldRel);
    if (idx < 0) return;
    order[idx] = newRel;
    await widget.state.writeRootOrder(order);
  }

  Future<void> _appendToOrder(String rel) async {
    final order = List<String>.of(await widget.state.readRootOrder());
    if (!order.contains(rel)) order.add(rel);
    await widget.state.writeRootOrder(order);
  }

  Future<void> _removeFromOrder(String rel) async {
    final order = List<String>.of(await widget.state.readRootOrder());
    if (!order.contains(rel)) return;
    order.removeWhere((e) => e == rel);
    await widget.state.writeRootOrder(order);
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
              key: const Key('docs-new-note'),
              leading: const Icon(Icons.note_add_outlined),
              title: const Text('新建笔记'),
              onTap: () => Navigator.pop(ctx, 'note'),
            ),
            ListTile(
              key: const Key('docs-new-folder'),
              leading: const Icon(Icons.create_new_folder_outlined),
              title: const Text('新建文件夹'),
              onTap: () => Navigator.pop(ctx, 'folder'),
            ),
            ListTile(
              key: const Key('docs-new-database'),
              leading: const Icon(Icons.table_chart_outlined),
              title: const Text('新建多维表格'),
              onTap: () => Navigator.pop(ctx, 'database'),
            ),
            ListTile(
              key: const Key('docs-new-mindmap'),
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
          if (name == null || name.trim().isEmpty) return;
          final rel = _uniqueRootName('${name.trim()}.md');
          await widget.state.createNote(rel);
          await _appendToOrder(rel);
          await _refresh();
          _openNote(rel);
          break;
        case 'folder':
          final name = await promptText(context, title: '新建文件夹', hint: '文件夹名称');
          if (name == null || name.trim().isEmpty) return;
          final rel = _uniqueRootName(name.trim());
          await widget.state.createFolder(rel);
          await _appendToOrder(rel);
          await _refresh();
          break;
        case 'database':
          final name = await promptText(context, title: '新建多维表格', hint: '表格名称');
          if (name == null || name.trim().isEmpty) return;
          await widget.state.createDatabase(name.trim());
          await _appendToOrder('Databases/${name.trim()}.md');
          await _refresh();
          _openDatabase(
            nc.WorkspaceEntry(
              name: '${name.trim()}.md',
              type: nc.EntryType.database,
              relativePath: 'Databases/${name.trim()}.md',
            ),
          );
          break;
        case 'mindmap':
          final name = await promptText(context, title: '新建思维导图', hint: '导图名称');
          if (name == null || name.trim().isEmpty) return;
          await widget.state.createMindmap(name.trim());
          await _appendToOrder('Mindmaps/${name.trim()}.md');
          await _refresh();
          _openMindmap(
            nc.WorkspaceEntry(
              name: '${name.trim()}.md',
              type: nc.EntryType.mindmap,
              relativePath: 'Mindmaps/${name.trim()}.md',
            ),
          );
          break;
      }
    });
  }

  /// 根目录重名时自动加序号（`名字 (2).md`）。
  String _uniqueRootName(String desired) {
    final taken = _root.map((e) => e.relativePath).toSet();
    if (!taken.contains(desired)) return desired;
    final dot = desired.lastIndexOf('.');
    final ext = dot > 0 ? desired.substring(dot) : '';
    final base = ext.isEmpty ? desired : desired.substring(0, dot);
    var i = 2;
    while (taken.contains('$base ($i)$ext')) {
      i++;
    }
    return '$base ($i)$ext';
  }
}
