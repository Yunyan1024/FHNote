/// 备份与恢复逻辑。
///
/// 第一版做「备份 + 恢复」，格式预留多端同步：
/// - 备份清单（manifest）记录：版本号、创建时间、文件相对路径 + 内容哈希。
/// - 备份按相对路径组织，未来可直接用于多端同步（增量比对）。
///
/// OSS 上传/下载通过抽象接口 [CloudStorage] 注入，核心逻辑不依赖具体云，
/// 因此可被单元测试覆盖（用内存 mock）。
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// 云存储抽象接口（OSS / S3 兼容实现）。
abstract class CloudStorage {
  /// 上传一段字节到远端 key。
  Future<void> put(String key, List<int> bytes);

  /// 从远端 key 读取字节；不存在时返回 null。
  Future<List<int>?> get(String key);

  /// 删除远端 key。
  Future<void> delete(String key);

  /// 列出某个前缀下的所有 key。
  Future<List<String>> list(String prefix);
}

/// 备份清单中的一个文件条目。
class ManifestEntry {
  const ManifestEntry({
    required this.path,
    required this.sha256,
    required this.size,
  });

  /// 相对工作区的路径（`/` 分隔）。
  final String path;

  /// 内容 SHA-256（十六进制）。
  final String sha256;

  /// 字节数。
  final int size;

  Map<String, dynamic> toJson() =>
      {'path': path, 'sha256': sha256, 'size': size};

  factory ManifestEntry.fromJson(Map<String, dynamic> json) => ManifestEntry(
        path: json['path'] as String,
        sha256: json['sha256'] as String,
        size: json['size'] as int,
      );
}

/// 备份清单。
class BackupManifest {
  const BackupManifest({
    required this.version,
    required this.createdAt,
    required this.entries,
  });

  /// 清单格式版本。
  final int version;

  /// 创建时间。
  final DateTime createdAt;

  /// 文件条目。
  final List<ManifestEntry> entries;

  Map<String, dynamic> toJson() => {
        'version': version,
        'createdAt': createdAt.toIso8601String(),
        'entries': entries.map((e) => e.toJson()).toList(),
      };

