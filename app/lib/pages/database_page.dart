import 'package:flutter/material.dart';

import '../theme.dart';

/// 多维表格页（对应 PRD §7.2，Notion 式表格 + 看板切换）。
class DatabasePage extends StatelessWidget {
  const DatabasePage({super.key, required this.title});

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
            // 视图切换
            Row(
              children: [
                _ViewSeg(label: '表格', selected: true, colors: colors),
                const SizedBox(width: 6),
                _ViewSeg(label: '看板', selected: false, colors: colors),
                const Spacer(),
                Text('+ 视图', style: TextStyle(fontSize: 12, color: colors.text2)),
              ],
            ),
            const SizedBox(height: 12),
            // 表格
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: colors.elev,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.border),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SingleChildScrollView(
                    child: DataTable(
                      headingRowColor: WidgetStatePropertyAll(colors.elev),
                      dataRowColor: WidgetStatePropertyAll(colors.elev),
                      dividerThickness: 1,
                      headingTextStyle: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: colors.text2,
                      ),
                      dataTextStyle: TextStyle(fontSize: 13, color: colors.text),
                      columns: const [
                        DataColumn(label: Text('书名')),
                        DataColumn(label: Text('状态')),
                        DataColumn(label: Text('评分')),
                        DataColumn(label: Text('进度')),
                        DataColumn(label: Text('标签')),
                      ],
                      rows: const [
                        DataRow(cells: [
                          DataCell(Text('设计中的设计')),
                          DataCell(_Tag(text: '在读', accent: true)),
                          DataCell(Text('★★★★☆')),
                          DataCell(Text('60%')),
                          DataCell(_Tag(text: '设计')),
                        ]),
                        DataRow(cells: [
                          DataCell(Text('人类简史')),
                          DataCell(_Tag(text: '已读')),
                          DataCell(Text('★★★★★')),
                          DataCell(Text('100%')),
                          DataCell(_Tag(text: '历史')),
                        ]),
                        DataRow(cells: [
                          DataCell(Text('置身事内')),
                          DataCell(_Tag(text: '在读', accent: true)),
                          DataCell(Text('★★★★☆')),
                          DataCell(Text('38%')),
                          DataCell(_Tag(text: '经济')),
                        ]),
                        DataRow(cells: [
                          DataCell(Text('纳瓦尔宝典')),
                          DataCell(_Tag(text: '想读')),
                          DataCell(Text('—')),
                          DataCell(Text('')),
                          DataCell(_Tag(text: '成长')),
                        ]),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ViewSeg extends StatelessWidget {
  const _ViewSeg({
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
        color: selected ? colors.hover : colors.elev,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: selected ? colors.text : colors.text2,
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, this.accent = false});

  final String text;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: accent ? colors.accent.withValues(alpha: 0.16) : colors.elev,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: accent ? colors.accent.withValues(alpha: 0.5) : colors.border,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: accent ? colors.accent2 : colors.text2,
        ),
      ),
    );
  }
}
