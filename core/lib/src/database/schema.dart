/// 多维表格 schema 与数据模型。
///
/// 一个多维表格 = 一个文件夹，内含：
/// - `_schema.md`：列定义（frontmatter）
/// - 每行 = 一个 .md 文件（frontmatter 存列值，正文为 Markdown）
///
/// 列类型对齐 Notion：标题、文本、数字、日期、单选、多选、勾选。
/// 视图：表格、看板（按某单选列分组）。
library;

import '../models/note.dart';

/// 列类型。
enum ColumnType { title, text, number, date, select, multiSelect, checkbox }

/// 把字符串转为列类型。
ColumnType columnTypeFromString(String s) {
  switch (s) {
    case 'title':
      return ColumnType.title;
    case 'text':
      return ColumnType.text;
    case 'number':
      return ColumnType.number;
    case 'date':
      return ColumnType.date;
    case 'select':
      return ColumnType.select;
    case 'multiSelect':
      return ColumnType.multiSelect;
    case 'checkbox':
      return ColumnType.checkbox;
    default:
      return ColumnType.text;
  }
}

/// 把列类型转为字符串。
String columnTypeToString(ColumnType t) => t.name;

/// 一列定义。
class Column {
  const Column({
    required this.name,
    required this.type,
    this.options = const [],
  });

  final String name;
  final ColumnType type;

  /// 单选/多选的选项列表。
  final List<String> options;

  Map<String, dynamic> toJson() => {
        'name': name,
        'type': columnTypeToString(type),
        if (options.isNotEmpty) 'options': options,
      };

  factory Column.fromJson(Map<String, dynamic> json) => Column(
        name: json['name'] as String,
        type: columnTypeFromString(json['type'] as String? ?? 'text'),
        options: (json['options'] as List?)?.cast<String>() ?? const [],
      );
}

/// 视图类型。
enum ViewType { table, board, gallery }

/// 视图类型解析。
ViewType viewTypeFromString(String s) {
  if (s == 'board') return ViewType.board;
  if (s == 'gallery') return ViewType.gallery;
  return ViewType.table;
}

/// 把视图类型转为字符串。
String viewTypeToString(ViewType t) => t.name;

/// 一个视图。
class View {
  const View({required this.name, required this.type, this.groupBy});

  final String name;
  final ViewType type;

  /// 看板视图按哪一列分组（列名）。
  final String? groupBy;

  Map<String, dynamic> toJson() => {
        'name': name,
        'type': viewTypeToString(type),
        if (groupBy != null) 'groupBy': groupBy,
      };

  factory View.fromJson(Map<String, dynamic> json) => View(
        name: json['name'] as String,
        type: viewTypeFromString(json['type'] as String? ?? 'table'),
        groupBy: json['groupBy'] as String?,
      );
}

/// 多维表格 schema。
class DatabaseSchema {
  DatabaseSchema({
    required this.name,
    this.columns = const [],
    this.views = const [],
  });

  final String name;
  final List<Column> columns;
  final List<View> views;

  /// 标题列（title 类型），无则第一列。
  Column get titleColumn {
    for (final c in columns) {
      if (c.type == ColumnType.title) return c;
    }
    return columns.isNotEmpty ? columns.first : _fallbackTitle;
  }

  static const Column _fallbackTitle =
      Column(name: '名称', type: ColumnType.title, options: []);

  /// 标题列名。
  String get titleColumnName => titleColumn.name;

  /// 按名称查列。
  Column? columnByName(String name) {
    for (final c in columns) {
      if (c.name == name) return c;
    }
    return null;
  }

  /// 序列化为 `_schema.md` 的 frontmatter 内容。
  String toFrontmatter() {
    final buffer = StringBuffer();
    buffer.writeln('type: database');
    buffer.writeln('name: ${_quote(name)}');
    buffer.writeln('columns:');
    for (final c in columns) {
      buffer.writeln(
          '  - { name: ${_quote(c.name)}, type: ${c.type.name}'
          '${c.options.isNotEmpty ? ', options: ${_list(c.options)}' : ''} }');
    }
    if (views.isNotEmpty) {
      buffer.writeln('views:');
      for (final v in views) {
        buffer.writeln(
            '  - { name: ${_quote(v.name)}, type: ${v.type.name}'
            '${v.groupBy != null ? ', groupBy: ${_quote(v.groupBy!)}' : ''} }');
      }
    }
    return buffer.toString();
  }

