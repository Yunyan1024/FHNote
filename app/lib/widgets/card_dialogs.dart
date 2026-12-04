import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../theme.dart';

/// 到期文案：今天 / 逾期 N 天 / N 天后 / 未排。
String dueLabel(DateTime? due, {DateTime? now}) {
  if (due == null) return '未排';
  final at = now ?? DateTime.now();
  final today = DateTime(at.year, at.month, at.day);
  final day = DateTime(due.year, due.month, due.day);
  final diff = day.difference(today).inDays;
  if (diff < 0) return '逾期 ${-diff} 天';
  if (diff == 0) return '今天到期';
  return '$diff 天后';
}

/// 选卡组（底部弹层，当前项打勾）。取消返回 null。
Future<String?> showDeckPicker(
  BuildContext context, {
  required List<String> decks,
  String? current,
  String title = '选择卡组',
}) {
  final colors = Theme.of(context).brightness == Brightness.dark
      ? NoteTheme.darkColors
      : NoteTheme.lightColors;
  return showModalBottomSheet<String>(
    context: context,
    useSafeArea: true,
    builder: (ctx) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: colors.text,
              ),
            ),
          ),
          for (final deck in decks)
            ListTile(
              key: Key('deck-pick-$deck'),
              title: Text(deck),
              trailing: deck == current
                  ? Icon(Icons.check, color: colors.accent, size: 20)
                  : null,
              onTap: () => Navigator.of(ctx).pop(deck),
            ),
        ],
      ),
    ),
  );
}

/// 编辑卡片内容：返回新的锚点（取消返回 null）。
///
/// - 填空 / 导图：一个输入框，必须带 `==双等号==`
/// - 问答：正面 / 背面两个输入框，都必填，返回 `正面|||背面`
///
/// 只改这张卡，不回写来源笔记。
Future<String?> showEditCardContent(
  BuildContext context, {
  required nc.CardInfo card,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _EditCardContentDialog(card: card),
  );
}

class _EditCardContentDialog extends StatefulWidget {
  const _EditCardContentDialog({required this.card});

  final nc.CardInfo card;

  @override
  State<_EditCardContentDialog> createState() => _EditCardContentDialogState();
}

class _EditCardContentDialogState extends State<_EditCardContentDialog> {
  late final bool _isBasic = widget.card.type == nc.CardType.basic;
  late final TextEditingController _single = TextEditingController(
    text: _isBasic ? '' : (widget.card.anchor ?? ''),
  );
  late final TextEditingController _front;
  late final TextEditingController _back;
  String? _error;

  @override
  void initState() {
    super.initState();
    final parts = nc.splitBasicAnchor(widget.card.anchor ?? '');
    _front = TextEditingController(text: parts.front);
    _back = TextEditingController(text: parts.back);
  }

  @override
  void dispose() {
    _single.dispose();
    _front.dispose();
    _back.dispose();
    super.dispose();
  }

  void _save() {
    if (_isBasic) {
      final front = _front.text.trim();
      final back = _back.text.trim();
      if (front.isEmpty) {
        setState(() => _error = '正面不能为空');
        return;
      }
      if (back.isEmpty) {
        setState(() => _error = '背面不能为空');
        return;
      }
      Navigator.of(context).pop(nc.joinBasicAnchor(front, back));
      return;
    }
    final text = _single.text.trim();
    if (text.isEmpty) {
      setState(() => _error = '内容不能为空');
      return;
    }
    if (!text.contains('==')) {
      setState(() => _error = '要用 ==双等号== 标出挖空的部分');
      return;
    }
    Navigator.of(context).pop(text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return AlertDialog(
      title: const Text('编辑内容'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '只改这张卡，不回写来源笔记。',
            style: TextStyle(fontSize: 11.5, color: colors.text3, height: 1.5),
          ),
          const SizedBox(height: 10),
          if (_isBasic) ...[
            TextField(
              key: const Key('edit-front'),
              controller: _front,
              style: TextStyle(fontSize: 13.5, color: colors.text),
              decoration: const InputDecoration(hintText: '正面（问题）'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('edit-back'),
              controller: _back,
              style: TextStyle(fontSize: 13.5, color: colors.text),
              decoration: const InputDecoration(hintText: '背面（答案）'),
            ),
          ] else
            TextField(
              key: const Key('edit-content-input'),
              controller: _single,
              minLines: 2,
              maxLines: 4,
              style: TextStyle(fontSize: 13.5, color: colors.text),
              decoration: const InputDecoration(
                hintText: '要背的地方用 ==双等号== 包起来',
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(fontSize: 11.5, color: colors.bad),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('edit-save'),
          onPressed: _save,
          child: const Text('保存'),
        ),
      ],
    );
  }
}

/// 编辑标签：逗号 / 顿号分隔，留空就是清空。取消返回 null。
Future<List<String>?> showEditCardTags(
  BuildContext context, {
  required List<String> tags,
}) {
  final colors = Theme.of(context).brightness == Brightness.dark
      ? NoteTheme.darkColors
      : NoteTheme.lightColors;
  final controller = TextEditingController(text: tags.join(','));
  return showDialog<List<String>>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('编辑标签'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '多个标签用逗号分隔，留空就是清空。',
            style: TextStyle(fontSize: 11.5, color: colors.text3, height: 1.5),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('edit-tags-input'),
            controller: controller,
            autofocus: true,
            style: TextStyle(fontSize: 13.5, color: colors.text),
            decoration: const InputDecoration(hintText: '英语, 雅思'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          key: const Key('edit-tags-save'),
          onPressed: () => Navigator.of(ctx).pop(parseTags(controller.text)),
          child: const Text('保存'),
        ),
      ],
    ),
  );
}

/// 删除确认（1 张或批量）。
Future<bool> confirmDeleteCards(
  BuildContext context, {
  required int count,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(count <= 1 ? '删除这张卡片？' : '删除 $count 张卡片？'),
      content: const Text('只删卡片，来源笔记不受影响。'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('取消'),
        ),
        TextButton(
          key: const Key('confirm-delete-cards'),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: const Text('删除'),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// 供测试 / 页面复用的标签解析。
List<String> parseTags(String raw) {
  return raw
      .split(RegExp(r'[,，、]'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
}
