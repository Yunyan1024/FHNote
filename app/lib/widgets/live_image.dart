import 'package:flutter/material.dart';

import '../video_engine.dart';

/// LIVE 角标（Live 实况照片）。
class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('live-badge'),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(3),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.motion_photos_on, size: 11, color: Colors.white),
          SizedBox(width: 3),
          Text(
            'LIVE',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

/// Live 实况照片：图片 + LIVE 角标，长按播放配对视频（静音循环），松手回图片。
///
/// 视频引擎由本组件自己管理（第一次长按时创建），也可以从外部注入，
/// 这样 widget 测试能用一个假引擎验证「按下播放、松手暂停」。
class LiveImage extends StatefulWidget {
  const LiveImage({
    super.key,
    required this.image,
    required this.videoAbsPath,
    this.engine,
    this.showBadge = true,
    this.onPlayStateChanged,
  });

  /// 平时显示的图片（或视频封面）。
  final Widget image;

  /// 配对视频的绝对路径。
  final String videoAbsPath;

  /// 外部注入的播放引擎（测试用）；为 null 时自己建 [FileVideoEngine]。
  final VideoEngine? engine;

  /// 是否显示 LIVE 角标。
  final bool showBadge;

  /// 播放状态变化（true = 正在播动态）。
  final ValueChanged<bool>? onPlayStateChanged;

  @override
  State<LiveImage> createState() => _LiveImageState();
}

class _LiveImageState extends State<LiveImage> {
  VideoEngine? _engine;

  /// 引擎是否已经初始化过（只初始化一次）。
  bool _ready = false;

  bool _playing = false;

  @override
  void dispose() {
    final engine = _engine;
    if (engine != null) {
      engine.removeListener(_onEngineChanged);
      // 自己建的引擎要自己释放；外部注入的交给外部。
      if (widget.engine == null) engine.close();
    }
    super.dispose();
  }

  VideoEngine _ensureEngine() {
    final existing = _engine;
    if (existing != null) return existing;
    final engine = widget.engine ?? FileVideoEngine(widget.videoAbsPath);
    engine.addListener(_onEngineChanged);
    _engine = engine;
    return engine;
  }

  void _onEngineChanged() {
    final engine = _engine;
    if (engine == null || !mounted) return;
    // 播放出错时收回 Live 状态，继续显示静态图。
    if (engine.value.error != null && _playing) {
      setState(() => _playing = false);
    }
  }

  Future<void> _start() async {
    final engine = _ensureEngine();
    if (!_ready) {
      try {
        await engine.initialize();
      } catch (_) {
        return;
      }
      await engine.setLooping(true);
      await engine.setVolume(0);
      _ready = true;
    }
    if (!mounted || engine.value.error != null) return;
    await engine.seekTo(Duration.zero);
    await engine.play();
    if (!mounted) return;
    setState(() => _playing = true);
    widget.onPlayStateChanged?.call(true);
  }

  Future<void> _stop() async {
    final engine = _engine;
    if (engine == null || !_playing) return;
    await engine.pause();
    await engine.seekTo(Duration.zero);
    if (!mounted) return;
    setState(() => _playing = false);
    widget.onPlayStateChanged?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    final engine = _engine;
    final showVideo = _playing && engine != null && engine.value.error == null;

    return GestureDetector(
      key: const Key('live-image'),
      // 图片本身可能不吸手势（空的占位 / 透明区域），这里整块接管，
      // 保证长按一定生效。
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (_) => _start(),
      onLongPressEnd: (_) => _stop(),
      onLongPressCancel: _stop,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          showVideo ? engine.buildView() : widget.image,
          if (widget.showBadge && !showVideo)
            const Positioned(top: 8, left: 8, child: LiveBadge()),
        ],
      ),
    );
  }
}
