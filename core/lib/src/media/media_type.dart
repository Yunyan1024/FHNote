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

/// Live 配对视频的候选扩展名（同名不同扩展名，按优先级）。
const List<String> liveVideoExtensions = ['.mp4', '.mov', '.m4v'];

/// Live 实况照片识别器（可注入文件探测，便于纯 Dart 测试）。
///
/// 第一版只做「同名图片 + 视频配对」的通用方案（见 DEVELOPMENT_PLAN 决策 D5）；
/// 厂商私有格式（Google XMP 微视频、三星 Motion Photo）留待第二版。
class LiveDetector {
  const LiveDetector({required this.exists});

  /// 文件是否存在（真实实现传 `File(path).existsSync`）。
  final bool Function(String path) exists;

  /// 找 [imagePath] 的同名配对视频；没有返回 null。
  String? pairedVideoOf(String imagePath) {
    if (!isImagePath(imagePath)) return null;
    final dir = p.dirname(imagePath);
    final base = p.basenameWithoutExtension(imagePath);
    for (final ext in liveVideoExtensions) {
      for (final candidate in [base + ext, base + ext.toUpperCase()]) {
        final path = dir == '.' || dir.isEmpty ? candidate : '$dir/$candidate';
        if (exists(path)) return path;
      }
    }
    return null;
  }

  /// 是否 Live 实况照片。
  bool isLive(String imagePath) => pairedVideoOf(imagePath) != null;
}

/// 便捷函数：用 [exists] 探测 [imagePath] 的配对视频。
String? findLivePairVideo(
  String imagePath, {
  required bool Function(String path) exists,
}) =>
    LiveDetector(exists: exists).pairedVideoOf(imagePath);
