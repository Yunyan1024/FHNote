/// 从项目文档正文里读出它自己的版本号（「更新记录」页顶部展示用）。
///
/// 两份文档的版本写法不一样：
/// - PRD 顶部有一行 `> 当前版本：v1.12`
/// - 开发计划是一级标题 `# NoteCode 开发计划（v1.12）`
///
/// 读不出来就返回 `null`，界面显示「—」，不猜也不崩。
library;

/// PRD 的版本号（形如 `v1.12`）。
String? prdVersionOf(String markdown) {
  final m = RegExp(
    r'当前版本[:：]\s*v?([0-9]+(?:\.[0-9]+)*)',
  ).firstMatch(markdown);
  if (m != null) return 'v${m.group(1)}';
  return _firstHeadingVersion(markdown);
}

/// 开发计划的版本号（形如 `v1.12`）。
String? planVersionOf(String markdown) => _firstHeadingVersion(markdown);

/// 按文档 key 取版本（`prd` / `plan`）。
String? docVersionOf(String key, String markdown) =>
    key == 'prd' ? prdVersionOf(markdown) : planVersionOf(markdown);

/// 一级标题里第一个 `vX.Y` / `vX.Y.Z`。
String? _firstHeadingVersion(String markdown) {
  for (final line in markdown.split('\n')) {
    if (!line.startsWith('# ')) continue;
    final m = RegExp(r'v([0-9]+(?:\.[0-9]+){1,2})').firstMatch(line);
    if (m != null) return 'v${m.group(1)}';
    return null; // 只看第一个一级标题，避免抓到正文里的版本
  }
  return null;
}
