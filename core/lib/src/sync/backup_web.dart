/// Web 端备份替身：浏览器上不提供 S3 备份（入口已在界面隐藏）。
library;

import 'backup_types.dart';

export 'backup_types.dart';

/// 备份管理器（Web 替身，调用即抛 UnsupportedError）。
class BackupManager {
  BackupManager({required this.workspace, required this.storage});

  final String workspace;
  final CloudStorage storage;

  static const int manifestVersion = 1;
  static const String manifestKey = 'manifest.json';

  static String sha256(List<int> bytes) => '';

  Future<BackupManifest> backup() async =>
      throw UnsupportedError('网页版暂不支持备份');

  Future<BackupManifest?> readRemoteManifest() async =>
      throw UnsupportedError('网页版暂不支持备份');

  Future<int> restore() async => throw UnsupportedError('网页版暂不支持备份');

  Future<List<String>> verifyLocal(BackupManifest manifest) async =>
      throw UnsupportedError('网页版暂不支持备份');
}
