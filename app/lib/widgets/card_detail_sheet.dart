import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../theme.dart';
import 'card_dialogs.dart';
import 'card_text.dart';

/// 卡片详情里能做的操作。
enum CardDetailAction {
  editContent,
  moveDeck,
  editTags,
  toggleSuspend,
  toggleBury,
  openSource,
  delete,
}

/// 打开卡片详情弹层；返回用户选的操作（null = 直接关掉）。
Future<CardDetailAction?> showCardDetailSheet(
  BuildContext context, {
  required nc.CardInfo card,
}) {
  final colors = Theme.of(context).brightness == Brightness.dark
      ? NoteTheme.darkColors
      : NoteTheme.lightColors;
  return showModalBottomSheet<CardDetailAction>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.elev,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => CardDetailSheet(card: card),
  );
}

/// 卡片详情：完整内容 + 标签 + 统计 + 操作列表。
class CardDetailSheet extends StatelessWidget {
  const CardDetailSheet({super.key, required this.card});

  final nc.CardInfo card;

  String get _typeLabel => switch (card.type) {
        nc.CardType.cloze => '填空题',
        nc.CardType.basic => '问答题',
        nc.CardType.occlusion => '图片遮挡',
        nc.CardType.mindmap => '导图卡',
      };

  String get _statusLine {
    final parts = <String>[
      nc.cardStateLabel(card.state),
      dueLabel(card.due),
    ];
    if (card.suspended) parts.add('已暂停');
    if (nc.isBuried(card)) parts.add('已搁置');
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: SingleChildScrollView(
            key: const Key('card-detail-sheet'),
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$_typeLabel · ${card.deck}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: colors.text,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _statusLine,
                            style:
                                TextStyle(fontSize: 11.5, color: colors.text3),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      key: const Key('detail-close'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('关闭'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ..._content(colors),
                if (card.tags.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final tag in card.tags)
                        Chip(
                          label: Text(
                            '#$tag',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  '复习 ${card.reps} 次 · 忘记 ${card.lapses} 次 · ${dueLabel(card.due)}',
                  style: TextStyle(fontSize: 11.5, color: colors.text3),
                ),
                const SizedBox(height: 3),
                Text(
                  '来源：${card.source}',
                  style: TextStyle(fontSize: 11.5, color: colors.text3),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Divider(height: 1, color: colors.border),
                _action(
                  context,
                  key: 'detail-edit',
                  icon: Icons.edit_note,
                  label: card.type == nc.CardType.occlusion ? '重新框选' : '编辑内容',
                  action: CardDetailAction.editContent,
                ),
                _action(
                  context,
                  key: 'detail-move',
                  icon: Icons.drive_file_move_outline,
                  label: '改卡组',
                  value: card.deck,
                  action: CardDetailAction.moveDeck,
                ),
                _action(
                  context,
                  key: 'detail-tags',
                  icon: Icons.sell_outlined,
                  label: '改标签',
                  value: card.tags.isEmpty ? '无' : '#${card.tags.join(' #')}',
                  action: CardDetailAction.editTags,
                ),
                _action(
                  context,
                  key: 'detail-suspend',
                  icon: card.suspended
                      ? Icons.play_circle_outline
                      : Icons.pause_circle_outline,
                  label: card.suspended ? '恢复复习' : '暂停卡片',
                  action: CardDetailAction.toggleSuspend,
                ),
                _action(
                  context,
                  key: 'detail-bury',
                  icon: nc.isBuried(card)
                      ? Icons.alarm_on_outlined
                      : Icons.snooze_outlined,
                  label: nc.isBuried(card) ? '取消搁置' : '搁置一阵',
                  action: CardDetailAction.toggleBury,
                ),
                _action(
                  context,
                  key: 'detail-source',
                  icon: Icons.description_outlined,
                  label: '打开来源笔记',
                  action: CardDetailAction.openSource,
                ),
                _action(
                  context,
                  key: 'detail-delete',
                  icon: Icons.delete_outline,
                  label: '删除卡片',
                  action: CardDetailAction.delete,
                  danger: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 按模板渲染内容块。
  List<Widget> _content(NoteColors colors) {
    switch (card.type) {
      case nc.CardType.basic:
        final parts = nc.splitBasicAnchor(card.anchor ?? '');
        return [
          _block(
            colors,
            '正面',
            Text(
              parts.front,
              style: TextStyle(fontSize: 14.5, height: 1.7, color: colors.text),
            ),
          ),
          _block(
            colors,
            '背面',
            Text(
              parts.back,
              style: TextStyle(fontSize: 14.5, height: 1.7, color: colors.text),
            ),
          ),
        ];
      case nc.CardType.occlusion:
        final name = (card.image ?? '').split('/').last;
        return [
          _block(
            colors,
            '图片',
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.image_outlined, size: 18, color: colors.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        name.isEmpty ? '（未知图片）' : name,
                        style: TextStyle(fontSize: 13.5, color: colors.text),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '遮挡区 1 个',
                  style: TextStyle(fontSize: 11.5, color: colors.text3),
                ),
              ],
            ),
          ),
        ];
      case nc.CardType.cloze:
      case nc.CardType.mindmap:
        return [
          _block(
            colors,
            '挖空内容',
            clozeHighlightText(
              card.anchor ?? '（无内容）',
              color: colors.text,
              accent: colors.accent,
              fontSize: 14.5,
            ),
          ),
        ];
    }
  }

  Widget _block(NoteColors colors, String label, Widget child) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 10.5, color: colors.text3),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }

  Widget _action(
    BuildContext context, {
    required String key,
    required IconData icon,
    required String label,
    String? value,
    required CardDetailAction action,
    bool danger = false,
  }) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return ListTile(
      key: Key(key),
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 2),
      leading: Icon(icon, size: 19, color: danger ? colors.bad : colors.text2),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 13.5,
          color: danger ? colors.bad : colors.text,
        ),
      ),
      trailing: value == null
          ? null
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: colors.text3),
              ),
            ),
      onTap: () => Navigator.of(context).pop(action),
    );
  }
}
