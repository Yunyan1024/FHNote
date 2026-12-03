import 'package:flutter/material.dart';
import 'package:notecode_app/video_engine.dart';

/// 测试用假播放引擎：不碰平台通道，只记录调用。
class FakeVideoEngine extends VideoEngine {
  FakeVideoEngine({
    this.initialDuration = const Duration(minutes: 2),
    this.initialPosition = Duration.zero,
    this.failing = false,
  });

  final Duration initialDuration;
  final Duration initialPosition;

  /// 模拟打不开视频。
  final bool failing;

  VideoProgress _value = const VideoProgress(idle: true);

  final List<String> calls = [];
  final List<double> speeds = [];
  final List<Duration> seeks = [];

  @override
  VideoProgress get value => _value;

  void setPosition(Duration position) {
    _value = VideoProgress(
      position: position,
      duration: _value.duration,
      isPlaying: _value.isPlaying,
    );
    notifyListeners();
  }

  VideoProgress _copy({bool? isPlaying}) => VideoProgress(
    position: _value.position,
    duration: _value.duration,
    isPlaying: isPlaying ?? _value.isPlaying,
    idle: _value.idle,
    error: _value.error,
  );

  @override
  Future<void> initialize() async {
    calls.add('initialize');
    if (failing) {
      _value = const VideoProgress(error: '假引擎：视频损坏');
    } else {
      _value = VideoProgress(
        position: initialPosition,
        duration: initialDuration,
        isPlaying: true,
      );
    }
    notifyListeners();
  }

  @override
  Future<void> play() async {
    calls.add('play');
    _value = _copy(isPlaying: true);
    notifyListeners();
  }

  @override
  Future<void> pause() async {
    calls.add('pause');
    _value = _copy(isPlaying: false);
    notifyListeners();
  }

  @override
  Future<void> seekTo(Duration position) async {
    calls.add('seek');
    seeks.add(position);
    _value = VideoProgress(
      position: position,
      duration: _value.duration,
      isPlaying: _value.isPlaying,
    );
    notifyListeners();
  }

  @override
  Future<void> setPlaybackSpeed(double speed) async {
    calls.add('speed');
    speeds.add(speed);
  }

  @override
  Future<void> setLooping(bool looping) async {
    calls.add('looping:$looping');
  }

  @override
  Future<void> setVolume(double volume) async {
    calls.add('volume:$volume');
  }

  @override
  Widget buildView() => const Center(
    child: SizedBox(key: Key('fake-video-view'), width: 100, height: 100),
  );

  @override
  Future<void> close() async {
    calls.add('close');
  }
}