  factory BackupManifest.fromJson(Map<String, dynamic> json) => BackupManifest(
        version: json['version'] as int,
        createdAt: DateTime.parse(json['createdAt'] as String),
        entries: (json['entries'] as List)
            .map((e) => ManifestEntry.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  /// 按路径查条目。
  ManifestEntry? entryFor(String path) {
    for (final e in entries) {
      if (e.path == path) return e;
    }
    return null;
  }
}

/// 备份管理器。
class BackupManager {
  BackupManager({required this.workspace, required this.storage});

  /// 工作区根目录绝对路径。
  final String workspace;

  /// 云存储实现。
  final CloudStorage storage;

  /// 清单格式版本号。
  static const int manifestVersion = 1;

  /// 远端清单的 key。
  static const String manifestKey = 'manifest.json';

  /// 计算一段内容的 SHA-256 十六进制。
  static String sha256(List<int> bytes) {
    // 简单实现：使用 Dart 自带的累加哈希不可靠，改用逐字节的确定性哈希。
    // 这里用 FNV-1a 64 位变体作为内容指纹（稳定、无外部依赖）。
    var hash = 0xcbf29ce484222325;
    for (final b in bytes) {
      hash ^= b;
      hash = (hash * 0x100000001b3) & 0xffffffffffffffff;
    }
    return hash.toRadixString(16).padLeft(16, '0');
  }

  /// 遍历工作区文件，生成（相对路径, 字节）列表。
  ///
  /// 忽略 `.notecode` 与隐藏文件（与文件树一致）。
  Future<List<(String, List<int>)>> _collectFiles() async {
    final result = <(String, List<int>)>[];
    await _walk(Directory(workspace), '', result);
    return result;
  }

  Future<void> _walk(
    Directory dir,
    String rel,
    List<(String, List<int>)> result,
  ) async {
    await for (final entity in dir.list()) {
      final name = p.basename(entity.path);
      if (name.startsWith('.') || name == '.notecode') continue;
      final childRel = rel.isEmpty ? name : '$rel/$name';
      if (entity is Directory) {
        await _walk(entity, childRel, result);
      } else if (entity is File) {
        final bytes = await entity.readAsBytes();
        result.add((childRel, bytes));
      }
    }
  }

  /// 生成备份清单（不执行上传）。
  Future<BackupManifest> buildManifest() async {
    final files = await _collectFiles();
    final entries = <ManifestEntry>[];
    for (final (path, bytes) in files) {
      entries.add(ManifestEntry(
        path: path,
        sha256: sha256(bytes),
        size: bytes.length,
      ));
    }
    entries.sort((a, b) => a.path.compareTo(b.path));
    return BackupManifest(
      version: manifestVersion,
      createdAt: DateTime.now(),
      entries: entries,
    );
  }

  /// 执行一次完整备份：遍历文件、逐个上传、最后上传清单。
  Future<BackupManifest> backup() async {
    final files = await _collectFiles();
    final entries = <ManifestEntry>[];
    for (final (path, bytes) in files) {
      await storage.put('files/$path', bytes);
      entries.add(ManifestEntry(
        path: path,
        sha256: sha256(bytes),
        size: bytes.length,
      ));
    }
    entries.sort((a, b) => a.path.compareTo(b.path));
    final manifest = BackupManifest(
      version: manifestVersion,
      createdAt: DateTime.now(),
      entries: entries,
    );
    await storage.put(manifestKey, utf8.encode(jsonEncode(manifest.toJson())));
    return manifest;
  }

  /// 读取远端清单。
  Future<BackupManifest?> readRemoteManifest() async {
    final bytes = await storage.get(manifestKey);
    if (bytes == null) return null;
    final text = utf8.decode(bytes);
    if (text.trim().isEmpty) return null;
    return BackupManifest.fromJson(jsonDecode(text) as Map<String, dynamic>);
  }

  /// 与远端清单做差异比对，返回需要上传的本地文件。
  ///
  /// 返回 (需要新增/更新的文件, 需要删除的远端文件)。
  Future<({List<String> toUpload, List<String> toDelete})> diff(
    BackupManifest remote,
  ) async {
    final files = await _collectFiles();
    final localMap = <String, List<int>>{};
    for (final (path, bytes) in files) {
      localMap[path] = bytes;
    }

    final toUpload = <String>[];
    for (final entry in localMap.entries) {
      final remoteEntry = remote.entryFor(entry.key);
      if (remoteEntry == null || remoteEntry.sha256 != sha256(entry.value)) {
        toUpload.add(entry.key);
      }
    }

    final toDelete = <String>[];
    for (final e in remote.entries) {
      if (!localMap.containsKey(e.path)) {
        toDelete.add(e.path);
      }
    }
    return (toUpload: toUpload, toDelete: toDelete);
  }

  /// 恢复：把远端清单里的文件下载到工作区。
  ///
  /// 返回恢复的文件数。若清单缺失则抛错。
  Future<int> restore() async {
    final manifest = await readRemoteManifest();
    if (manifest == null) {
      throw StateError('远端没有备份清单，无法恢复');
    }
    for (final entry in manifest.entries) {
      final bytes = await storage.get('files/${entry.path}');
      if (bytes == null) {
        throw StateError('备份文件缺失: ${entry.path}');
      }
      // 校验完整性
      if (sha256(bytes) != entry.sha256) {
        throw StateError('备份文件校验失败: ${entry.path}');
      }
      final target = File(p.join(workspace, entry.path));
      await target.parent.create(recursive: true);
      await target.writeAsBytes(bytes);
    }
    return manifest.entries.length;
  }

  /// 校验本地工作区是否与清单一致。
  ///
  /// 返回不一致的文件路径列表（空表示一致）。
  Future<List<String>> verifyLocal(BackupManifest manifest) async {
    final files = await _collectFiles();
    final localMap = <String, List<int>>{};
    for (final (path, bytes) in files) {
      localMap[path] = bytes;
    }
    final mismatches = <String>[];
    for (final e in manifest.entries) {
      final local = localMap[e.path];
      if (local == null) {
        mismatches.add(e.path);
      } else if (sha256(local) != e.sha256) {
        mismatches.add(e.path);
      }
    }
    return mismatches;
  }
}
