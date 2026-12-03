import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

/// 媒体块（预览 / 复习卡里显示图片或视频封面）。
///
/// 交互：
/// - 点按：视频封面点击播放（[onTap]）；Live 图长按播放（[onLivePlay]）。
/// - 长按：呼出媒体工具栏（[onLongPressStart]）。
/// - 拖右上角 ⠿：斜向等比缩放，宽度比例在 0.1–1.0 之间（[onWidthChanged]）。
///
/// 缩放用「锚点 + 起始距离」算比例，按下角标立即接管手势（立即识别器），
/// 不会被外层列表的滚动抢走，所以跟手不卡。
class MediaBlock extends StatefulWidget {
  const MediaBlock({
    super.key,
    required this.url,
    required this.absPath,
    required this.isVideo,
    this.widthFactor = 1.0,
    this.onTap,
    this.onLongPressStart,
    this.isLive = false,
    this.onLivePlay,
    this.onLiveStop,
    this.onWidthChanged,
    this.onWidthChangeEnd,
    this.showResizeHandle = true,
  });

  /// Markdown 里记录的相对路径（用于 key / 定位）。
  final String url;

  /// 磁盘绝对路径（用于 `Image.file`）。
  final String absPath;

  /// 是否视频（渲染封面 + ▶）。
  final bool isVideo;

  /// 宽度比例（0.1–1.0）。
  final double widthFactor;

  final VoidCallback? onTap;

  /// 长按开始（带屏幕坐标，供媒体工具栏定位）。
  final void Function(Offset globalPosition)? onLongPressStart;

  /// 是否 Live 实况照片（显示 LIVE 角标）。
  final bool isLive;

  /// Live 图长按播放 / 松手停止。
  final VoidCallback? onLivePlay;
  final VoidCallback? onLiveStop;

  /// 拖角缩放过程中回调（用于实时改宽度）。
  final ValueChanged<double>? onWidthChanged;

  /// 拖角缩放结束（用于落盘）。
  final VoidCallback? onWidthChangeEnd;

  /// 是否显示右上角缩放角标（复习页关掉）。
  final bool showResizeHandle;

  @override
  State<MediaBlock> createState() => _MediaBlockState();
}

class _MediaBlockState extends State<MediaBlock> {
  static const double _minFactor = 0.1;
  static const double _maxFactor = 1.0;

  final GlobalKey _boxKey = GlobalKey();

  late double _factor = _clamp(widget.widthFactor);
  bool _resizing = false;

  // 缩放锚点（左下角）与按下时的几何量，整个拖拽过程保持不变。
  Offset _anchor = Offset.zero;
  double _startDist = 0;
  double _startFactor = 1;

  static double _clamp(double v) =>
      v.isNaN ? _maxFactor : v.clamp(_minFactor, _maxFactor).toDouble();

