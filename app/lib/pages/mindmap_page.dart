import 'package:flutter/material.dart';

import '../theme.dart';

/// 思维导图页（对应 PRD §7.6，幕布式大纲 + 导图视图 + 挖空）。
class MindMapPage extends StatelessWidget {
  const MindMapPage({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(icon: const Icon(Icons.more_horiz), onPressed: () {}),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 大纲 / 导图切换
            Row(
              children: [
                _ModeChip(label: '大纲', selected: true, colors: colors),
                const SizedBox(width: 6),
                _ModeChip(label: '导图', selected: false, colors: colors),
              ],
            ),
            const SizedBox(height: 12),
            // 导图视图（第一版用简单的大纲缩进展示，挖空用色块遮挡）
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colors.elev,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Node(text: '产品知识', level: 0, colors: colors, core: true),
                    _Node(text: '竞品分析', level: 1, colors: colors),
                    _Node(text: '用户研究', level: 1, colors: colors),
                    _Node(text: '需求文档', level: 2, colors: colors, cloze: true),
                    _Node(text: '数据分析', level: 1, colors: colors),
                    _Node(text: 'SWOT', level: 2, colors: colors),
                    _Node(text: '访谈法', level: 2, colors: colors, cloze: true),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            // 整图生成闪卡
            SizedBox(
              width: double.infinity,
              height: 42,
              child: FilledButton(
                onPressed: () {},
                style: FilledButton.styleFrom(
                  backgroundColor: colors.accent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                ),
                child: const Text(
                  '🃏 整图生成闪卡（含 2 处挖空）',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.selected,
    required this.colors,
  });

  final String label;
  final bool selected;
  final NoteColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      decoration: BoxDecoration(
        color: selected ? colors.accent.withValues(alpha: 0.16) : colors.elev,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: selected ? colors.accent.withValues(alpha: 0.5) : colors.border,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: selected ? colors.accent2 : colors.text2,
        ),
      ),
    );
  }
}

class _Node extends StatelessWidget {
  const _Node({
    required this.text,
    required this.level,
    required this.colors,
    this.core = false,
    this.cloze = false,
  });

  final String text;
  final int level;
  final NoteColors colors;
  final bool core;
  final bool cloze;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: level * 24.0, top: 6, bottom: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: core ? colors.accent : colors.elev,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: core ? colors.accent : colors.border,
          ),
        ),
        child: Text(
          cloze ? '＿'.padRight(text.length, '＿') : text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: core ? FontWeight.w600 : FontWeight.w500,
            color: core
                ? Colors.white
                : cloze
                    ? colors.text3
                    : colors.text,
          ),
        ),
      ),
    );
  }
}
