import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';

/// 多维表格页 —— 表格/画廊视图、加行加列、筛选、排序、单元格编辑。
class DatabasePage extends StatefulWidget {
  const DatabasePage({super.key, required this.state, required this.dbName});

  final AppState state;
  final String dbName;

  @override
  State<DatabasePage> createState() => _DatabasePageState();
}

class _DatabasePageState extends State<DatabasePage> {
  nc.DatabaseSchema? _schema;
  List<nc.DatabaseRow> _rows = const [];
  bool _loading = true;

  nc.ViewType _view = nc.ViewType.table;
  nc.Column? _filterColumn;
  String? _filterValue;
  nc.Column? _sortColumn;
  bool _sortAsc = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final schema = await widget.state.readDatabaseSchema(widget.dbName);
    final rows = await widget.state.readDatabaseRows(widget.dbName);
    if (!mounted) return;
    setState(() {
      _schema = schema;
      _rows = rows;
      _loading = false;
    });
  }

  List<nc.DatabaseRow> get _displayRows {
    var rows = _rows;
    if (_filterColumn != null) {
      rows = nc.filterRows(rows, _filterColumn!, _filterValue);
    }
    if (_sortColumn != null) {
      rows = nc.sortRows(rows, _sortColumn!, ascending: _sortAsc);
    }
    return rows;
  }

  // ── 加行 / 加列 ─────────────────────────────
  Future<void> _addRow() async {
    if (_schema == null) return;
    final title = await promptText(context, title: '新增一行', hint: '标题');
    if (title == null) return;
    await widget.state.addDatabaseRow(
      widget.dbName,
      _schema!.titleColumnName,
      title,
    );
    _reload();
  }

  Future<void> _addColumn() async {
    if (_schema == null) return;
    final type = await _pickColumnType();
    if (type == null) return;
    final name = await promptText(context, title: '列名', hint: '列名');
    if (name == null || name.isEmpty) return;
    final options = (type == nc.ColumnType.select || type == nc.ColumnType.multiSelect)
        ? await _pickOptions()
        : const <String>[];
    final newSchema = nc.DatabaseSchema(
      name: _schema!.name,
      columns: [
        ..._schema!.columns,
        nc.Column(name: name, type: type, options: options),
      ],
      views: _schema!.views,
    );
    await widget.state.saveDatabaseSchema(widget.dbName, newSchema);
    _reload();
  }

  Future<nc.ColumnType?> _pickColumnType() async {
    const types = <(nc.ColumnType, String)>[
      (nc.ColumnType.title, '标题'),
      (nc.ColumnType.text, '文本'),
      (nc.ColumnType.number, '数字'),
      (nc.ColumnType.date, '日期'),
      (nc.ColumnType.select, '单选'),
      (nc.ColumnType.multiSelect, '多选'),
      (nc.ColumnType.checkbox, '勾选'),
    ];
    return showModalBottomSheet<nc.ColumnType>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (t, label) in types)
                ListTile(
                  leading: Icon(_iconForType(t)),
                  title: Text(label),
                  onTap: () => Navigator.pop(ctx, t),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<List<String>> _pickOptions() async {
    final input = await promptText(
      context,
      title: '选项（逗号分隔）',
      hint: '未开始, 进行中, 完成',
    );
    if (input == null) return const [];
    return input
        .split(RegExp(r'[,，]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  IconData _iconForType(nc.ColumnType t) {
    switch (t) {
      case nc.ColumnType.title:
        return Icons.title;
      case nc.ColumnType.text:
        return Icons.short_text;
      case nc.ColumnType.number:
        return Icons.numbers;
      case nc.ColumnType.date:
        return Icons.calendar_today;
      case nc.ColumnType.select:
        return Icons.circle_outlined;
      case nc.ColumnType.multiSelect:
        return Icons.checklist;
      case nc.ColumnType.checkbox:
        return Icons.check_box_outlined;
    }
  }

  // ── 筛选 / 排序 ─────────────────────────────
  Future<void> _showFilter() async {
    if (_schema == null || _schema!.columns.isEmpty) return;
    final col = await showModalBottomSheet<nc.Column>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final c in _schema!.columns)
                ListTile(title: Text(c.name), onTap: () => Navigator.pop(ctx, c)),
              ListTile(
                title: const Text('清除筛选'),
                onTap: () => Navigator.pop(
                    ctx, const nc.Column(name: '', type: nc.ColumnType.text)),
              ),
            ],
          ),
        ),
      ),
    );
    if (col == null) return;
    if (col.name.isEmpty) {
      setState(() {
        _filterColumn = null;
        _filterValue = null;
      });
      return;
    }
    final value = await promptText(context, title: '筛选值', hint: '留空 = 筛选空值');
    if (value == null) return;
    setState(() {
      _filterColumn = col;
      _filterValue = value;
    });
  }

  Future<void> _showSort() async {
    if (_schema == null || _schema!.columns.isEmpty) return;
    final col = await showModalBottomSheet<nc.Column>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final c in _schema!.columns)
                ListTile(title: Text(c.name), onTap: () => Navigator.pop(ctx, c)),
            ],
          ),
        ),
      ),
    );
    if (col == null) return;
    final asc = await showModalBottomSheet<bool>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: const Text('升序'), onTap: () => Navigator.pop(ctx, true)),
            ListTile(title: const Text('降序'), onTap: () => Navigator.pop(ctx, false)),
          ],
        ),
      ),
    );
    if (asc == null) return;
    setState(() {
      _sortColumn = col;
      _sortAsc = asc;
    });
  }

  // ── 单元格编辑 ─────────────────────────────
  Future<void> _editTitle(nc.DatabaseRow row, nc.Column col) async {
    final v = await promptText(
      context,
      title: '编辑${col.name}',
      initial: row.values[col.name]?.toString() ?? '',
    );
    if (v == null) return;
    await widget.state.setRowValue(widget.dbName, row.path, col.name, v);
    _reload();
  }

  Future<void> _editSelect(nc.DatabaseRow row, nc.Column col) async {
    final current = row.values[col.name]?.toString();
    final opt = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final o in col.options)
                ListTile(
                  title: Text(o),
                  trailing: o == current ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(ctx, o),
                ),
              ListTile(title: const Text('清空'), onTap: () => Navigator.pop(ctx, '')),
            ],
          ),
        ),
      ),
    );
    if (opt == null) return;
    await widget.state.setRowValue(
      widget.dbName,
      row.path,
      col.name,
      opt.isEmpty ? null : opt,
    );
    _reload();
  }

  Future<void> _editMultiSelect(nc.DatabaseRow row, nc.Column col) async {
    final current = (row.values[col.name] as List?)?.cast<String>() ?? const <String>[];
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final selected = Set<String>.from(current);
          return SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final o in col.options)
                    CheckboxListTile(
                      title: Text(o),
                      value: selected.contains(o),
                      onChanged: (on) => setModalState(() {
                        if (on == true) {
                          selected.add(o);
                        } else {
                          selected.remove(o);
                        }
                      }),
                    ),
                  ListTile(
                    leading: const Icon(Icons.check),
                    title: const Text('确定'),
                    onTap: () => Navigator.pop(ctx, selected.toList()),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (picked == null) return;
    await widget.state.setRowValue(widget.dbName, row.path, col.name, picked);
    _reload();
  }

  Future<void> _editDate(nc.DatabaseRow row, nc.Column col) async {
    final cur = row.values[col.name]?.toString();
    final init = cur != null && cur.isNotEmpty ? DateTime.tryParse(cur) : null;
    final picked = await showDatePicker(
      context: context,
      initialDate: init ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    await widget.state.setRowValue(
      widget.dbName,
      row.path,
      col.name,
      picked.toIso8601String().substring(0, 10),
    );
    _reload();
  }

  Future<void> _editCheckbox(nc.DatabaseRow row, nc.Column col) async {
    final cur = row.values[col.name] == true;
    await widget.state.setRowValue(widget.dbName, row.path, col.name, !cur);
    _reload();
  }

  // ── 构建 ───────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    final schema = _schema;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.dbName),
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            tooltip: '筛选',
            onPressed: _showFilter,
          ),
          IconButton(
            icon: const Icon(Icons.sort),
            tooltip: '排序',
            onPressed: _showSort,
          ),
          IconButton(
            icon: Icon(_view == nc.ViewType.gallery
                ? Icons.view_list
                : Icons.grid_view),
            tooltip: _view == nc.ViewType.gallery ? '表格视图' : '画廊视图',
            onPressed: () => setState(() {
              _view = _view == nc.ViewType.gallery
                  ? nc.ViewType.table
                  : nc.ViewType.gallery;
            }),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : schema == null
              ? const Center(child: Text('表格不存在'))
              : _view == nc.ViewType.gallery
                  ? _buildGallery(colors, schema)
                  : _buildTable(colors, schema),
    );
  }

  Widget _buildTable(NoteColors colors, nc.DatabaseSchema schema) {
    final rows = _displayRows;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              _headerRow(colors, schema),
              for (final row in rows) _dataRow(colors, schema, row),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Text('没有数据，点下方「＋ 新增行」',
                        style: TextStyle(color: colors.text3)),
                  ),
                ),
              InkWell(
                onTap: _addRow,
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.elev,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text('＋ 新增行',
                      style: TextStyle(color: colors.accent2, fontSize: 13.5)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _headerRow(NoteColors colors, nc.DatabaseSchema schema) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: colors.hover,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          for (final c in schema.columns)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: Text(
                  '${c.name} · ${_typeLabel(c.type)}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.text2,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          InkWell(
            onTap: _addColumn,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(Icons.add, size: 18, color: colors.accent2),
            ),
          ),
        ],
      ),
    );
  }

  String _typeLabel(nc.ColumnType t) {
    switch (t) {
      case nc.ColumnType.title:
        return '标题';
      case nc.ColumnType.text:
        return '文本';
      case nc.ColumnType.number:
        return '数字';
      case nc.ColumnType.date:
        return '日期';
      case nc.ColumnType.select:
        return '单选';
      case nc.ColumnType.multiSelect:
        return '多选';
      case nc.ColumnType.checkbox:
        return '勾选';
    }
  }

  Widget _dataRow(NoteColors colors, nc.DatabaseSchema schema, nc.DatabaseRow row) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      decoration: BoxDecoration(
        color: colors.elev,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          for (final c in schema.columns)
            Expanded(child: _cell(colors, row, c)),
          const SizedBox(width: 30),
        ],
      ),
    );
  }

  Widget _cell(NoteColors colors, nc.DatabaseRow row, nc.Column col) {
    final value = row.values[col.name];
    switch (col.type) {
      case nc.ColumnType.title:
      case nc.ColumnType.text:
      case nc.ColumnType.number:
        return InkWell(
          onTap: () => _editTitle(row, col),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Text(
              value?.toString().isEmpty ?? true ? '（空）' : value.toString(),
              style: TextStyle(fontSize: 13.5, color: colors.text),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      case nc.ColumnType.select:
        final s = value?.toString();
        return InkWell(
          onTap: () => _editSelect(row, col),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: s == null || s.isEmpty
                ? Text('（点此选择）', style: TextStyle(fontSize: 12, color: colors.text3))
                : _chip(colors, s, colors.accent),
          ),
        );
      case nc.ColumnType.multiSelect:
        final list = (value as List?)?.cast<String>() ?? const <String>[];
        return InkWell(
          onTap: () => _editMultiSelect(row, col),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: list.isEmpty
                ? Text('（点此选择）', style: TextStyle(fontSize: 12, color: colors.text3))
                : Wrap(
                    spacing: 3,
                    runSpacing: 3,
                    children: [for (final o in list) _chip(colors, o, colors.accent)],
                  ),
          ),
        );
      case nc.ColumnType.date:
        final s = value?.toString();
        return InkWell(
          onTap: () => _editDate(row, col),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Text(
              s == null || s.isEmpty ? '（选日期）' : s,
              style: TextStyle(fontSize: 12.5, color: s == null || s.isEmpty ? colors.text3 : colors.text),
            ),
          ),
        );
      case nc.ColumnType.checkbox:
        return InkWell(
          onTap: () => _editCheckbox(row, col),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Icon(
              value == true ? Icons.check_box : Icons.check_box_outline_blank,
              color: colors.accent2,
            ),
          ),
        );
    }
  }

  Widget _chip(NoteColors colors, String text, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: TextStyle(fontSize: 11.5, color: colors.accent2)),
    );
  }

  Widget _buildGallery(NoteColors colors, nc.DatabaseSchema schema) {
    final rows = _displayRows;
    final titleCol = schema.titleColumn;
    return GridView.builder(
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 200,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.9,
      ),
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final row = rows[i];
        final title = row.values[titleCol.name]?.toString() ?? '（无标题）';
        final chips = <Widget>[
          for (final c in schema.columns)
            if (c.type != nc.ColumnType.title)
              for (final v in _chipValues(row, c))
                _chip(colors, v, colors.accent),
        ];
        return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: colors.elev,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: colors.text),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 8),
              Expanded(
                child: Wrap(spacing: 4, runSpacing: 4, children: chips),
              ),
            ],
          ),
        );
      },
    );
  }

  List<String> _chipValues(nc.DatabaseRow row, nc.Column c) {
    final v = row.values[c.name];
    if (v == null) return const [];
    if (v is List) return v.cast<String>().where((e) => e.isNotEmpty).toList();
    final s = v.toString();
    return s.isEmpty ? const [] : [s];
  }
}
