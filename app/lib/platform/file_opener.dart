/// 调系统应用打开本地文件（装 APK 用，F-87 Web 版降级）。
library;

export 'file_opener_io.dart' if (dart.library.js_interop) 'file_opener_web.dart';
