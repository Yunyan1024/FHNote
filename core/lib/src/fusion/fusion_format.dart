/// 融合交换格式（与 FriendCRM 合并 App 的约定，见仓库根 `FUSION.md`）。
///
/// 约定要点（对齐 `FriendCRM-融合约定.md` §4）：
/// - 导出 JSON 带 `schema` 号，**只增不改**；导入端按 `schema` 分派；
/// - 时间统一 `yyyy-MM-dd` / `yyyy-MM-dd HH:mm` 字符串，两端不许各写一套；
/// - 各自带 `app` 标识，合并后的 App 按 `app` 分派数据段。
///
/// 本文件是纯 Dart（无 dart:io、无 Flutter），手机端与网页版共用。
library;

import 'dart:convert';

/// 当前交换格式版本。改动格式时**只加字段不改已有字段**，并把这里 +1。
const int kFusionSchema = 1;

/// NoteCode 在融合数据里的 app 标识。
const String kFusionAppId = 'notecode';

/// `yyyy-MM-dd`
String fmtFusionDate(DateTime t) {
  final y = t.year.toString().padLeft(4, '0');
  final m = t.month.toString().padLeft(2, '0');
  final d = t.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// `yyyy-MM-dd HH:mm`
String fmtFusionDateTime(DateTime t) {
  final hh = t.hour.toString().padLeft(2, '0');
  final mm = t.minute.toString().padLeft(2, '0');
  return '${fmtFusionDate(t)} $hh:$mm';
}

/// 解析 `yyyy-MM-dd`，非法返回 null。
DateTime? parseFusionDate(String text) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(text.trim());
  if (m == null) return null;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
  return DateTime(y, mo, d);
}

/// 导出包里的一条笔记。
class FusionNote {
  const FusionNote({required this.path, required this.content});

  /// 相对工作区根的路径（`/` 分隔，可直接落到磁盘）。
  final String path;

  /// Markdown 正文原文（不解析、不改写）。
  final String content;

  Map<String, dynamic> toJson() => {'path': path, 'content': content};

  static FusionNote fromJson(Map<String, dynamic> json) => FusionNote(
    path: json['path'] as String? ?? '',
    content: json['content'] as String? ?? '',
  );
}

/// 解析后的导出包。
class FusionExport {
  const FusionExport({
    required this.schema,
    required this.app,
    required this.exportedAt,
    required this.notes,
    required this.meta,
    required this.settings,
  });

  final int schema;
  final String app;
  final String exportedAt;
  final List<FusionNote> notes;

  /// `.notecode/` 元数据：文件名 → 原始 JSON 文本（cards.json / order.json …）。
  final Map<String, String> meta;

  /// 设置项（按需，缺省空）。
  final Map<String, dynamic> settings;
}

/// 组装导出 JSON 文本。
///
/// [notes] 相对路径 → Markdown 原文；[meta] 元数据文件名 → JSON 文本。
String buildFusionExportJson({
  required DateTime exportedAt,
  required Map<String, String> notes,
  Map<String, String> meta = const {},
  Map<String, dynamic> settings = const {},
}) {
  final paths = notes.keys.toList()..sort();
  final metaKeys = meta.keys.toList()..sort();
  final payload = <String, dynamic>{
    'schema': kFusionSchema,
    'app': kFusionAppId,
    'exported_at': fmtFusionDateTime(exportedAt),
    'notes': [
      for (final p in paths) FusionNote(path: p, content: notes[p]!).toJson(),
    ],
    'meta': {for (final k in metaKeys) k: meta[k]},
    'settings': settings,
  };
  return const JsonEncoder.withIndent(' ').convert(payload);
}

/// 解析导出 JSON 文本；`schema` 不认识时抛 [FormatException]。
FusionExport parseFusionExportJson(String text) {
  final dynamic raw = jsonDecode(text);
  if (raw is! Map<String, dynamic>) {
    throw const FormatException('导出文件不是 JSON 对象');
  }
  final schema = raw['schema'];
  if (schema is! int) throw const FormatException('缺少 schema 号');
  if (schema != kFusionSchema) {
    throw FormatException('不认识的 schema：$schema（当前支持 $kFusionSchema）');
  }
  final notesRaw = raw['notes'];
  final notes = <FusionNote>[];
  if (notesRaw is List) {
    for (final item in notesRaw) {
      if (item is Map<String, dynamic>) notes.add(FusionNote.fromJson(item));
    }
  }
  final metaRaw = raw['meta'];
  final meta = <String, String>{};
  if (metaRaw is Map) {
    metaRaw.forEach((k, v) {
      if (v is String) meta['$k'] = v;
    });
  }
  final settingsRaw = raw['settings'];
  return FusionExport(
    schema: schema,
    app: raw['app'] as String? ?? '',
    exportedAt: raw['exported_at'] as String? ?? '',
    notes: notes,
    meta: meta,
    settings: settingsRaw is Map<String, dynamic> ? settingsRaw : const {},
  );
}
