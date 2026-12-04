/// 工作区存储层。
///
/// 管理「公开可见文件夹」里的文件树，以及 `.notecode/` 下的配套元数据。
///
/// 目录结构（v1.4 起，来自 PRD §4.4）：
/// ```
/// 工作区/
/// ├── .notecode/            # 配套元数据（不污染 Markdown）
/// │   ├── config.json       # 工作区配置
/// │   ├── cards.json        # 卡片索引（含 FSRS 状态）
/// │   ├── order.json        # 首页条目顺序（v1.4）
/// │   └── views.json        # 多维表格视图配置
/// ├── 任意笔记.md            # 普通笔记直接放根目录
/// ├── 任意文件夹/            # 用户自建
/// ├── Databases/            # 多维表格（用到才建）
/// ├── Mindmaps/             # 思维导图（用到才建）
/// └── Attachments/          # 图片 / 视频等附件（用到才建）
/// ```
///
/// v1.3 及以前会预建 Notes/Databases/Mindmaps/Attachments 四个目录；
/// 现在只在需要时创建，旧工作区的 `Notes/` 由 [migrateNotesToRoot] 迁到根目录。
///
/// 本模块为纯 Dart（依赖 dart:io），不依赖 Flutter，
/// 因此文件操作可被单元测试覆盖。
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../fsrs/card_index.dart';
import '../media/attachments.dart' as media;
import '../media/bookmark.dart';
import '../media/media_index.dart';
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

/// 工作区管理：文件树遍历与笔记读写。
class Workspace {
  Workspace(this.rootPath);

  /// 工作区根目录的绝对路径。
  final String rootPath;

  /// 元数据目录绝对路径。
  String get metaDir => p.join(rootPath, metaDirName);

  /// 根目录 [Directory]。
  Directory get root => Directory(rootPath);

  /// 附件目录绝对路径。
  String get attachmentsRoot => p.join(rootPath, attachmentsDirName);

  /// 附件目录 [Directory]。
  Directory get attachmentsDir => Directory(attachmentsRoot);

  /// 建好工作区骨架：根目录 + `.notecode`。
  ///
  /// v1.4 起不再预建 Notes / Databases / Mindmaps / Attachments；
  /// 这些目录在真正用到时按需创建（[attachmentsDir]、数据库 / 导图写文件时）。
  Future<void> ensureDirs() async {
    await root.create(recursive: true);
    await Directory(metaDir).create(recursive: true);
  }

  /// 把本地文件复制进附件目录，返回相对工作区根的路径。
  ///
  /// 返回形如 `Attachments/a.png`（统一用 `/` 分隔，可直接写进 Markdown）。
  /// [name] 可指定目标文件名；重名时自动追加 `-1`、`-2`… 序号。
  Future<String> copyAttachment(File src, {String? name}) async {
    await attachmentsDir.create(recursive: true);
    final desired = _sanitizeFileName(name ?? p.basename(src.path));
    final rel = _uniqueAttachmentRel(desired);
    await src.copy(p.join(rootPath, rel));
    return rel;
  }

  /// 把内存字节写进附件目录（供测试与「另存为」使用）。
  Future<String> writeAttachment(List<int> bytes, String name) async {
    await attachmentsDir.create(recursive: true);
    final desired = _sanitizeFileName(name);
    final rel = _uniqueAttachmentRel(desired);
    await File(p.join(rootPath, rel)).writeAsBytes(bytes);
    return rel;
  }

  /// 列出附件目录下所有文件（相对工作区根的路径，按名称排序）。
  ///
  /// 不存在附件目录时返回空列表；子目录内容也会递归列出。
  Future<List<String>> listAttachments() async {
    if (!await attachmentsDir.exists()) return const [];
    final out = <String>[];
    await for (final entity in Directory(attachmentsRoot).list()) {
      final name = p.basename(entity.path);
      if (name.startsWith('.')) continue;
      if (entity is File) {
        out.add('$attachmentsDirName/$name');
      } else if (entity is Directory) {
        await for (final sub in entity.list(recursive: true)) {
          if (sub is File) {
            final rel = sub.path.substring(rootPath.length + 1);
            out.add(rel.replaceAll('\\', '/'));
          }
        }
      }
    }
    out.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return out;
  }

  /// 附件是否存在。
  Future<bool> attachmentExists(String rel) => File(_absFor(rel)).exists();

  /// 附件绝对路径（供 App 用 `Image.file` / 视频播放器打开）。
  String attachmentAbsPath(String rel) => _absFor(rel);

  /// 删除一个附件；返回是否真的删掉了。
  Future<bool> deleteAttachment(String rel) async {
    final f = File(_absFor(rel));
    if (!await f.exists()) return false;
    await f.delete();
    return true;
  }

