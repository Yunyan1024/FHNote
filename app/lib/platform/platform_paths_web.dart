library;

/// 浏览器里没有可写目录：返回 null，调用方据此降级。
Future<String?> externalStoragePath() async => null;

Future<String?> appSupportPath() async => null;

Future<String?> tempDirPath() async => null;
