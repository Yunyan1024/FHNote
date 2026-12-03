import 'package:flutter/material.dart';

import '../theme.dart';
import 'review_page.dart';

/// 闪卡页 —— 卡组列表（对应 PRD §7.4，只保留卡组，点卡组进复习）。
class CardsPage extends StatelessWidget {
  const CardsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Scaffold(
      appBar: AppBar(title: const Text('闪卡')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _DeckCard(
            colors: colors,
            name: '英语单词卡',
            meta: '每日新卡 10 · 上限 100',
            newCount: 12,
            learningCount: 5,
            reviewCount: 30,
            onTap: () => _openReview(context, '英语单词卡'),
          ),
          const SizedBox(height: 12),
          _DeckCard(
            colors: colors,
            name: '读书笔记卡',
            meta: '绑定组 · 3 组',
            newCount: 4,
            learningCount: 2,
            reviewCount: 18,
            onTap: () => _openReview(context, '读书笔记卡'),
          ),
        ],
      ),
    );
  }

  void _openReview(BuildContext context, String deck) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ReviewPage(deck: deck)),
    );
  }
}

class _DeckCard extends StatelessWidget {
  const _DeckCard({
    required this.colors,
    required this.name,
    required this.meta,
    required this.newCount,
    required this.learningCount,
    required this.reviewCount,
    required this.onTap,
  });

  final NoteColors colors;
  final String name;
  final String meta;
  final int newCount;
  final int learningCount;
  final int reviewCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colors.elev,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Icon(Icons.style, size: 20, color: colors.text2),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: colors.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      meta,
                      style: TextStyle(fontSize: 11.5, color: colors.text3),
                    ),
                  ],
                ),
              ),
              _CountBadge(label: '$newCount', color: colors.accent2),
              const SizedBox(width: 6),
              _CountBadge(label: '$learningCount', color: colors.warn),
              const SizedBox(width: 6),
              _CountBadge(label: '$reviewCount', color: colors.bad),
            ],
          ),
        ),
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
