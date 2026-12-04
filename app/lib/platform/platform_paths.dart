/// 平台目录位置（F-87 Web 版）：手机走 path_provider，浏览器没有目录。
library;

export 'platform_paths_io.dart'
    if (dart.library.js_interop) 'platform_paths_web.dart';
