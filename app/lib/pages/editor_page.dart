import 'package:flutter/material.dart';

import '../theme.dart';

/// 笔记编辑页 —— Markdown 编辑（对应 PRD §7.3）。
///
/// 第一版：标题 + 标签 chip + Markdown 正文编辑。
/// Live Preview 渲染与制卡联动由 core 的 markdown 解析器 + CardService 提供。
class EditorPage extends StatelessWidget {
  const EditorPage({super.key, required this.title});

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
          IconButton(
            icon: const Icon(Icons.more_horiz),
            onPressed: () {},
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题
            Text(
              title,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: colors.text,
              ),
            ),
            const SizedBox(height: 8),
            // 标签 chip
            Wrap(
              spacing: 6,
              children: [
                _Chip(label: '# 生活', colors: colors),
                _Chip(label: '🃏 2 张卡片', colors: colors, accent: true),
              ],
            ),
            const SizedBox(height: 16),
            // 正文
            Expanded(
              child: TextField(
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: TextStyle(fontSize: 15, height: 1.75, color: colors.text),
                decoration: InputDecoration(
                  hintText: '开始写 Markdown…',
                  hintStyle: TextStyle(color: colors.text3),
                  border: InputBorder.none,
                  filled: false,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.colors, this.accent = false});

  final String label;
  final NoteColors colors;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: accent ? colors.accent.withValues(alpha: 0.16) : colors.elev,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(
          color: accent ? colors.accent.withValues(alpha: 0.5) : colors.border,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: accent ? colors.accent2 : colors.text2,
        ),
      ),
    );
  }
}
