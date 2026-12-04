import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'platform/video_source.dart';

/// 播放进度快照（与播放器实现解耦，方便测试）。
class VideoProgress {
  const VideoProgress({
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.isPlaying = false,
    this.idle = false,
    this.error,
  });

  final Duration position;
  final Duration duration;
  final bool isPlaying;

  /// 还没初始化好。
  final bool idle;

  /// 出错信息（解码失败等）。
  final String? error;

  /// 播放进度 0–1。
  double get fraction {
    final total = duration.inMilliseconds;
    if (total <= 0) return 0;
    return (position.inMilliseconds / total).clamp(0.0, 1.0);
  }
}

/// 视频播放引擎接口。
///
/// 真实实现用 `video_player`（[FileVideoEngine]），widget 测试注入假实现，
/// 因为插件依赖平台通道、在测试环境里跑不起来。
abstract class VideoEngine extends ChangeNotifier {
  VideoProgress get value;

  Future<void> initialize();
  Future<void> play();
  Future<void> pause();
  Future<void> seekTo(Duration position);
  Future<void> setPlaybackSpeed(double speed);

  /// 是否循环播放（Live 实况照片用）。
  Future<void> setLooping(bool looping);

  /// 设置音量 0–1（Live 实况照片静音播放）。
  Future<void> setVolume(double volume);

  /// 渲染视频画面。
  Widget buildView();

  /// 释放资源。
  Future<void> close();
}

/// 基于 `video_player` 的本地文件播放实现。
class FileVideoEngine extends VideoEngine {
  FileVideoEngine(this.path);

  final String path;

  VideoPlayerController? _controller;
  VideoProgress _value = const VideoProgress(idle: true);

  @override
  VideoProgress get value => _value;

  VideoPlayerController? get controller => _controller;

  @override
  Future<void> initialize() async {
    final controller = fileVideoController(path);
    if (controller == null) {
      _value = const VideoProgress(error: '网页版不支持播放本地视频');
      notifyListeners();
      return;
    }
    _controller = controller;
    controller.addListener(_sync);
    try {
      await controller.initialize();
    } catch (e) {
      _value = VideoProgress(error: '打不开这个视频：$e');
      notifyListeners();
      return;
    }
    _sync();
    await controller.play();
    _sync();
  }

  void _sync() {
    final c = _controller;
    if (c == null) return;
    final v = c.value;
    _value = VideoProgress(
      position: v.position,
      duration: v.duration,
      isPlaying: v.isPlaying,
      idle: !v.isInitialized,
      error: v.hasError ? (v.errorDescription ?? '播放失败') : null,
    );
    notifyListeners();
  }

  @override
  Future<void> play() async {
    await _controller?.play();
    _sync();
  }

  @override
  Future<void> pause() async {
    await _controller?.pause();
    _sync();
  }

  @override
  Future<void> seekTo(Duration position) async {
    await _controller?.seekTo(position);
    _sync();
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    await _controller?.setPlaybackSpeed(speed);
  }

  @override
  Future<void> setLooping(bool looping) async {
    await _controller?.setLooping(looping);
  }

  @override
  Future<void> setVolume(double volume) async {
    await _controller?.setVolume(volume.clamp(0.0, 1.0));
  }

  @override
  Widget buildView() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) {
      return const Center(
        child: Icon(Icons.movie_outlined, color: Colors.white24, size: 64),
      );
    }
    return AspectRatio(
      aspectRatio: c.value.aspectRatio <= 0 ? 16 / 9 : c.value.aspectRatio,
      child: VideoPlayer(c),
    );
  }

  @override
  Future<void> close() async {
    final c = _controller;
    _controller = null;
    c?.removeListener(_sync);
    await c?.dispose();
  }
}