  /// 从 frontmatter 内容（已去 `---` 的 YAML 文本）解析。
  ///
  /// 本实现用结构化的行解析，支持嵌套一层 `columns:` / `views:` 列表。
  factory DatabaseSchema.fromFrontmatter(String yamlText) {
    final lines = yamlText.split('\n');
    String name = '未命名表格';
    final columns = <Column>[];
    final views = <View>[];
    String? section; // null | 'columns' | 'views'

    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) continue;

      // 顶层键值
      if (!line.startsWith(' ') && !line.startsWith('-')) {
        final idx = line.indexOf(':');
        if (idx > 0) {
          final key = line.substring(0, idx).trim();
          final value = line.substring(idx + 1).trim();
          if (key == 'name') {
            name = _unquote(value);
          } else if (key == 'columns') {
            section = 'columns';
          } else if (key == 'views') {
            section = 'views';
          } else {
            section = null;
          }
          continue;
        }
      }

      // 列表项 `- { name: ..., type: ... }`
      if (line.startsWith('-')) {
        final map = _parseInlineMap(line.substring(1).trim());
        if (section == 'columns') {
          columns.add(Column(
            name: map['name'] ?? '',
            type: columnTypeFromString(map['type'] ?? 'text'),
            options: _parseStringList(map['options']),
          ));
        } else if (section == 'views') {
          views.add(View(
            name: map['name'] ?? '',
            type: viewTypeFromString(map['type'] ?? 'table'),
            groupBy: map['groupBy'],
          ));
        }
        continue;
      }
    }

    return DatabaseSchema(name: name, columns: columns, views: views);
  }
}

/// 解析 `{ key: value, key2: value2 }` 为 map（值仅标量）。
Map<String, String> _parseInlineMap(String s) {
  final result = <String, String>{};
  var t = s.trim();
  if (t.startsWith('{')) t = t.substring(1);
  if (t.endsWith('}')) t = t.substring(0, t.length - 1);
  // 按逗号切分，但列表 [a, b] 内的逗号不切——这里用简单状态机
  final parts = <String>[];
  int depth = 0;
  final cur = StringBuffer();
  for (int i = 0; i < t.length; i++) {
    final c = t[i];
    if (c == '[') depth++;
    if (c == ']') depth--;
    if (c == ',' && depth == 0) {
      parts.add(cur.toString().trim());
      cur.clear();
    } else {
      cur.write(c);
    }
  }
  if (cur.isNotEmpty) parts.add(cur.toString().trim());

  for (final part in parts) {
    final idx = part.indexOf(':');
    if (idx <= 0) continue;
    final key = part.substring(0, idx).trim();
    final value = part.substring(idx + 1).trim();
    result[key] = _unquote(value);
  }
  return result;
}

List<String> _parseStringList(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  var t = raw.trim();
  if (t.startsWith('[')) t = t.substring(1);
  if (t.endsWith(']')) t = t.substring(0, t.length - 1);
  if (t.trim().isEmpty) return const [];
  return t.split(',').map((e) => _unquote(e.trim())).toList();
}

String _quote(String s) {
  if (s.contains(':') || s.contains('#') || s.contains('{') || s.contains('}') ||
      s.contains(',') || s.contains(' ') || s.isEmpty) {
    return '"$s"';
  }
  return s;
}

String _unquote(String s) {
  var t = s.trim();
  if (t.length >= 2 &&
      ((t.startsWith('"') && t.endsWith('"')) ||
          (t.startsWith("'") && t.endsWith("'")))) {
    return t.substring(1, t.length - 1);
  }
  return t;
}

