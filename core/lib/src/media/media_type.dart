/// 媒体类型识别。
///
/// 只依赖文件路径（扩展名），因此可被纯 Dart 单元测试覆盖，
/// 供 App 决定「按图片渲染」还是「按视频渲染」。
library;

import 'package:path/path.dart' as p;

/// 常见图片扩展名。
const Set<String> imageExtensions = {
  '.png',
  '.jpg',
  '.jpeg',
  '.gif',
  '.webp',
  '.bmp',
  '.heic',
  '.heif',
  '.avif',
};

/// 常见视频扩展名。
const Set<String> videoExtensions = {
  '.mp4',
  '.mov',
  '.webm',
  '.m4v',
  '.avi',
  '.mkv',
  '.3gp',
};

/// 媒体种类。
enum MediaKind { image, video, other }

/// 按扩展名判断媒体种类。
MediaKind mediaKindOf(String path) {
  final ext = p.extension(path).toLowerCase();
  if (imageExtensions.contains(ext)) return MediaKind.image;
  if (videoExtensions.contains(ext)) return MediaKind.video;
  return MediaKind.other;
}

/// 是否为图片路径。
bool isImagePath(String path) => mediaKindOf(path) == MediaKind.image;

/// 是否为视频路径。
bool isVideoPath(String path) => mediaKindOf(path) == MediaKind.video;

/// 是否为可渲染的媒体路径（图片或视频）。
bool isMediaPath(String path) => mediaKindOf(path) != MediaKind.other;

/// 判断 [videoPath] 是否是 [imagePath] 的「同名配对视频」。
///
/// Live 实况照片第一版采用「同名 JPEG/HEIC + MP4 配对」的通用方案
/// （见 DEVELOPMENT_PLAN 决策 D5）。例如：
/// `Attachments/a.jpg` + `Attachments/a.mp4` → 是配对。
bool isLivePair(String imagePath, String videoPath) {
  if (!isImagePath(imagePath) || !isVideoPath(videoPath)) return false;
  final dir = p.dirname(imagePath);
  final imageBase = p.basenameWithoutExtension(imagePath);
  final videoBase = p.basenameWithoutExtension(videoPath);
  return p.dirname(videoPath) == dir && imageBase == videoBase;
}

/// 未识别媒体时的兜底显示名。
String mediaDisplayName(String path) => p.basename(path);
