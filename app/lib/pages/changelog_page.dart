import 'package:flutter/material.dart';

import '../changelog.dart';
import '../theme.dart';

/// 更新记录页：按时间倒序展示公告。
class ChangelogPage extends StatelessWidget {
  const ChangelogPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Scaffold(
      appBar: AppBar(title: const Text('更新记录')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (final e in kChangelog) _entry(colors, e),
        ],
      ),
    );
  }

  Widget _entry(NoteColors colors, ChangelogEntry e) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.elev,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'v${e.version}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.accent2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(e.date, style: TextStyle(fontSize: 12, color: colors.text3)),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in e.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('· ', style: TextStyle(color: colors.accent2)),
                  Expanded(
                    child: Text(
                      item,
                      style: TextStyle(fontSize: 13.5, height: 1.5, color: colors.text),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
