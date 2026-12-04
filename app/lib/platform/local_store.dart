/// 浏览器本地存储（网页版刷新后数据不丢，F-87）。
///
/// 手机端数据本来就落在文件系统里，这里的存储是空实现。
library;

export 'local_store_io.dart' if (dart.library.js_interop) 'local_store_web.dart';
