/// 备份相关的纯类型（不依赖 dart:io，Web 端共用）。
library;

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

