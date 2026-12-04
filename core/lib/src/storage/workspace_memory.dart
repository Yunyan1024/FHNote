/// Web 端工作区实现：全部数据放在内存里（配合浏览器存储层持久化）。
///
/// 与 `workspace.dart`（dart:io）暴露完全相同的公开 API，
/// 通过 `notecode_core.dart` 的条件导出在 Web 上替换掉 IO 版本。
///
/// 说明：附件相关能力在 Web 上由上层隐藏，这里提供安全占位（不抛异常）。
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../fsrs/card_index.dart';
import '../media/attachments.dart' as media;
import '../media/bookmark.dart';
import '../media/media_index.dart';
import '../models/note.dart';
import 'workspace_types.dart';

export 'workspace_types.dart';

/// 工作区管理（内存实现）。
class Workspace {
  Workspace(this.rootPath);

  final String rootPath;

  /// 相对路径 -> 文本内容。
  final Map<String, String> files = {};

  /// 相对路径 -> 字节（附件）。
  final Map<String, Uint8List> blobs = {};

  /// 目录集合（相对路径，'' 表示根）。
  final Set<String> dirs = {''};

  String get metaDir => p.join(rootPath, metaDirName);
  String get attachmentsRoot => p.join(rootPath, attachmentsDirName);

  Future<void> ensureDirs() async {
    dirs.add('');
    dirs.add(metaDirName);
  }

  String _rel(String rel) => rel.startsWith('/') ? rel.substring(1) : rel;

  Future<void> writeAttachmentBytes(List<int> bytes, String rel) async {
    blobs[_rel(rel)] = Uint8List.fromList(bytes);
    _ensureParents(_rel(rel));
  }

  Future<String> writeAttachment(List<int> bytes, String name) async {
    final rel = '$attachmentsDirName/${_uniqueName(name)}';
    await writeAttachmentBytes(bytes, rel);
    return rel;
  }

  String _uniqueName(String name) {
    var candidate = name;
    var i = 1;
    while (blobs.containsKey('$attachmentsDirName/$candidate')) {
      final ext = p.extension(name);
      final base = p.basenameWithoutExtension(name);
      candidate = '$base-${i++}$ext';
    }
    return candidate;
  }

  Future<List<String>> listAttachments() async =>
      blobs.keys.where((k) => k.startsWith('$attachmentsDirName/')).toList()
        ..sort();

  Future<bool> attachmentExists(String rel) async =>
      blobs.containsKey(_rel(rel));

  String attachmentAbsPath(String rel) => _rel(rel);

  Future<bool> deleteAttachment(String rel) async =>
      blobs.remove(_rel(rel)) != null;

  Future<void> deleteAttachmentData(String rel) async {
    blobs.remove(_rel(rel));
  }

  Future<List<media.AttachmentStat>> scanAttachments() async {
    final result = <media.AttachmentStat>[];
    for (final rel in await listAttachments()) {
      result.add(
        media.AttachmentStat(
          rel: rel,
          size: blobs[rel]?.length ?? 0,
          referencedBy: const [],
        ),
      );
    }
    return result;
  }

  Future<bool> compressAttachment(
    String rel, {
    int quality = 75,
    int maxSide = 2048,
  }) async => false;

  Future<List<WorkspaceEntry>> listTree() async => _listDir('');

