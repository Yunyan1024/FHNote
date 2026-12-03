import 'package:flutter/material.dart';

import '../theme.dart';

/// 媒体工具栏动作。
enum MediaAction { copy, delete, moveToOtherNote, moveInDoc, width, play }

/// 媒体工具栏结果（宽度比例时带 [width]）。
class MediaToolbarResult {
  const MediaToolbarResult(this.action, {this.width});

  final MediaAction action;

  /// 仅 [MediaAction.width]：0.1 / 0.25 / 0.5 / 0.75 / 1.0。
  final double? width;
}

/// 宽度比例预设（PRD 5.13：10% / 25% / 50% / 75% / 100%）。
const List<double> kMediaWidthPresets = [0.1, 0.25, 0.5, 0.75, 1.0];

String widthPresetLabel(double w) => '${(w * 100).round()}%';

/// 长按媒体块后呼出的浮动工具栏（浮在块附近）。
///
/// 返回用户选的动作；点外面关闭返回 null。
Future<MediaToolbarResult?> showMediaToolbar(
  BuildContext context, {
  required String url,
  required bool isVideo,
  required Offset globalPosition,
  double currentWidth = 1.0,
}) async {
  final colors = Theme.of(context).brightness == Brightness.dark
      ? NoteTheme.darkColors
      : NoteTheme.lightColors;

  final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
  final size = overlay?.size ?? MediaQuery.of(context).size;
  final rect = RelativeRect.fromRect(
    Rect.fromCenter(center: globalPosition, width: 1, height: 1),
    Offset.zero & size,
  );

  final action = await showMenu<MediaAction>(
    context: context,
    position: rect,
    color: colors.elev,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: colors.border),
    ),
    items: [
      if (isVideo) _item(MediaAction.play, Icons.play_circle_outline, '播放'),
      _item(MediaAction.copy, Icons.copy_outlined, '复制'),
      _item(MediaAction.delete, Icons.delete_outline, '删除', color: colors.bad),
      _item(
        MediaAction.moveToOtherNote,
        Icons.drive_file_move_outline,
        '移动到其他文档',
      ),
      _item(MediaAction.moveInDoc, Icons.swap_vert, '在当前文档移动位置'),
      _item(
        MediaAction.width,
        Icons.aspect_ratio,
        '宽度比例（${widthPresetLabel(currentWidth)}）',
      ),
    ],
  );

  if (action == null) return null;

  if (action == MediaAction.width) {
    final width = await showModalBottomSheet<double>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  Text(
                    '宽度比例',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: colors.text,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    widthPresetLabel(currentWidth),
                    style: TextStyle(color: colors.text3),
                  ),
                ],
              ),
            ),
            for (final w in kMediaWidthPresets)
              ListTile(
                leading: Icon(
                  Icons.aspect_ratio,
                  color: (currentWidth - w).abs() < 0.01
                      ? colors.accent
                      : colors.text3,
                ),
                title: Text(widthPresetLabel(w)),
                trailing: (currentWidth - w).abs() < 0.01
                    ? Icon(Icons.check, color: colors.accent)
                    : null,
                onTap: () => Navigator.of(ctx).pop(w),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (width == null) return null;
    return MediaToolbarResult(MediaAction.width, width: width);
  }

  return MediaToolbarResult(action);
}

PopupMenuItem<MediaAction> _item(
  MediaAction action,
  IconData icon,
  String label, {
  Color? color,
}) {
  return PopupMenuItem<MediaAction>(
    value: action,
    height: 44,
    child: Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 10),
        Text(label, style: TextStyle(color: color, fontSize: 14)),
      ],
    ),
  );
}
