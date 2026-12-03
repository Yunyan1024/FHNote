import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';

/// 多维表格页 —— 真实表格 + 加行 + 编辑单元格。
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

  Future<void> _editTitle(nc.DatabaseRow row) async {
    if (_schema == null) return;
    final v = await promptText(
      context,
      title: '编辑标题',
      initial: row.title,
    );
    if (v == null) return;
    await widget.state.setRowValue(
      widget.dbName,
      row.path,
      _schema!.titleColumnName,
      v,
    );
    _reload();
  }

  Future<void> _editStatus(nc.DatabaseRow row, nc.Column col) async {
    final current = row.values[col.name]?.toString();
    final opt = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final o in col.options)
              ListTile(
                title: Text(o),
                trailing: o == current ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(ctx, o),
              ),
            ListTile(
              title: const Text('清空'),
              onTap: () => Navigator.pop(ctx, ''),
            ),
          ],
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

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    final schema = _schema;

    return Scaffold(
      appBar: AppBar(title: Text(widget.dbName)),
      floatingActionButton: FloatingActionButton(
        onPressed: _addRow,
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : schema == null
              ? const Center(child: Text('表格不存在'))
              : ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    _headerRow(colors, schema),
                    for (final row in _rows)
                      _dataRow(colors, schema, row),
                    if (_rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: Center(
                          child: Text(
                            '还没有数据，点右下角 + 加一行',
                            style: TextStyle(color: colors.text3),
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }

  Widget _headerRow(NoteColors colors, nc.DatabaseSchema schema) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: colors.hover,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        children: [
          for (final c in schema.columns)
            Expanded(
              child: Text(
                '${c.name}${c.type == nc.ColumnType.title ? ' · 标题' : ''}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.text2,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dataRow(NoteColors colors, nc.DatabaseSchema schema, nc.DatabaseRow row) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.elev,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          for (final c in schema.columns)
            Expanded(
              child: _cell(colors, schema, row, c),
            ),
        ],
      ),
    );
  }

  Widget _cell(
    NoteColors colors,
    nc.DatabaseSchema schema,
    nc.DatabaseRow row,
    nc.Column col,
  ) {
    final value = row.values[col.name]?.toString() ?? '';
    if (col.type == nc.ColumnType.title) {
      return InkWell(
        onTap: () => _editTitle(row),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: Text(
            value.isEmpty ? '（无标题）' : value,
            style: TextStyle(fontSize: 14.5, color: colors.text),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      );
    }
    if (col.type == nc.ColumnType.select) {
      return InkWell(
        onTap: () => _editStatus(row, col),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
          child: value.isEmpty
              ? Text('（点此选择）',
                  style: TextStyle(fontSize: 13, color: colors.text3))
              : Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    value,
                    style: TextStyle(fontSize: 12.5, color: colors.accent2),
                  ),
                ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      child: Text(value, style: TextStyle(fontSize: 13.5, color: colors.text)),
    );
  }
}