  List<WorkspaceEntry> _listDir(String relDir) {
    final prefix = relDir.isEmpty ? '' : '$relDir/';
    final names = <String>{};
    for (final key in [...files.keys, ...blobs.keys]) {
      if (!key.startsWith(prefix)) continue;
      final rest = key.substring(prefix.length);
      names.add(rest.split('/').first);
    }
    for (final d in dirs) {
      if (!d.startsWith(prefix) || d == prefix) continue;
      final rest = d.substring(prefix.length);
      names.add(rest.split('/').first);
    }
    final entries = <WorkspaceEntry>[];
    for (final name in names) {
      final childRel = prefix + name;
      final isDir = dirs.contains(childRel) ||
          files.keys.any((k) => k.startsWith('$childRel/')) ||
          blobs.keys.any((k) => k.startsWith('$childRel/'));
      entries.add(
        WorkspaceEntry(
          name: name,
          type: isDir ? EntryType.folder : _typeForFile(name),
          relativePath: childRel,
          children: isDir ? _listDir(childRel) : const [],
        ),
      );
    }
    entries.sort((a, b) {
      if (a.isFolder != b.isFolder) return a.isFolder ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return entries;
  }

  EntryType _typeForFile(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.md')) return EntryType.note;
    if (lower.endsWith('.db.json')) return EntryType.database;
    if (lower.endsWith('.mm.json')) return EntryType.mindmap;
    return EntryType.file;
  }

  Future<Note> readNote(String relativePath) async {
    final rel = _rel(relativePath);
    final raw = files[rel];
    if (raw == null) throw StateError('笔记不存在：$rel');
    return Note.parse(rel, raw);
  }

  Future<void> writeNote(Note note) async {
    final rel = _rel(note.path);
    files[rel] = note.toMarkdown();
    _ensureParents(rel);
  }

  Future<Note> createNote(String relativePath, {String body = ''}) async {
    final rel = _rel(relativePath);
    final note = Note(path: rel, body: body);
    files[rel] = note.toMarkdown();
    _ensureParents(rel);
    return note;
  }

  Future<void> delete(String relativePath) async {
    final rel = _rel(relativePath);
    files.remove(rel);
    blobs.remove(rel);
    dirs.remove(rel);
    files.removeWhere((k, _) => k.startsWith('$rel/'));
    blobs.removeWhere((k, _) => k.startsWith('$rel/'));
    dirs.removeWhere((d) => d == rel || d.startsWith('$rel/'));
  }

  Future<bool> exists(String relativePath) async {
    final rel = _rel(relativePath);
    return files.containsKey(rel) ||
        blobs.containsKey(rel) ||
        dirs.contains(rel);
  }

  /// 重命名；与 IO 版对齐：笔记保留原扩展名，重名自动加序号，空名报错。
  Future<String> renameEntry(String relativePath, String newName) async {
    final rel = _rel(relativePath);
    final isDir = dirs.contains(rel);
    final parent = p.dirname(rel) == '.' ? '' : p.dirname(rel);
    final ext = isDir ? '' : p.extension(rel);
    final trimmed = newName.trim();
    if (trimmed.isEmpty) throw ArgumentError('名称不能为空');
    final raw = p.basename(trimmed);
    final base = isDir ? raw : p.basenameWithoutExtension(raw);
    if (base.isEmpty || base == '.') throw ArgumentError('名称不能为空');

    var candidate = '$base$ext';
    var i = 2;
    while (true) {
      final target = parent.isEmpty ? candidate : '$parent/$candidate';
      if (target == rel) return rel;
      if (!await exists(target)) {
        await _move(rel, target);
        return target;
      }
      candidate = '$base (${i++})$ext';
    }
  }

  Future<String> copyEntry(String relativePath) async {
    final rel = _rel(relativePath);
    final parent = p.dirname(rel) == '.' ? '' : p.dirname(rel);
    final name = p.basename(rel);
    final ext = p.extension(name);
    final base = p.basenameWithoutExtension(name);
    var target = parent.isEmpty ? '$base (副本)$ext' : '$parent/$base (副本)$ext';
    var i = 2;
    while (await exists(target)) {
      target = parent.isEmpty ? '$base (副本 $i)$ext' : '$parent/$base (副本 $i)$ext';
      i++;
    }
    for (final key in files.keys.toList()) {
      if (key == rel || key.startsWith('$rel/')) {
        files[target + key.substring(rel.length)] = files[key]!;
      }
    }
    for (final key in blobs.keys.toList()) {
      if (key == rel || key.startsWith('$rel/')) {
        blobs[target + key.substring(rel.length)] = blobs[key]!;
      }
    }
    for (final d in dirs.toList()) {
      if (d == rel || d.startsWith('$rel/')) {
        dirs.add(target + d.substring(rel.length));
      }
    }
    return target;
  }

  Future<void> _move(String from, String to) async {
    for (final key in files.keys.toList()) {
      if (key == from || key.startsWith('$from/')) {
        files[to + key.substring(from.length)] = files.remove(key)!;
      }
    }
    for (final key in blobs.keys.toList()) {
      if (key == from || key.startsWith('$from/')) {
        blobs[to + key.substring(from.length)] = blobs.remove(key)!;
      }
    }
    for (final d in dirs.toList()) {
      if (d == from || d.startsWith('$from/')) {
        dirs.remove(d);
        dirs.add(to + d.substring(from.length));
      }
    }
  }

  Future<List<String>> migrateNotesToRoot() async => const [];

  Future<List<String>> readRootOrder() async {
    final raw = files['$metaDirName/order.json'];
    if (raw == null) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) return decoded.map((e) => '$e').toList();
    } catch (_) {}
    return const [];
  }

  Future<void> writeRootOrder(List<String> order) async {
    files['$metaDirName/order.json'] = jsonEncode(order);
    _ensureParents('$metaDirName/order.json');
  }

  List<WorkspaceEntry> applyRootOrder(
    List<WorkspaceEntry> entries,
    List<String> order,
  ) => sortEntriesByOrder(entries, order);

  Future<WorkspaceConfig> readConfig() async {
    final data = await readMetaJson('config.json');
    return WorkspaceConfig.fromJson(data);
  }

  Future<void> writeConfig(WorkspaceConfig config) =>
      writeMetaJson('config.json', config.toJson());

  Future<Map<String, dynamic>> readMetaJson(String name) async {
    final raw = files['$metaDirName/$name'];
    if (raw == null) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return {};
  }

  Future<void> writeMetaJson(String name, Map<String, dynamic> data) async {
    files['$metaDirName/$name'] = jsonEncode(data);
    _ensureParents('$metaDirName/$name');
  }

  Future<CardIndex> readCardIndex() =>
      readMetaJson('cards.json').then(CardIndex.fromJson);

  Future<void> writeCardIndex(CardIndex index) =>
      writeMetaJson('cards.json', index.toJson());

  Future<MediaIndex> readMediaIndex() =>
      readMetaJson('media.json').then(MediaIndex.fromJson);

  Future<void> writeMediaIndex(MediaIndex index) =>
      writeMetaJson('media.json', index.toJson());

  Future<BookmarkIndex> readBookmarkIndex() =>
      readMetaJson('bookmarks.json').then(BookmarkIndex.fromJson);

  Future<void> writeBookmarkIndex(BookmarkIndex index) =>
      writeMetaJson('bookmarks.json', index.toJson());

  void _ensureParents(String rel) {
    var dir = p.dirname(rel);
    while (dir.isNotEmpty && dir != '.' && dir != '/') {
      dirs.add(dir);
      dir = p.dirname(dir);
    }
  }
}
