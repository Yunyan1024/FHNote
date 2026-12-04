library;

import 'package:path_provider/path_provider.dart';

/// 外部存储里的 App 私有目录（存自定义存储根标记）。
Future<String?> externalStoragePath() async =>
    (await getExternalStorageDirectory())?.path;

/// App 文档目录（外部存储不可用时的兜底）。
Future<String?> appSupportPath() async =>
    (await getApplicationDocumentsDirectory())?.path;

/// 临时目录（下载 APK 用）。
Future<String?> tempDirPath() async => (await getTemporaryDirectory())?.path;