  @override
  void didUpdateWidget(covariant MediaBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.widthFactor != widget.widthFactor) {
      _factor = _clamp(widget.widthFactor);
    }
  }

  RenderBox? get _box {
    final ctx = _boxKey.currentContext;
    if (ctx == null) return null;
    final ro = ctx.findRenderObject();
    return ro is RenderBox ? ro : null;
  }

  /// 按下角标：记住锚点与起始距离，开始接管手势。
  Drag? _onHandleDown(Offset globalPos) {
    final box = _box;
    if (box == null || !box.hasSize) return null;
    final topLeft = box.localToGlobal(Offset.zero);
    final size = box.size;
    // 左下角为锚点：缩放时左下角不动
    _anchor = topLeft + Offset(0, size.height);
    _startDist = (globalPos - _anchor).distance;
    _startFactor = _factor;
    if (_startDist < 8) _startDist = 8; // 防抖：太近时给个下限
    setState(() => _resizing = true);
    return _MediaResizeDrag(this);
  }

  void _onHandleMove(Offset globalPos) {
    final dist = (globalPos - _anchor).distance;
    final next = _clamp(_startFactor * dist / _startDist);
    if ((next - _factor).abs() < 0.005) return;
    setState(() => _factor = next);
    widget.onWidthChanged?.call(next);
  }

  void _onHandleEnd() {
    if (!_resizing) return;
    setState(() => _resizing = false);
    widget.onWidthChangeEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;
        final blockWidth = (maxWidth * _factor)
            .clamp(24.0, maxWidth)
            .toDouble();

        Widget content = widget.isVideo
            ? _videoCover(colors, blockWidth)
            : _image(colors, blockWidth);

        if (widget.isLive) {
          content = GestureDetector(
            onLongPressStart: widget.onLivePlay == null
                ? null
                : (_) => widget.onLivePlay!(),
            onLongPressEnd: widget.onLiveStop == null
                ? null
                : (_) => widget.onLiveStop!(),
            child: Stack(
              children: [
                content,
                const Positioned(top: 8, left: 8, child: LiveBadge()),
              ],
            ),
          );
        }

        return GestureDetector(
          onTap: widget.onTap,
          onLongPressStart: widget.onLongPressStart == null
              ? null
              : (details) => widget.onLongPressStart!(details.globalPosition),
          child: SizedBox(
            key: _boxKey,
            width: blockWidth,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: content,
                  ),
                ),
                if (widget.showResizeHandle)
                  Positioned(top: 0, right: 0, child: _resizeHandle(colors)),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 右上角缩放角标：48×48 热区（比图标大，好按），立即接管手势。
  Widget _resizeHandle(NoteColors colors) {
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: <Type, GestureRecognizerFactory>{
        ImmediateMultiDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<
              ImmediateMultiDragGestureRecognizer
            >(() => ImmediateMultiDragGestureRecognizer(debugOwner: this), (
              instance,
            ) {
              instance.onStart = _onHandleDown;
            }),
      },
      child: SizedBox(
        width: 48,
        height: 48,
        child: Align(
          alignment: Alignment.topRight,
          child: Container(
            margin: const EdgeInsets.only(top: 6, right: 6),
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              color: _resizing
                  ? colors.accent.withValues(alpha: 0.9)
                  : Colors.black.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(Icons.drag_handle, size: 16, color: Colors.white),
          ),
        ),
      ),
    );
  }

  /// [width] 显式指定图片宽度，保证「宽度比例」一定作用到真正的图片上。
  Widget _image(NoteColors colors, double? width) {
    return Image.file(
      File(widget.absPath),
      key: Key('media-image-${widget.url}'),
      fit: BoxFit.fitWidth,
      width: width ?? double.infinity,
      errorBuilder: (context, error, stack) =>
          _fallback(colors, Icons.broken_image_outlined),
      frameBuilder: (context, child, frame, wasSync) {
        if (wasSync || frame != null) return child;
        return _placeholderBox(colors, Icons.image_outlined);
      },
    );
  }

  Widget _videoCover(NoteColors colors, double width) {
    return SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Container(
          key: Key('media-video-${widget.url}'),
          color: colors.side,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.play_arrow,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        widget.url.split('/').last,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: colors.text3),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fallback(NoteColors colors, IconData icon) {
    return _placeholderBox(
      colors,
      icon,
      label: '无法显示：${widget.url.split('/').last}',
    );
  }

  Widget _placeholderBox(NoteColors colors, IconData icon, {String? label}) {
    return Container(
      height: 120,
      color: colors.elev,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: colors.text3, size: 28),
          const SizedBox(height: 6),
          Text(
            label ?? '加载中…',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: colors.text3),
          ),
        ],
      ),
    );
  }
}

/// 缩放拖拽：把拖拽事件转给 MediaBlock 计算比例。
class _MediaResizeDrag extends Drag {
  _MediaResizeDrag(this.block);

  final _MediaBlockState block;

  @override
  void update(DragUpdateDetails details) {
    block._onHandleMove(details.globalPosition);
  }

  @override
  void end(DragEndDetails details) {
    block._onHandleEnd();
  }

  @override
  void cancel() {
    block._onHandleEnd();
  }
}

/// LIVE 角标（Live 实况照片）。
class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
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
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
