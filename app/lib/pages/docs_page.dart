import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import 'database_page.dart';
import 'editor_page.dart';
import 'mindmap_page.dart';

/// 文档页（v0.7）：根目录平铺 + 进入文件夹子页面 + 每行 ⋮ + 排序模式。
///
/// - 首页是工作区根目录，条目平铺，不用固定四层目录；
/// - 点文件夹 **进入子页面**（面包屑逐层进出），子条目一样有 ⋮ 菜单；
/// - 新建落在**当前所在文件夹**；
/// - 默认按「最近动过」排序（`.notecode/recent.json`），点右上角 ⇅ 进排序模式可手拖动，
///   拖过之后以手排顺序为准（写入 `.notecode/order.json`）。
///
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
        // 真机布局里一个表格是 `Databases/<名字>/_schema.md`（文件夹 + 侧车），
        // 老布局是 `Databases/<名字>.md`；两种都要在首页占一行（F-106）。
        if (child.name.endsWith('.md') || child.isFolder) {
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
  /// 完整文件树（根条目带 children）。
  List<nc.WorkspaceEntry> _tree = const [];

  /// 当前所在目录（相对路径，'' = 根目录）。
  String _dir = '';

  /// 手排顺序（order.json）。
  List<String> _order = const [];

  /// 最近动过的时间表（recent.json）。
  Map<String, int> _recent = const {};

  /// 'auto'（默认按最近修改）/ 'manual'（手拖动过）。
  String _sortMode = 'auto';

  /// 是否处于「排序模式」（点 ⇅ 进入，进来就能直接拖）。
  bool _sorting = false;

  bool _loading = true;

  // ── v0.7.1：搜索 / 类型筛选 / 最近打开 ─────────
  final TextEditingController _search = TextEditingController();
  String _query = '';
  String _filter = '全部';
  Map<String, String> _bodies = const {};
  bool _bodiesLoaded = false;

  /// 搜索结果：查询词或类型筛选变化时按需重算（只过滤内存里的正文，不重复读盘）。
  List<nc.NoteHit> get _hits => _computeHits();

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final tree = await widget.state.listTree();
    final order = await widget.state.readRootOrder();
    final recent = await widget.state.readRecent();
    final mode = await widget.state.readSortMode();
    if (!mounted) return;
    setState(() {
      _tree = tree;
      _order = order;
      _recent = recent;
      _sortMode = mode;
      _loading = false;
      // 当前目录被删掉 / 改名后回到根目录，避免停在不存在的地方
      if (_dir.isNotEmpty && _findEntry(_tree, _dir) == null) _dir = '';
    });
  }

  // ── 目录与条目 ─────────────────────────────────
  nc.WorkspaceEntry? _findEntry(List<nc.WorkspaceEntry> list, String rel) {
    for (final e in list) {
      if (e.relativePath == rel) return e;
      final hit = _findEntry(e.children, rel);
      if (hit != null) return hit;
    }
    return null;
  }

  List<nc.WorkspaceEntry> _entriesAt(String dir) {
    if (dir.isEmpty) return homeEntriesFromTree(_tree);
    return _findEntry(_tree, dir)?.children ?? const [];
  }

  /// 手排过（或选过 manual）就按 order.json；否则按最近动过。
  bool get _manual => _sortMode == 'manual' || _order.isNotEmpty;

  List<nc.WorkspaceEntry> get _entries {
    final raw = _entriesAt(_dir);
    return _manual
        ? nc.sortEntriesByOrder(raw, _order)
        : nc.sortEntriesByRecent(raw, _recent);
  }

  String get _title => _dir.isEmpty ? 'NoteCode' : _dir.split('/').last;

  NoteColors get _colors =>
      Theme.of(context).brightness == Brightness.dark
      ? NoteTheme.darkColors
      : NoteTheme.lightColors;

  void _enter(nc.WorkspaceEntry e) => setState(() => _dir = e.relativePath);

  void _goUp() {
    if (_dir.isEmpty) return;
    final i = _dir.lastIndexOf('/');
    setState(() => _dir = i < 0 ? '' : _dir.substring(0, i));
  }

  void _goTo(String rel) => setState(() => _dir = rel);

  // ── 界面 ──────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final canSort = _dir.isEmpty;
    return PopScope(
      canPop: _dir.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goUp();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _dir.isEmpty
              ? null
              : IconButton(
                  key: const Key('docs-up'),
                  icon: const Icon(Icons.arrow_back),
                  tooltip: '上一层',
                  onPressed: _goUp,
                ),
          title: Text(_title),
          actions: [
            if (_sorting)
              TextButton(
                key: const Key('docs-sort-done'),
                onPressed: () => setState(() => _sorting = false),
                child: const Text('完成'),
              )
            else if (canSort)
              IconButton(
                key: const Key('docs-sort'),
                icon: const Icon(Icons.swap_vert),
                tooltip: '排序',
                onPressed: () => setState(() => _sorting = true),
              ),
          ],
        ),
        floatingActionButton: _sorting
            ? null
            : FloatingActionButton(
                key: const Key('docs-fab'),
                onPressed: _showCreateMenu,
                child: const Icon(Icons.add),
              ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  _searchBar(_colors),
                  _filterChips(_colors),
                  if (_dir.isNotEmpty && _query.isEmpty) _breadcrumb(_colors),
                  if (_sorting) _sortBar(_colors),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _refresh,
                      child: _query.isEmpty ? _body() : _resultList(),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _breadcrumb(NoteColors colors) {
    final segs = <(String rel, String label)>[('', 'NoteCode')];
    var acc = '';
    for (final part in _dir.split('/')) {
      acc = acc.isEmpty ? part : '$acc/$part';
      segs.add((acc, part));
    }
    // 太深就省略中间，只留根 + 上一级 + 当前
    final shown = segs.length <= 3
        ? segs
        : <(String, String)>[segs.first, ('-', '…'), ...segs.sublist(segs.length - 2)];

    return Container(
      height: 34,
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border, width: 0.6)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    '/',
                    style: TextStyle(fontSize: 12, color: colors.text3),
                  ),
                ),
              InkWell(
                key: Key('crumb-${shown[i].$1}'),
                onTap: shown[i].$1 == '-' ? null : () => _goTo(shown[i].$1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 6,
                  ),
                  child: Text(
                    shown[i].$2,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: i == shown.length - 1
                          ? colors.text
                          : colors.accent2,
                      fontWeight: i == shown.length - 1
                          ? FontWeight.w600
                          : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sortBar(NoteColors colors) {
    return Material(
      color: colors.accent.withValues(alpha: 0.14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 7, 10, 7),
        child: Row(
          children: [
            Icon(Icons.swap_vert, size: 16, color: colors.accent2),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '拖动 ⠿ 调整顺序，完成后按这个顺序显示',
                style: TextStyle(fontSize: 12, color: colors.text2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final colors = _colors;
    final all = _entries;
    final entries = all.where((e) => _typePasses(_typeOf(e))).toList();
    final recent = _recentSection(colors);
    if (entries.isEmpty && recent.isEmpty) return _empty();
    if (entries.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
        children: recent,
      );
    }
    if (_sorting) return _sortable(entries);
    final header = recent;
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
      itemCount: entries.length + header.length,
      itemBuilder: (context, i) {
        if (i < header.length) return header[i];
        return _row(entries[i - header.length], sortable: false);
      },
    );
  }

  /// 条目类型（chips 筛选用）。
  String _typeOf(nc.WorkspaceEntry e) {
    switch (e.type) {
      case nc.EntryType.database:
        return '表格';
      case nc.EntryType.mindmap:
        return '导图';
      default:
        return '笔记';
    }
  }

  /// 搜索结果路径的类型：表格 / 导图按所在目录判断，其余算笔记。
  String _typeOfPath(String path) {
    if (path.startsWith('Databases/')) return '表格';
    if (path.startsWith('Mindmaps/')) return '导图';
    return '笔记';
  }

  /// 当前类型筛选是否放行 [type]。
  bool _typePasses(String type) => _filter == '全部' || _filter == type;

  // ── v0.7.1：搜索 ───────────────────────────────
  Widget _searchBar(NoteColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: TextField(
        key: const Key('docs-search'),
        controller: _search,
        onChanged: _onQueryChanged,
        style: TextStyle(fontSize: 13.5, color: colors.text),
        decoration: InputDecoration(
          isDense: true,
          hintText: '搜索标题和正文',
          hintStyle: TextStyle(fontSize: 13, color: colors.text3),
          prefixIcon: Icon(Icons.search, size: 18, color: colors.text3),
          prefixIconConstraints: const BoxConstraints(minWidth: 34),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  key: const Key('docs-search-clear'),
                  icon: Icon(Icons.close, size: 16, color: colors.text3),
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    _search.clear();
                    _onQueryChanged('');
                  },
                ),
          filled: true,
          fillColor: colors.elev,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: colors.border, width: 0.6),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: colors.border, width: 0.6),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: colors.accent2, width: 0.9),
          ),
        ),
      ),
    );
  }

  void _onQueryChanged(String v) {
    setState(() => _query = v);
    // 第一次搜索才把全库正文读进内存，之后只过滤不算盘。
    if (v.trim().isNotEmpty && !_bodiesLoaded) _ensureBodies();
  }

  Future<void> _ensureBodies() async {
    if (_bodiesLoaded) return;
    _bodiesLoaded = true; // 防重入
    final paths = await widget.state.listNotePaths();
    final map = <String, String>{};
    for (final p in paths) {
      map[p] = (await widget.state.readNote(p)).body;
    }
    if (!mounted) return;
    setState(() => _bodies = map);
  }

  List<nc.NoteHit> _computeHits() {
    if (_query.trim().isEmpty) return const [];
    return nc
        .searchNotes(_bodies, _query)
        .where((h) => _typePasses(_typeOfPath(h.path)))
        .toList();
  }

  Widget _resultList() {
    final colors = _colors;
    final hits = _hits;
    if (hits.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 64, 24, 24),
        children: [
          Center(
            child: Text(
              '没找到「${_query.trim()}」',
              key: const Key('docs-search-empty'),
              style: TextStyle(fontSize: 13, color: colors.text3),
            ),
          ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 96),
      itemCount: hits.length,
      itemBuilder: (context, i) => _hitRow(hits[i]),
    );
  }

  Widget _hitRow(nc.NoteHit hit) {
    final colors = _colors;
    final parent = nc.noteParentOf(hit.path);
    return InkWell(
      key: Key('search-hit-${hit.path}'),
      borderRadius: BorderRadius.circular(6),
      onTap: () => _openNote(hit.path),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  hit.titleMatch ? Icons.description : Icons.subject,
                  size: 15,
                  color: hit.titleMatch ? colors.accent2 : colors.text3,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    nc.noteTitleOf(hit.path),
                    style: TextStyle(
                      fontSize: 14,
                      color: colors.text,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (hit.snippet.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 3, left: 22),
                child: Text(
                  hit.snippet,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: colors.text2),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 22),
              child: Text(
                parent.isEmpty ? '根目录' : parent,
                style: TextStyle(fontSize: 11, color: colors.text3),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── v0.7.1：类型筛选 ───────────────────────────
  Widget _filterChips(NoteColors colors) {
    const types = ['全部', '笔记', '表格', '导图'];
    return SizedBox(
      height: 38,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
        child: Row(
          children: [
            for (final t in types)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _chip(colors, t),
              ),
          ],
        ),
      ),
    );
  }

  Widget _chip(NoteColors colors, String t) {
    final on = _filter == t;
    return InkWell(
      key: Key('docs-filter-$t'),
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _filter = t),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: on ? colors.accent.withValues(alpha: 0.18) : colors.elev,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: on ? colors.accent2 : colors.border,
            width: 0.6,
          ),
        ),
        child: Text(
          t,
          style: TextStyle(
            fontSize: 12,
            color: on ? colors.accent2 : colors.text2,
            fontWeight: on ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }

  // ── v0.7.1：最近打开 ───────────────────────────
  /// 首页顶部横排最近打开的 5 条（只在根目录、未搜索、未筛类型时出现）。
  List<Widget> _recentSection(NoteColors colors) {
    if (_dir.isNotEmpty || _query.isNotEmpty || _filter != '全部') {
      return const [];
    }
    final items = <MapEntry<nc.WorkspaceEntry, int>>[];
    for (final e in _entries) {
      final t = _recent[e.relativePath];
      if (t == null) continue;
      if (!_typePasses(_typeOf(e))) continue;
      items.add(MapEntry(e, t));
    }
    if (items.isEmpty) return const [];
    items.sort((a, b) => b.value.compareTo(a.value));
    final top = items.take(5).toList();

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 6),
        child: Row(
          children: [
            Icon(Icons.history, size: 14, color: colors.text3),
            const SizedBox(width: 6),
            Text(
              '最近打开',
              key: const Key('docs-recent-title'),
              style: TextStyle(
                fontSize: 12,
                color: colors.text3,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      SizedBox(
        height: 40,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: top.length,
          itemBuilder: (context, i) {
            final e = top[i].key;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                key: Key('docs-recent-${e.relativePath}'),
                borderRadius: BorderRadius.circular(9),
                onTap: () => _openEntry(e),
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  decoration: BoxDecoration(
                    color: colors.elev,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: colors.border, width: 0.6),
                  ),
                  child: Text(
                    _recentLabel(e),
                    style: TextStyle(fontSize: 12.5, color: colors.text),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 6),
    ];
  }

  /// 最近打开卡片上的名字：去掉 `.md`，并与下方列表的标题区分开。
  String _recentLabel(nc.WorkspaceEntry e) =>
      '↩ ${_displayName(e).replaceAll(RegExp(r'\.md$'), '')}';

  Widget _empty() {
    final colors = _colors;
    // 用可滚动容器包住，保证下拉刷新可用。
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 96, 24, 24),
      children: [
        Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.elev,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: Icon(
            Icons.description_outlined,
            size: 30,
            color: colors.text3,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _dir.isEmpty ? '还没有内容' : '这个文件夹是空的',
          key: const Key('docs-empty'),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            color: colors.text,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '新建一条笔记就能开始',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: colors.text2),
        ),
        const SizedBox(height: 18),
        Center(
          child: FilledButton.icon(
            key: const Key('docs-empty-create'),
            onPressed: _createNote,
            icon: const Icon(Icons.note_add_outlined, size: 18),
            label: const Text('新建笔记'),
          ),
        ),
      ],
    );
  }

  Widget _row(nc.WorkspaceEntry e, {required bool sortable}) {
    final colors = _colors;
    final isFolder = e.isFolder;
    final tile = InkWell(
      key: Key('entry-${e.relativePath}'),
      onTap: () => isFolder ? _enter(e) : _openEntry(e),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 9, 4, 9),
        child: Row(
          children: [
            Icon(_iconFor(e), size: 18, color: colors.text2),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _displayName(e),
                style: TextStyle(fontSize: 14.5, color: colors.text),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isFolder)
              Icon(Icons.chevron_right, size: 18, color: colors.text3),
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
    );

    if (!sortable) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 1),
        child: tile,
      );
    }
    return Material(
      color: colors.elev,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(
          children: [
            const SizedBox(width: 4),
            Icon(Icons.drag_handle, size: 18, color: colors.text3),
            const SizedBox(width: 2),
            Expanded(child: tile),
          ],
        ),
      ),
    );
  }

  Widget _sortable(List<nc.WorkspaceEntry> entries) {
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
      itemCount: entries.length,
      buildDefaultDragHandles: false,
      onReorder: _onReorder,
      itemBuilder: (context, i) {
        final e = entries[i];
        // ReorderableDragStartListener：进排序模式后直接拖，不用长按
        return ReorderableDragStartListener(
          key: ValueKey('sort-${e.relativePath}'),
          index: i,
          child: _row(e, sortable: true),
        );
      },
    );
  }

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

  // ── 排序 ──────────────────────────────────────
  Future<void> _onReorder(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    final list = List<nc.WorkspaceEntry>.of(_entries);
    final moved = list.removeAt(oldIndex);
    list.insert(newIndex, moved);
    final order = list.map((e) => e.relativePath).toList();
    setState(() {
      _order = order;
      _sortMode = 'manual';
    });
    await widget.state.writeRootOrder(order);
    await widget.state.writeSortMode('manual');
  }

  // ── 打开 ──────────────────────────────────────
  void _openEntry(nc.WorkspaceEntry e) {
    switch (e.type) {
      case nc.EntryType.database:
        _openDatabase(e);
      case nc.EntryType.mindmap:
        _openMindmap(e);
      case nc.EntryType.folder:
        _enter(e);
      default:
        _openNote(e.relativePath);
    }
  }

  Future<void> _openNote(String path) async {
    await widget.state.touchRecent(path);
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditorPage(state: widget.state, notePath: path),
      ),
    );
    await _refresh();
  }

  void _openDatabase(nc.WorkspaceEntry e) {
    final name = _displayName(e);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DatabasePage(state: widget.state, dbName: name),
      ),
    );
  }

  void _openMindmap(nc.WorkspaceEntry e) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MindmapPage(state: widget.state, name: _displayName(e)),
      ),
    );
  }

  // ── 行内 ⋮ 菜单 ────────────────────────────────
  Future<void> _showEntryMenu(nc.WorkspaceEntry e) async {
    final colors = _colors;
    final noRename = !supportsRenameAndCopy(e.type);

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
            if (!noRename)
              ListTile(
                key: const Key('entry-rename'),
                leading: Icon(
                  Icons.drive_file_rename_outline,
                  color: colors.text2,
                ),
                title: const Text('重命名'),
                onTap: () => Navigator.pop(ctx, 'rename'),
              ),
            if (!noRename)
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
      await widget.state.touchRecent(newRel);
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

  // ── 顺序维护 ───────────────────────────────────
  Future<void> _replaceInOrder(String oldRel, String newRel) async {
    final order = List<String>.of(await widget.state.readRootOrder());
    final idx = order.indexOf(oldRel);
    if (idx < 0) return;
    order[idx] = newRel;
    await widget.state.writeRootOrder(order);
  }

  Future<void> _appendToOrder(String rel) async {
    // 只有已经手排过才追加，自动排序模式下不留 order.json
    if (!_manual) return;
    final order = List<String>.of(await widget.state.readRootOrder());
    if (!order.contains(rel)) order.add(rel);
    await widget.state.writeRootOrder(order);
  }

  Future<void> _removeFromOrder(String rel) async {
    final order = List<String>.of(await widget.state.readRootOrder());
    if (!order.any((p) => p == rel || p.startsWith('$rel/'))) return;
    order.removeWhere((p) => p == rel || p.startsWith('$rel/'));
    await widget.state.writeRootOrder(order);
  }

  // ── 新建 ──────────────────────────────────────
  String _join(String dir, String name) => dir.isEmpty ? name : '$dir/$name';

  /// 当前目录里重名时自动加序号（`名字 (2).md`）。
  String _uniqueName(String desired) {
    final taken = _entriesAt(_dir).map((e) => e.relativePath).toSet();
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

  Future<void> _createNote() async {
    final name = await promptText(context, title: '新建笔记', hint: '笔记名称');
    if (name == null || name.trim().isEmpty || !mounted) return;
    final rel = _uniqueName(_join(_dir, '${name.trim()}.md'));
    await widget.state.createNote(rel);
    await _appendToOrder(rel);
    await _refresh();
    if (!mounted) return;
    _openNote(rel);
  }

  void _showCreateMenu() {
    final where = _dir.isEmpty ? 'NoteCode（根目录）' : _dir;
    showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Row(
                children: [
                  Text(
                    '位置：$where',
                    key: const Key('docs-create-where'),
                    style: TextStyle(fontSize: 11.5, color: _colors.text3),
                  ),
                ],
              ),
            ),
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
      if (kind == null || !mounted) return;
      switch (kind) {
        case 'note':
          await _createNote();
          break;
        case 'folder':
          final name = await promptText(
            context,
            title: '新建文件夹',
            hint: '文件夹名称',
          );
          if (name == null || name.trim().isEmpty || !mounted) return;
          final rel = _uniqueName(_join(_dir, name.trim()));
          await widget.state.createFolder(rel);
          await _appendToOrder(rel);
          await _refresh();
          break;
        case 'database':
          final name = await promptText(
            context,
            title: '新建多维表格',
            hint: '表格名称',
          );
          if (name == null || name.trim().isEmpty || !mounted) return;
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
          final name = await promptText(
            context,
            title: '新建思维导图',
            hint: '导图名称',
          );
          if (name == null || name.trim().isEmpty || !mounted) return;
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
}