  String _absFor(String rel) => p.isAbsolute(rel) ? rel : p.join(rootPath, rel);

  /// 去掉路径分隔符等不安全字符，保留扩展名。
  String _sanitizeFileName(String name) {
    var base = p.basename(name.replaceAll('\\', '/')).trim();
    base = base.replaceAll(RegExp(r'[\/]'), '_');
    if (base.isEmpty || base == '.' || base == '..') base = 'file';
    return base;
  }

  /// 生成不与现有附件冲突的相对路径（`Attachments/<name>`）。
  String _uniqueAttachmentRel(String name) {
    var candidate = '$attachmentsDirName/$name';
    if (!File(p.join(rootPath, candidate)).existsSync()) return candidate;
    final base = p.basenameWithoutExtension(name);
    final ext = p.extension(name);
    var i = 1;
    while (File(p.join(rootPath, '$attachmentsDirName/$base-$i$ext'))
        .existsSync()) {
      i++;
    }
    return '$attachmentsDirName/$base-$i$ext';
  }

  /// 扫描附件：占用大小 + 被哪些笔记引用（PRD 5.19 附件管理）。
  Future<List<media.AttachmentStat>> scanAttachments() async {
    final attachments = await listAttachments();
    final notes = <String, String>{};
    for (final entry in await listTree()) {
      for (final noteRel in _collectNotePaths(entry)) {
        try {
          notes[noteRel] = (await readNote(noteRel)).body;
        } catch (_) {
          // 读不动的笔记跳过，不影响其它统计
        }
      }
    }
    return media.scanAttachments(
      attachments: attachments,
      noteBodies: notes,
      sizeOf: (rel) {
        try {
          return File(_absFor(rel)).lengthSync();
        } catch (_) {
          return 0;
        }
      },
    );
  }

  List<String> _collectNotePaths(WorkspaceEntry entry) {
    final out = <String>[];
    void walk(WorkspaceEntry e) {
      if (e.isFolder) {
        for (final child in e.children) {
          walk(child);
        }
      } else if (e.type == EntryType.note) {
        out.add(e.relativePath);
      }
    }

    walk(entry);
    return out;
  }

  /// 压缩一张图片附件：重新编码成更小的 JPEG。
  ///
  /// 返回是否真的变小并写回；解码失败 / 不是图片 / 没变小都返回 false（保留原文件）。
  Future<bool> compressAttachment(
    String rel, {
    int quality = 75,
    int maxSide = 2048,
  }) async {
    if (!media.isCompressibleImage(rel)) return false;
    final file = File(_absFor(rel));
    if (!await file.exists()) return false;
    final bytes = await file.readAsBytes();
    final out = media.compressImageBytes(
      bytes,
      quality: quality,
      maxSide: maxSide,
    );
    if (out == null) return false;
    await file.writeAsBytes(out, flush: true);
    return true;
  }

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

  /// 重命名条目（文件或文件夹）。
  ///
  /// 重名时自动追加序号（`名字 (2).md`）；文件夹取新名字原样使用。
  /// 返回重命名后的相对路径。
  Future<String> renameEntry(String relativePath, String newName) async {
    final absTarget = _absFor(relativePath);
    final type = FileSystemEntity.typeSync(absTarget);
    if (type == FileSystemEntityType.notFound) {
      throw StateError('条目不存在：$relativePath');
    }
    final isDir = type == FileSystemEntityType.directory;
    final parent = p.dirname(relativePath);
    final parentRel = parent == '.' ? '' : parent;
    final ext = isDir ? '' : p.extension(relativePath);
    final trimmed = newName.trim();
    if (trimmed.isEmpty) throw ArgumentError('名称不能为空');
    final raw = p.basename(trimmed);
    final base = isDir
        ? _sanitizeFileName(raw)
        : _sanitizeFileName(p.basenameWithoutExtension(raw));
    if (base.isEmpty || base == '.') {
      throw ArgumentError('名称不能为空');
    }

    var candidate = '$base$ext';
    var i = 2;
    while (true) {
      final rel = parentRel.isEmpty ? candidate : '$parentRel/$candidate';
      if (rel == relativePath) return relativePath;
      if (!await exists(rel)) {
        if (isDir) {
          await Directory(absTarget).rename(p.join(rootPath, rel));
        } else {
          await File(absTarget).rename(p.join(rootPath, rel));
        }
        return rel;
      }
      candidate = '$base ($i)$ext';
      i++;
    }
  }

