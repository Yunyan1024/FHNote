/// 工作区里与平台无关的类型与纯函数（Web 端共用，不依赖 dart:io）。
library;

/// 工作区条目类型。
enum EntryType { folder, note, database, mindmap, file }

/// 工作区中的一个条目（文件或文件夹）。
class WorkspaceEntry {
  const WorkspaceEntry({
    required this.name,
    required this.type,
    required this.relativePath,
    this.children = const [],
  });

  final String name;

  /// 条目类型。
  final EntryType type;

  /// 相对工作区根的路径（用 `/` 分隔）。
  final String relativePath;

  /// 子条目（仅文件夹）。
  final List<WorkspaceEntry> children;

  bool get isFolder => type == EntryType.folder;
}

/// 工作区配置。
class WorkspaceConfig {
  const WorkspaceConfig({this.name = 'NoteCode'});

  final String name;

  Map<String, dynamic> toJson() => {'name': name};

  factory WorkspaceConfig.fromJson(Map<String, dynamic> json) =>
      WorkspaceConfig(name: json['name'] as String? ?? 'NoteCode');
}

/// 元数据目录名。
const String metaDirName = '.notecode';

/// 附件目录名（图片 / 视频等媒体文件）。
const String attachmentsDirName = 'Attachments';

/// 由 App 管理、不当作普通文件夹展示的内部目录（v1.4）。
const List<String> internalDirNames = [
  'Notes',
  'Databases',
  'Mindmaps',
  attachmentsDirName,
];

/// 是否是内部目录名（首页不把这类目录当普通文件夹展示）。
bool isInternalDirName(String name) => internalDirNames.contains(name);

/// 按「最近动过」排序（F-92，文档页默认排序）。
///
/// 规则：时间新的在前；没有记录的排在后面；时间相同则文件夹优先，再按名称升序。
/// 时间戳由 App 层维护（`.notecode/recent.json`），不依赖文件系统 mtime ——
/// 网页版没有 mtime，两端要一致。
List<WorkspaceEntry> sortEntriesByRecent(
  List<WorkspaceEntry> entries,
  Map<String, int> recent,
) {
  final sorted = List<WorkspaceEntry>.of(entries);
  sorted.sort((a, b) {
    final ra = recent[a.relativePath] ?? 0;
    final rb = recent[b.relativePath] ?? 0;
    if (ra != rb) return rb.compareTo(ra);
    if (a.isFolder != b.isFolder) return a.isFolder ? -1 : 1;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return sorted;
}

/// 按保存的顺序排序条目：记录过的按 order 顺序排在前，
/// 其余条目文件夹在前、名称升序（相等时保持原顺序）。
List<WorkspaceEntry> sortEntriesByOrder(
  List<WorkspaceEntry> entries,
  List<String> order,
) {
  final index = <String, int>{};
  for (var i = 0; i < order.length; i++) {
    index[order[i]] = i;
  }
  final sorted = List<WorkspaceEntry>.of(entries);
  sorted.sort((a, b) {
    final ia = index[a.relativePath];
    final ib = index[b.relativePath];
    if (ia != null && ib != null) return ia.compareTo(ib);
    if (ia != null) return -1;
    if (ib != null) return 1;
    if (a.isFolder != b.isFolder) return a.isFolder ? -1 : 1;
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  });
  return sorted;
}

