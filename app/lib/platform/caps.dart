/// 网页版能力开关（F-87 Web 版）。
///
/// 浏览器里没有文件系统，也没有 APK 安装器，这些入口在网页版直接隐藏，
/// 避免「点了会崩」。手机 / 桌面端全部为 true，行为不变。
library;

import 'package:flutter/foundation.dart' show kIsWeb;

/// 相册选图 / 本地视频播放 / 附件管理。
bool get supportsLocalMedia => !kIsWeb;

/// 检查更新并安装 APK。
bool get supportsUpdate => !kIsWeb;

/// 自定义存储文件夹。
bool get supportsCustomRoot => !kIsWeb;

/// 云备份（阿里云 OSS）。
bool get supportsCloudBackup => !kIsWeb;

/// 导出数据文件（融合约定 F-100）；网页版没有可写的本地目录。
bool get supportsFileExport => !kIsWeb;
