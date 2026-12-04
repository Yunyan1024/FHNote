/// 平台相关文件能力的统一入口（F-87 Web 版）。
///
/// 手机 / 桌面用 `dart:io`，浏览器用空实现：网页版不支持本地文件，
/// 相关入口在界面上直接隐藏，这里的实现只保证「编译得过、点不到」。
library;

export 'local_fs_io.dart' if (dart.library.js_interop) 'local_fs_web.dart';
