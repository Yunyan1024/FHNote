import 'package:image_picker/image_picker.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import 'platform/local_fs.dart';

/// 从相册选中的一个媒体文件。
class PickedMedia {
  const PickedMedia({
    required this.path,
    required this.kind,
    this.isLive = false,
    this.liveVideoPath,
  });

  /// 源文件绝对路径。
  final String path;

  /// 媒体种类（图片 / 视频）。
  final nc.MediaKind kind;

  /// 是否是 Live 实况照片（同目录存在同名视频）。
  final bool isLive;

  /// Live 图配对的视频绝对路径。
  final String? liveVideoPath;
}

/// 媒体选择器接口。
///
/// 抽成接口是为了让 widget 测试注入假实现（真实现依赖系统相册）。
abstract class MediaPicker {
  /// 从相册选一张图片（同时识别 Live 图配对）。
  Future<PickedMedia?> pickImage();

  /// 从相册选一个视频。
  Future<PickedMedia?> pickVideo();
}

/// 真实实现：系统相册（`image_picker`，Android 13+ 走系统 Photo Picker，无需存储权限）。
class GalleryMediaPicker implements MediaPicker {
  GalleryMediaPicker({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedMedia?> pickImage() async {
    final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
    if (file == null) return null;
    final liveVideo = findLivePairVideo(file.path);
    return PickedMedia(
      path: file.path,
      kind: nc.MediaKind.image,
      isLive: liveVideo != null,
      liveVideoPath: liveVideo,
    );
  }

  @override
  Future<PickedMedia?> pickVideo() async {
    final XFile? file = await _picker.pickVideo(source: ImageSource.gallery);
    if (file == null) return null;
    return PickedMedia(path: file.path, kind: nc.MediaKind.video);
  }

  /// 同目录下是否存在同名视频（Live 图第一版识别方案，见计划决策 D5）。
  static String? findLivePairVideo(String imagePath) {
    final dot = imagePath.lastIndexOf('.');
    if (dot <= 0) return null;
    final base = imagePath.substring(0, dot);
    for (final ext in const ['.mp4', '.MP4', '.mov', '.MOV']) {
      final candidate = '$base$ext';
      if (!fileExistsSync(candidate)) continue;
      final relPair = nc.isLivePair(
        imagePath.split('/').last,
        candidate.split('/').last,
      );
      if (relPair) return candidate;
    }
    return null;
  }
}
