/// 工作区存储层。
///
/// 管理「公开可见文件夹」里的文件树，以及 `.notecode/` 下的配套元数据。
///
/// 目录结构（来自 PRD §3.1）：
/// ```
/// NoteCode/
/// ├── .notecode/            # 配套元数据（不污染 Markdown）
/// │   ├── config.json       # 工作区配置
/// │   ├── cards.json        # 卡片索引（含 FSRS 状态）
/// │   └── views.json        # 多维表格视图配置
/// ├── Notes/                # 普通笔记
/// ├── Databases/            # 多维表格
/// └── Mindmaps/             # 思维导图
/// ```
///
/// 本模块为纯 Dart（依赖 dart:io），不依赖 Flutter，
/// 因此文件操作可被单元测试覆盖。
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../fsrs/card_index.dart';
import '../models/note.dart';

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

/// 工作区管理：文件树遍历与笔记读写。
class Workspace {
  Workspace(this.rootPath);

  /// 工作区根目录的绝对路径。
  final String rootPath;

  /// 元数据目录绝对路径。
  String get metaDir => p.join(rootPath, metaDirName);

  /// 根目录 [Directory]。
  Directory get root => Directory(rootPath);

  /// 读取整个工作区文件树。
  ///
  /// 忽略 `.notecode` 目录与隐藏文件。
  Future<List<WorkspaceEntry>> listTree() async {
    return _listDir(rootPath, '');
  }

  Future<List<WorkspaceEntry>> _listDir(
    String absPath,
    String relPath,
  ) async {
    final dir = Directory(absPath);
    final entries = <WorkspaceEntry>[];
    if (!await dir.exists()) return entries;

    await for (final entity in dir.list()) {
      final name = p.basename(entity.path);
      if (name.startsWith('.') || name == metaDirName) continue;

      final childRel = relPath.isEmpty ? name : '$relPath/$name';
      if (entity is Directory) {
        final children = await _listDir(entity.path, childRel);
        entries.add(WorkspaceEntry(
          name: name,
          type: EntryType.folder,
          relativePath: childRel,
          children: children,
        ));
      } else if (entity is File) {
        entries.add(WorkspaceEntry(
          name: name,
          type: _typeForFile(name),
          relativePath: childRel,
        ));
      }
    }

    // 文件夹在前，文件在后；各自按名称排序
    entries.sort((a, b) {
      if (a.isFolder != b.isFolder) return a.isFolder ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return entries;
  }

  /// 根据文件名推断条目类型。
  EntryType _typeForFile(String name) {
    final ext = p.extension(name).toLowerCase();
    if (ext == '.md') return EntryType.note;
    return EntryType.file;
  }

  /// 读取一条笔记（解析 frontmatter + 正文）。
  Future<Note> readNote(String relativePath) async {
    final file = File(p.join(rootPath, relativePath));
    final content = await file.readAsString();
    return Note.parse(relativePath, content);
  }

  /// 写回一条笔记（frontmatter + 正文序列化）。
  Future<void> writeNote(Note note) async {
    final file = File(p.join(rootPath, note.path));
    await file.parent.create(recursive: true);
    await file.writeAsString(note.toMarkdown());
  }

  /// 创建一条新笔记（默认空属性 + 空正文）。
  Future<Note> createNote(String relativePath, {String body = ''}) async {
    final note = Note(path: relativePath, body: body);
    await writeNote(note);
    return note;
  }

  /// 删除一条笔记或文件夹。
  Future<void> delete(String relativePath) async {
    final target = p.join(rootPath, relativePath);
    final type = FileSystemEntity.typeSync(target);
    if (type == FileSystemEntityType.directory) {
      await Directory(target).delete(recursive: true);
    } else {
      await File(target).delete();
    }
  }

  /// 判断条目是否存在。
  Future<bool> exists(String relativePath) async {
    return FileSystemEntity.typeSync(p.join(rootPath, relativePath)) !=
        FileSystemEntityType.notFound;
  }

  /// 读取工作区配置。
  Future<WorkspaceConfig> readConfig() async {
    final file = File(p.join(metaDir, 'config.json'));
    if (!await file.exists()) return const WorkspaceConfig();
    final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    return WorkspaceConfig.fromJson(json);
  }

  /// 写工作区配置。
  Future<void> writeConfig(WorkspaceConfig config) async {
    final file = File(p.join(metaDir, 'config.json'));
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(config.toJson()));
  }

  /// 读取元数据 JSON（如 cards.json / views.json）。
  Future<Map<String, dynamic>> readMetaJson(String name) async {
    final file = File(p.join(metaDir, name));
    if (!await file.exists()) return const {};
    final text = await file.readAsString();
    if (text.trim().isEmpty) return const {};
    return jsonDecode(text) as Map<String, dynamic>;
  }

  /// 写元数据 JSON。
  Future<void> writeMetaJson(String name, Map<String, dynamic> data) async {
    final file = File(p.join(metaDir, name));
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode(data));
  }

  /// 读取卡片索引（cards.json）。
  ///
  /// 文件不存在或为空时返回空索引。
  Future<CardIndex> readCardIndex() async {
    final file = File(p.join(metaDir, 'cards.json'));
    if (!await file.exists()) return CardIndex();
    final text = await file.readAsString();
    if (text.trim().isEmpty) return CardIndex();
    return CardIndex.decode(text);
  }

  /// 写卡片索引。
  Future<void> writeCardIndex(CardIndex index) async {
    await writeMetaJson('cards.json', index.toJson());
  }
}
