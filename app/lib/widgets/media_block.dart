import 'dart:io';

import 'package:flutter/material.dart';

import '../theme.dart';

/// 媒体块（预览 / 复习卡里显示图片或视频封面）。
///
/// 宽度用 [widthFactor] 表示（相对可用宽度的比例，1.0 = 铺满）。
/// 长按、点击、缩放角标由上层接入；本组件只负责画。
class MediaBlock extends StatelessWidget {
  const MediaBlock({
    super.key,
    required this.url,
    required this.absPath,
    required this.isVideo,
    this.widthFactor = 1.0,
    this.onTap,
    this.onLongPress,
    this.isLive = false,
    this.onLivePlay,
    this.onLiveStop,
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
  final VoidCallback? onLongPress;

  /// 是否 Live 实况照片（显示 LIVE 角标）。
  final bool isLive;

  /// Live 图长按播放 / 松手停止。
  final VoidCallback? onLivePlay;
  final VoidCallback? onLiveStop;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    final factor = widthFactor.clamp(0.1, 1.0);

    Widget content = isVideo ? _videoCover(colors) : _image(colors);

    if (isLive) {
      content = GestureDetector(
        onLongPressStart: onLivePlay == null ? null : (_) => onLivePlay!(),
        onLongPressEnd: onLiveStop == null ? null : (_) => onLiveStop!(),
        child: Stack(
          children: [
            content,
            const Positioned(top: 8, left: 8, child: _LiveBadge()),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: FractionallySizedBox(
        widthFactor: factor,
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: content,
          ),
        ),
      ),
    );
  }

  Widget _image(NoteColors colors) {
    return Image.file(
      File(absPath),
      key: Key('media-image-$url'),
      fit: BoxFit.fitWidth,
      width: double.infinity,
      errorBuilder: (context, error, stack) =>
          _fallback(colors, Icons.broken_image_outlined),
      frameBuilder: (context, child, frame, wasSync) {
        if (wasSync || frame != null) return child;
        return _placeholderBox(colors, Icons.image_outlined);
      },
    );
  }

  Widget _videoCover(NoteColors colors) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        key: Key('media-video-$url'),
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
                      url.split('/').last,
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
    );
  }

  Widget _fallback(NoteColors colors, IconData icon) {
    return _placeholderBox(colors, icon, label: '无法显示：${url.split('/').last}');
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

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();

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
