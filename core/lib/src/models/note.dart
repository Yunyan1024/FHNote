/// 数据模型：笔记与工作区。
///
/// 一条笔记 = 一个 Markdown 文件，结构为：
/// ```markdown
/// ---
/// key: value
/// ---
/// 正文内容
/// ```
///
/// 属性（frontmatter）写在文件头，正文为 Markdown。
library;

import 'dart:convert';

/// NoteCode 版本信息。
class NoteCodeCore {
  static const String name = 'NoteCode Core';
  static const String version = '0.1.0';
}

/// 一条笔记。
class Note {
  Note({
    required this.path,
    this.properties = const {},
    this.body = '',
  });

  /// 笔记相对工作区的路径（如 `Notes/学习笔记/Flutter.md`）。
  final String path;

  /// frontmatter 属性（键值对，值为基本类型）。
  final Map<String, dynamic> properties;

  /// 正文（Markdown 文本）。
  final String body;

  /// 从原始 Markdown 文件内容解析出 [Note]。
  ///
  /// 若文件以 frontmatter 块开头（`---` 起始），解析为属性 + 正文；
  /// 否则整个内容视为正文，属性为空。
  factory Note.parse(String path, String content) {
    final parsed = _splitFrontmatter(content);
    return Note(
      path: path,
      properties: parsed.properties,
      body: parsed.body,
    );
  }

  /// 序列化为完整的 Markdown 文件内容（frontmatter + 正文）。
  String toMarkdown() {
    if (properties.isEmpty) return body;
    final buffer = StringBuffer();
    buffer.writeln('---');
    _writeYamlMap(buffer, properties);
    buffer.writeln('---');
    buffer.write(body);
    return buffer.toString();
  }

  /// 获取某个属性值。
  T? get<T>(String key) => properties[key] as T?;

  Note copyWith({
    String? path,
    Map<String, dynamic>? properties,
    String? body,
  }) {
    return Note(
      path: path ?? this.path,
      properties: properties ?? this.properties,
      body: body ?? this.body,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Note &&
      other.path == path &&
      other.body == body &&
      _mapsEqual(other.properties, properties);

  @override
  int get hashCode => Object.hash(path, body);

  @override
  String toString() => 'Note($path)';
}

/// 拆分 frontmatter 与正文。
({Map<String, dynamic> properties, String body}) _splitFrontmatter(
  String content,
) {
  // 统一换行符
  final normalized = content.replaceAll('\r\n', '\n');
  if (!normalized.startsWith('---\n')) {
    return (properties: const {}, body: content);
  }

  // 查找结束的 '---'
  final lines = normalized.split('\n');
  int end = -1;
  for (int i = 1; i < lines.length; i++) {
    if (lines[i] == '---') {
      end = i;
      break;
    }
  }
  if (end == -1) {
    // 无结束标记，视为正文
    return (properties: const {}, body: content);
  }

  final yamlText = lines.sublist(1, end).join('\n');
  final bodyLines = lines.sublist(end + 1);
  final body = bodyLines.join('\n');

  final properties = parseSimpleYaml(yamlText);
  return (properties: properties, body: body);
}

/// 一个极简 YAML 键值解析器（仅支持 frontmatter 需要的标量类型：
/// 字符串、数字、布尔、简单列表 `[a, b]`、嵌套一层 `{...}` 不展开）。
///
/// 避免引入完整 YAML 库的复杂依赖；frontmatter 字段为受控子集。
Map<String, dynamic> parseSimpleYaml(String text) {
  final result = <String, dynamic>{};
  for (final rawLine in text.split('\n')) {
    final line = rawLine.trimRight();
    if (line.trim().isEmpty) continue;
    final idx = line.indexOf(':');
    if (idx <= 0) continue; // 无冒号或键为空，跳过
    final key = line.substring(0, idx).trim();
    final valueRaw = line.substring(idx + 1).trim();
    result[key] = _parseYamlScalar(valueRaw);
  }
  return result;
}

dynamic _parseYamlScalar(String raw) {
  if (raw.isEmpty) return '';
  // 列表 [a, b, c]
  if (raw.startsWith('[') && raw.endsWith(']')) {
    final inner = raw.substring(1, raw.length - 1).trim();
    if (inner.isEmpty) return const <String>[];
    return inner
        .split(',')
        .map((e) => _parseYamlScalar(e.trim()))
        .toList();
  }
  // 引号包裹的字符串
  if ((raw.startsWith('"') && raw.endsWith('"')) ||
      (raw.startsWith("'") && raw.endsWith("'"))) {
    return raw.substring(1, raw.length - 1);
  }
  // 布尔
  if (raw == 'true') return true;
  if (raw == 'false') return false;
  if (raw == 'null' || raw == '~') return null;
  // 数字
  final parsed = num.tryParse(raw);
  if (parsed != null) return parsed;
  // 默认字符串
  return raw;
}

/// 把属性 map 写为 YAML 键值（标量值）。
void _writeYamlMap(StringBuffer buffer, Map<String, dynamic> map) {
  for (final entry in map.entries) {
    buffer.writeln('${entry.key}: ${_yamlScalarToString(entry.value)}');
  }
}

String _yamlScalarToString(dynamic value) {
  if (value == null) return 'null';
  if (value is bool) return value ? 'true' : 'false';
  if (value is String) {
    // 含特殊字符时加引号
    if (value.contains(':') ||
        value.contains('#') ||
        value.startsWith(' ') ||
        value.endsWith(' ') ||
        value.isEmpty) {
      return jsonEncode(value);
    }
    return value;
  }
  if (value is num) return value.toString();
  if (value is List) {
    return '[${value.map((e) => _yamlScalarToString(e)).join(', ')}]';
  }
  return value.toString();
}

bool _mapsEqual(Map<String, dynamic> a, Map<String, dynamic> b) {
  if (a.length != b.length) return false;
  for (final k in a.keys) {
    if (!b.containsKey(k)) return false;
    if (a[k] != b[k]) return false;
  }
  return true;
}
