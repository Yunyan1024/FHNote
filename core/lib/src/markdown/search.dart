/// 笔记全文搜索（纯逻辑，首页搜索用）。
///
/// 规则：标题命中优先；否则正文命中给一段带上下文的片段。
/// 只做「包含」匹配 + 忽略大小写，不做分词（笔记是自用，命中率够）。
library;

/// 一条搜索结果。
class NoteHit {
  const NoteHit({
    required this.path,
    required this.titleMatch,
    required this.snippet,
  });

  /// 笔记相对路径。
  final String path;

  /// 是否命中标题（标题命中排前面）。
  final bool titleMatch;

  /// 正文命中片段（标题命中且正文没命中时为空）。
  final String snippet;

  @override
  String toString() => 'NoteHit($path, title=$titleMatch, "$snippet")';
}

/// 路径里最后一段（去掉 `.md`）当标题。
String noteTitleOf(String path) {
  var name = path;
  final slash = name.lastIndexOf('/');
  if (slash >= 0) name = name.substring(slash + 1);
  if (name.endsWith('.md')) name = name.substring(0, name.length - 3);
  return name;
}

/// 在正文里截一段包含 [query] 的上下文（前后各 [context] 个字符）。
String snippetAround(String body, String query, {int context = 18}) {
  if (body.isEmpty) return '';
  final lower = body.toLowerCase();
  final idx = lower.indexOf(query.toLowerCase());
  if (idx < 0) return '';
  var start = idx - context;
  if (start < 0) start = 0;
  var end = idx + query.length + context;
  if (end > body.length) end = body.length;
  var text = body.substring(start, end).replaceAll('\n', ' ').trim();
  if (start > 0) text = '…$text';
  if (end < body.length) text = '$text…';
  return text;
}

/// 搜索整库。
///
/// [notes] 是「相对路径 → 正文」；空查询返回空列表（由界面决定显示首页）。
List<NoteHit> searchNotes(Map<String, String> notes, String query) {
  final q = query.trim();
  if (q.isEmpty) return const [];
  final hits = <NoteHit>[];
  for (final entry in notes.entries) {
    final title = noteTitleOf(entry.key);
    final titleMatch = title.toLowerCase().contains(q.toLowerCase());
    final snippet = snippetAround(entry.value, q);
    if (!titleMatch && snippet.isEmpty) continue;
    hits.add(NoteHit(path: entry.key, titleMatch: titleMatch, snippet: snippet));
  }
  // 标题命中优先，其次按路径（稳定、可测）
  hits.sort((a, b) {
    if (a.titleMatch != b.titleMatch) return a.titleMatch ? -1 : 1;
    return a.path.compareTo(b.path);
  });
  return hits;
}

/// 路径的父目录（根目录返回空串），搜索结果显示「在哪」用。
String noteParentOf(String path) {
  final slash = path.lastIndexOf('/');
  return slash < 0 ? '' : path.substring(0, slash);
}