String _list(List<String> items) {
  return '[${items.map(_quote).join(', ')}]';
}

/// 多维表格的一行（记录）。
///
/// 每行 = 一个 .md 文件，frontmatter 存各列值，正文为 Markdown。
class DatabaseRow {
  DatabaseRow({
    required this.path,
    required this.values,
    this.body = '',
  });

  /// 行文件的相对路径。
  final String path;

  /// 列名 → 值（值为基本类型）。
  final Map<String, dynamic> values;

  /// 行正文（Markdown）。
  final String body;

  /// 获取某列的值。
  T? get<T>(String column) => values[column] as T?;

  /// 标题（标题列的值）。
  String get title {
    for (final v in values.values) {
      if (v is String && v.isNotEmpty) return v;
    }
    return '';
  }

  /// 转为 Note（frontmatter = 列值，正文 = body）。
  Note toNote() => Note(path: path, properties: values, body: body);

  /// 从 Note 构造行（frontmatter 即列值）。
  factory DatabaseRow.fromNote(Note note) =>
      DatabaseRow(path: note.path, values: note.properties, body: note.body);
}

/// 看板分组结果：组名 → 行列表。
class BoardGroup {
  BoardGroup({required this.name, required this.rows});

  final String name;
  final List<DatabaseRow> rows;
}

/// 把行按某列分组（看板视图）。
List<BoardGroup> groupRowsByColumn(
  List<DatabaseRow> rows,
  Column column,
) {
  final groups = <String, List<DatabaseRow>>{};
  for (final row in rows) {
    final value = row.values[column.name];
    final key = value?.toString() ?? '（未分组）';
    groups.putIfAbsent(key, () => []).add(row);
  }
  final result = <BoardGroup>[];
  // 未分组放最后
  for (final entry in groups.entries) {
    result.add(BoardGroup(name: entry.key, rows: entry.value));
  }
  return result;
}

/// 按指定列对行排序。
///
/// 返回新的排序后的列表，不修改原列表。
/// 空值始终排后（无论升降序）。
List<DatabaseRow> sortRows(
  List<DatabaseRow> rows,
  Column column, {
  bool ascending = true,
}) {
  final sorted = List<DatabaseRow>.from(rows);
  sorted.sort((a, b) {
    final va = a.values[column.name];
    final vb = b.values[column.name];
    // 空值处理优先于升降序
    final aNull = va == null;
    final bNull = vb == null;
    if (aNull && bNull) return 0;
    if (aNull) return 1;
    if (bNull) return -1;
    final cmp = _compareValues(va, vb, column.type);
    return ascending ? cmp : -cmp;
  });
  return sorted;
}

/// 按某列过滤行。
///
/// [value] 为 null 或空字符串时，返回该列为空（null / 空串）的行；
/// 否则返回该列值字符串等于 [value] 的行。
List<DatabaseRow> filterRows(
  List<DatabaseRow> rows,
  Column column,
  String? value,
) {
  if (value == null || value.isEmpty) {
    return rows.where((r) {
      final v = r.values[column.name];
      return v == null || v.toString().isEmpty;
    }).toList();
  }
  return rows
      .where((r) => r.values[column.name]?.toString() == value)
      .toList();
}

int _compareValues(dynamic a, dynamic b, ColumnType type) {
  if (a == null && b == null) return 0;
  if (a == null) return 1; // 空值排后
  if (b == null) return -1;

  switch (type) {
    case ColumnType.number:
      final na = a is num ? a : num.tryParse(a.toString()) ?? 0;
      final nb = b is num ? b : num.tryParse(b.toString()) ?? 0;
      return na.compareTo(nb);
    case ColumnType.date:
      return DateTime.tryParse(a.toString())?.compareTo(
            DateTime.tryParse(b.toString()) ?? DateTime.fromMillisecondsSinceEpoch(0),
          ) ??
          0;
    case ColumnType.checkbox:
      return (a == true ? 1 : 0).compareTo(b == true ? 1 : 0);
    default:
      return a.toString().compareTo(b.toString());
  }
}
