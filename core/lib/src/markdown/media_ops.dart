/// Markdown 里「媒体行」的增删改（纯文本操作，不依赖 Flutter，可单元测试）。
///
/// 媒体行指独占一行、且 form 为 `![](url)` 的行（可带 alt / title）。
/// 这些操作是媒体工具栏「复制 / 删除 / 上移 / 下移」的底层实现。
library;

/// 匹配「整行就是一张媒体」的正则，第 1 组是 url。
final RegExp mediaLinePattern =
    RegExp(r'^\s*!\[[^\]]*\]\(([^)\s]+)(?:\s+"[^"]*")?\)\s*$');

/// 该行若为媒体行，返回 url；否则返回 null。
String? mediaUrlOfLine(String line) {
  final m = mediaLinePattern.firstMatch(line);
  return m?.group(1);
}

/// 生成引用 [url] 的媒体 Markdown。
String mediaMarkdown(String url) => '![]($url)';

/// 找出所有引用 [url] 的行号（0 起）。
List<int> findMediaLines(String markdown, String url) {
  final lines = markdown.split('\n');
  final out = <int>[];
  for (var i = 0; i < lines.length; i++) {
    if (mediaUrlOfLine(lines[i]) == url) out.add(i);
  }
  return out;
}

/// 在第 [line] 行前插入媒体行（[line] 越界则追加到末尾）。
///
/// 媒体块独占一段：前后都会补空行，避免和相邻段落粘在一起。
String insertMediaLine(String markdown, String url, {int? line}) {
  final lines = markdown.split('\n');
  if (markdown.trim().isEmpty) return mediaMarkdown(url);
  final at = (line ?? lines.length).clamp(0, lines.length);

  final out = <String>[];
  for (var i = 0; i < lines.length; i++) {
    if (i == at) {
      if (out.isNotEmpty && out.last.trim().isNotEmpty) out.add('');
      out.add(mediaMarkdown(url));
      if (lines[i].trim().isNotEmpty) out.add('');
    }
    out.add(lines[i]);
  }
  if (at >= lines.length) {
    if (out.isNotEmpty && out.last.trim().isNotEmpty) out.add('');
    out.add(mediaMarkdown(url));
  }
  return out.join('\n');
}

/// 删除第一个引用 [url] 的媒体行；返回 (新文本, 是否删掉)。
(String, bool) removeMediaLine(String markdown, String url) {
  final idx = findMediaLines(markdown, url);
  if (idx.isEmpty) return (markdown, false);
  final lines = markdown.split('\n');
  lines.removeAt(idx.first);
  return (lines.join('\n'), true);
}

/// 复制第一个引用 [url] 的媒体行（插在它后面）。
(String, bool) duplicateMediaLine(String markdown, String url) {
  final idx = findMediaLines(markdown, url);
  if (idx.isEmpty) return (markdown, false);
  final lines = markdown.split('\n');
  lines.insert(idx.first + 1, lines[idx.first]);
  return (lines.join('\n'), true);
}

/// 把引用 [url] 的媒体行上移 / 下移一个「非空行组」。
///
/// 非空行组 = 由连续非空行组成的段落（段落、列表、代码块等）。
/// 已在最前 / 最后时原样返回。
String moveMediaLine(String markdown, String url, {required bool up}) {
  final idx = findMediaLines(markdown, url);
  if (idx.isEmpty) return markdown;
  final i = idx.first;
  final lines = markdown.split('\n');

  // 找相邻的非空组
  late int groupStart;
  late int groupEnd;

  if (up) {
    var e = i - 1;
    while (e >= 0 && lines[e].trim().isEmpty) {
      e--;
    }
    if (e < 0) return markdown; // 已是第一段
    var s = e;
    while (s - 1 >= 0 && lines[s - 1].trim().isNotEmpty) {
      s--;
    }
    groupStart = s;
    groupEnd = e;
  } else {
    var s = i + 1;
    while (s < lines.length && lines[s].trim().isEmpty) {
      s++;
    }
    if (s >= lines.length) return markdown; // 已是最后一段
    var e = s;
    while (e + 1 < lines.length && lines[e + 1].trim().isNotEmpty) {
      e++;
    }
    groupStart = s;
    groupEnd = e;
  }

  final List<String> result;
  if (up) {
    result = [
      ...lines.sublist(0, groupStart),
      mediaMarkdown(url),
      ...lines.sublist(groupEnd + 1, i),
      ...lines.sublist(groupStart, groupEnd + 1),
      ...lines.sublist(i + 1),
    ];
  } else {
    result = [
      ...lines.sublist(0, i),
      ...lines.sublist(groupStart, groupEnd + 1),
      ...lines.sublist(i + 1, groupStart),
      mediaMarkdown(url),
      ...lines.sublist(groupEnd + 1),
    ];
  }

  return _collapseBlankRuns(result).join('\n');
}

/// 把媒体行移到 [targetLine] 之前（供「拖动到某个块前面」使用）。
String moveMediaLineTo(String markdown, String url, int targetLine) {
  final idx = findMediaLines(markdown, url);
  if (idx.isEmpty) return markdown;
  final (without, ok) = removeMediaLine(markdown, url);
  if (!ok) return markdown;
  // 删掉后可能留下连续空行，先收一下再按目标行插入
  final cleaned = _collapseBlankRuns(without.split('\n')).join('\n');
  final at = targetLine > idx.first ? targetLine - 1 : targetLine;
  return insertMediaLine(cleaned, url, line: at);
}

List<String> _collapseBlankRuns(List<String> lines) {
  final out = <String>[];
  var blank = false;
  for (final line in lines) {
    final isBlank = line.trim().isEmpty;
    if (isBlank && blank) continue;
    blank = isBlank;
    out.add(line);
  }
  return out;
}
