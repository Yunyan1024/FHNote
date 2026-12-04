library;

import 'package:video_player/video_player.dart';

/// 网页版不播放本地视频文件，返回 null 让上层给提示。
VideoPlayerController? fileVideoController(String path) => null;