  /// 复制条目（文件夹递归复制），复制件命名为 `名字 (副本).md`；
  /// 重名继续追加序号。返回复制件的相对路径。
  Future<String> copyEntry(String relativePath) async {
    final absSrc = _absFor(relativePath);
    final type = FileSystemEntity.typeSync(absSrc);
    if (type == FileSystemEntityType.notFound) {
      throw StateError('条目不存在：$relativePath');
    }
    final isDir = type == FileSystemEntityType.directory;
    final rel = relativePath.replaceAll('\\', '/');
    final parent = p.dirname(rel);
    final parentRel = parent == '.' ? '' : parent;
    final ext = isDir ? '' : p.extension(rel);
    final base = isDir
        ? p.basename(rel)
        : p.basenameWithoutExtension(p.basename(rel));

    var candidate = '$base (副本)$ext';
    var i = 2;
    while (await exists(parentRel.isEmpty ? candidate : '$parentRel/$candidate')) {
      candidate = '$base (副本 $i)$ext';
      i++;
    }
    final destRel = parentRel.isEmpty ? candidate : '$parentRel/$candidate';
    final destAbs = p.join(rootPath, destRel);
    if (isDir) {
      await _copyDir(Directory(absSrc), Directory(destAbs));
    } else {
      await File(absSrc).copy(destAbs);
    }
    return destRel;
  }

  Future<void> _copyDir(Directory src, Directory dest) async {
    await dest.create(recursive: true);
    await for (final entity in src.list()) {
      final name = p.basename(entity.path);
      if (entity is Directory) {
        await _copyDir(entity, Directory(p.join(dest.path, name)));
      } else if (entity is File) {
        await entity.copy(p.join(dest.path, name));
      }
    }
  }

  /// 把旧版 `Notes/` 里的条目迁移到工作区根目录（v1.4 改版）。
  ///
  /// 重名自动加序号（`名字 (2).md`）；单个条目失败保留原文件并跳过。
  /// `Notes/` 迁移后为空则删除。返回迁移后的相对路径列表。
  Future<List<String>> migrateNotesToRoot() async {
    final notesDir = Directory(p.join(rootPath, 'Notes'));
    if (!await notesDir.exists()) return const [];

    final moved = <String>[];
    for (final entity in await notesDir.list().toList()) {
      final name = p.basename(entity.path);
      if (name.startsWith('.')) continue;
      final isDir = entity is Directory;
      final ext = isDir ? '' : p.extension(name);
      final base = isDir ? name : p.basenameWithoutExtension(name);

      var candidate = name;
      var i = 1;
      while (await exists(candidate)) {
        i++;
        candidate = '$base ($i)$ext';
      }
      try {
        if (entity is Directory) {
          await entity.rename(p.join(rootPath, candidate));
        } else if (entity is File) {
          await entity.rename(p.join(rootPath, candidate));
        } else {
          continue;
        }
      } catch (_) {
        continue; // 失败的条目原地不动
      }
      moved.add(candidate);
    }

    try {
      if ((await notesDir.list().toList()).isEmpty) {
        await notesDir.delete();
      }
    } catch (_) {
      // 删不掉就留着，不影响数据
    }
    return moved;
  }

  /// 读取首页条目顺序（`.notecode/order.json`）。
  ///
  /// 文件缺失或内容损坏时返回空列表（界面按默认顺序显示，不抛错）。
  Future<List<String>> readRootOrder() async {
    try {
      final json = await readMetaJson('order.json');
      final list = json['order'];
      if (list is! List) return const [];
      return list.whereType<String>().toList();
    } catch (_) {
      return const [];
    }
  }

  /// 保存首页条目顺序。
  Future<void> writeRootOrder(List<String> order) =>
      writeMetaJson('order.json', {'order': order});

  /// 按保存的顺序排序首页条目；未记录过的条目排后面（文件夹在前，名称升序）。
  List<WorkspaceEntry> applyRootOrder(
    List<WorkspaceEntry> entries,
    List<String> order,
  ) =>
      sortEntriesByOrder(entries, order);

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

  /// 读取媒体排版索引（media.json）。不存在时返回空索引。
  Future<MediaIndex> readMediaIndex() async {
    final json = await readMetaJson('media.json');
    if (json.isEmpty) return MediaIndex();
    return MediaIndex.fromJson(json);
  }

  /// 写媒体排版索引（宽度比例 / Live 配对）。
  Future<void> writeMediaIndex(MediaIndex index) async {
    await writeMetaJson('media.json', index.toJson());
  }

  /// 读取视频书签索引（bookmarks.json）。不存在时返回空索引。
  Future<BookmarkIndex> readBookmarkIndex() async {
    final json = await readMetaJson('bookmarks.json');
    if (json.isEmpty) return BookmarkIndex();
    return BookmarkIndex.fromJson(json);
  }

  /// 写视频书签索引。
  Future<void> writeBookmarkIndex(BookmarkIndex index) async {
    await writeMetaJson('bookmarks.json', index.toJson());
  }
}
