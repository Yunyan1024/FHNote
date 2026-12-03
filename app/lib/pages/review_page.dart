import 'package:flutter/material.dart';

import '../theme.dart';

/// 复习页 —— FSRS 全屏复习（对应 PRD §7.5）。
///
/// 正面 → 显示答案 → 四档评分（重来/困难/良好/简单）。
/// 第一版聚焦 UI 交互；评分逻辑由 core 的 CardService 提供（后续接入）。
class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key, required this.deck});

  final String deck;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  bool _showAnswer = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Scaffold(
      appBar: AppBar(title: Text('${widget.deck} · 复习')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // 进度条
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: 0.38,
                minHeight: 5,
                backgroundColor: colors.elev,
                color: colors.accent,
              ),
            ),
            const SizedBox(height: 18),
            // 卡片
            Expanded(
              child: Center(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 24),
                  decoration: BoxDecoration(
                    color: colors.elev,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colors.border),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'serendipity',
                        style: TextStyle(fontSize: 32, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 12),
                      if (!_showAnswer)
                        Text(
                          '回忆释义，然后点击「显示答案」',
                          style: TextStyle(fontSize: 12.5, color: colors.text3),
                        ),
                      if (_showAnswer) ...[
                        const SizedBox(height: 4),
                        const Divider(),
                        const SizedBox(height: 8),
                        const Text(
                          '意外发现珍奇事物的运气',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '/ˌserənˈdɪpəti/ · 名词',
                          style: TextStyle(fontSize: 12.5, color: colors.text3),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!_showAnswer)
              _PrimaryButton(
                label: '显示答案',
                onTap: () => setState(() => _showAnswer = true),
              ),
            if (_showAnswer) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  _RateButton(label: '重来', sub: '<1 分钟', color: colors.bad),
                  const SizedBox(width: 9),
                  _RateButton(label: '困难', sub: '10 分钟', color: colors.warn),
                  const SizedBox(width: 9),
                  _RateButton(label: '良好', sub: '1 天', color: colors.good),
                  const SizedBox(width: 9),
                  _RateButton(label: '简单', sub: '4 天', color: colors.accent2),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 42,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF8B5CF6),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class _RateButton extends StatelessWidget {
  const _RateButton({
    required this.label,
    required this.sub,
    required this.color,
  });

  final String label;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Expanded(
      child: Material(
        color: colors.elev,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: () {},
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: color),
                ),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(fontSize: 10.5, color: colors.text3)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
