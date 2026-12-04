/// 把手机上的媒体文件复制进工作区（F-87 Web 版降级）。
library;

export 'media_copy_io.dart' if (dart.library.js_interop) 'media_copy_web.dart';
