/// 只读 Markdown 渲染（项目文档用，F-88）。
///
/// 和编辑器那套不一样：这里不处理图片/视频/双链，只求「PRD、开发计划」这种
/// 长文档能看清楚 —— 标题分级、表格能读、代码块等宽、引用块缩进。
///
/// 解析是自己写的行级解析，不复用 `core` 的块解析器：那份是给编辑器用的，
/// 没有表格（`BlockType` 里没有 table），而 PRD 有一半内容是表格。
library;

import 'package:flutter/material.dart';

import '../theme.dart';

/// 文档块类型。
enum DocBlockKind { heading, paragraph, listItem, code, table, quote, hr }

/// 一个文档块。
class DocBlock {
  const DocBlock(
    this.kind, {
    this.level = 0,
    this.text = '',
    this.indent = 0,
    this.language,
    this.rows = const [],
  });

  final DocBlockKind kind;

  /// 标题层级（1–6，仅 heading）。
  final int level;

  /// 文本内容（段落 / 列表项 / 引用 / 代码）。
  final String text;

  /// 列表缩进层级（0 起）。
  final int indent;

  /// 代码块语言标注（可空）。
  final String? language;

  /// 表格行（第一行是表头）。
  final List<List<String>> rows;
}

/// 把 Markdown 原文切成块。表格 / 代码块 / 标题 / 列表 / 引用 / 分割线 / 段落。
List<DocBlock> parseDocBlocks(String markdown) {
  final lines = markdown.split('\n');
  final out = <DocBlock>[];
  var i = 0;

  while (i < lines.length) {
    final raw = lines[i];
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      i++;
      continue;
    }

    // 代码块
    if (trimmed.startsWith('```')) {
      final lang = trimmed.substring(3).trim();
      final buf = <String>[];
      i++;
      while (i < lines.length && !lines[i].trim().startsWith('```')) {
        buf.add(lines[i]);
        i++;
      }
      if (i < lines.length) i++;
      out.add(
        DocBlock(
          DocBlockKind.code,
          text: buf.join('\n'),
          language: lang.isEmpty ? null : lang,
        ),
      );
      continue;
    }

    // 表格：当前行是 |...| 且下一行是 |---|
    if (trimmed.startsWith('|') &&
        i + 1 < lines.length &&
        _isTableSeparator(lines[i + 1])) {
      final rows = <List<String>>[_tableCells(trimmed)];
      i += 2;
      while (i < lines.length && lines[i].trim().startsWith('|')) {
        rows.add(_tableCells(lines[i].trim()));
        i++;
      }
      out.add(DocBlock(DocBlockKind.table, rows: rows));
      continue;
    }

    // 标题
    final heading = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(trimmed);
    if (heading != null) {
      out.add(
        DocBlock(
          DocBlockKind.heading,
          level: heading.group(1)!.length,
          text: heading.group(2)!.trim(),
        ),
      );
      i++;
      continue;
    }

    // 分割线
    if (RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(trimmed)) {
      out.add(const DocBlock(DocBlockKind.hr));
      i++;
      continue;
    }

    // 引用（连续的 > 行合成一段）
    if (trimmed.startsWith('>')) {
      final buf = <String>[];
      while (i < lines.length && lines[i].trim().startsWith('>')) {
        buf.add(lines[i].trim().replaceFirst(RegExp(r'^>\s?'), ''));
        i++;
      }
      out.add(DocBlock(DocBlockKind.quote, text: buf.join(' ')));
      continue;
    }

    // 列表项（- / * / + / 1.）
    final list = RegExp(r'^(\s*)([-*+]|\d+\.)\s+(.*)$').firstMatch(raw);
    if (list != null) {
      out.add(
        DocBlock(
          DocBlockKind.listItem,
          text: list.group(3)!.trim(),
          indent: (list.group(1)!.length / 2).floor(),
        ),
      );
      i++;
      continue;
    }

    // 段落：直到空行或另一个块的开头
    final buf = <String>[trimmed];
    i++;
    while (i < lines.length) {
      final next = lines[i];
      final nt = next.trim();
      if (nt.isEmpty || _startsBlock(nt) || _startsListItem(next)) break;
      buf.add(nt);
      i++;
    }
    out.add(DocBlock(DocBlockKind.paragraph, text: buf.join(' ')));
  }
  return out;
}

bool _isTableSeparator(String line) {
  final t = line.trim();
  if (!t.startsWith('|')) return false;
  return RegExp(r'^\|[\s:\-|]+\|?$').hasMatch(t) && t.contains('-');
}

bool _startsBlock(String trimmed) =>
    trimmed.startsWith('#') ||
    trimmed.startsWith('```') ||
    trimmed.startsWith('|') ||
    trimmed.startsWith('>') ||
    RegExp(r'^(-{3,}|\*{3,}|_{3,})$').hasMatch(trimmed);

bool _startsListItem(String line) =>
    RegExp(r'^(\s*)([-*+]|\d+\.)\s+').hasMatch(line);

List<String> _tableCells(String line) {
  var t = line.trim();
  if (t.startsWith('|')) t = t.substring(1);
  if (t.endsWith('|')) t = t.substring(0, t.length - 1);
  return t.split('|').map((c) => c.trim()).toList();
}

/// 只读渲染：把块列表画成可滚动文档。
class DocMarkdown extends StatelessWidget {
  const DocMarkdown({
    super.key,
    required this.blocks,
    required this.colors,
    this.blockKeys = const {},
    this.controller,
  });

  final List<DocBlock> blocks;
  final NoteColors colors;

  /// 块下标 → GlobalKey，供「目录」跳转定位。
  final Map<int, GlobalKey> blockKeys;

  /// 外部滚动控制器（「目录」跳转要它）。
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    // 用 SingleChildScrollView + Column 而不是 ListView：整篇一次性建出来，
    // 保证每个块的 GlobalKey 都有 context，「目录」才能精确跳到某一节。
    return SingleChildScrollView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < blocks.length; i++)
            Container(key: blockKeys[i], child: _block(blocks[i])),
        ],
      ),
    );
  }

  Widget _block(DocBlock b) {
    switch (b.kind) {
      case DocBlockKind.heading:
        return Padding(
          padding: EdgeInsets.only(
            top: b.level <= 2 ? 22 : 14,
            bottom: b.level <= 2 ? 10 : 6,
          ),
          child: Text.rich(
            TextSpan(
              children: _inline(
                b.text,
                TextStyle(
                  fontSize: b.level == 1 ? 21 : (b.level == 2 ? 17.5 : 15.5),
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                  color: b.level <= 2 ? colors.text : colors.text2,
                ),
              ),
            ),
          ),
        );
      case DocBlockKind.paragraph:
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text.rich(
            TextSpan(
              children: _inline(
                b.text,
                TextStyle(fontSize: 14.5, height: 1.7, color: colors.text),
              ),
            ),
          ),
        );
      case DocBlockKind.listItem:
        return Padding(
          padding: EdgeInsets.only(left: 4 + b.indent * 16.0, bottom: 5),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('• ', style: TextStyle(color: colors.accent2, height: 1.7)),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: _inline(
                      b.text,
                      TextStyle(fontSize: 14, height: 1.65, color: colors.text),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      case DocBlockKind.quote:
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
          decoration: BoxDecoration(
            border: Border(left: BorderSide(color: colors.accent, width: 3)),
            color: colors.elev,
          ),
          child: Text.rich(
            TextSpan(
              children: _inline(
                b.text,
                TextStyle(fontSize: 13.5, height: 1.6, color: colors.text2),
              ),
            ),
          ),
        );
      case DocBlockKind.code:
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: colors.elev,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: colors.border),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Text(
              b.text,
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                fontFamily: 'monospace',
                color: colors.text2,
              ),
            ),
          ),
        );
      case DocBlockKind.hr:
        return Divider(color: colors.border, height: 22);
      case DocBlockKind.table:
        return _table(b);
    }
  }

  Widget _table(DocBlock b) {
    final rows = b.rows;
    if (rows.isEmpty) return const SizedBox.shrink();
    final cols = rows.map((r) => r.length).fold<int>(0, (a, n) => n > a ? n : a);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        border: Border.all(color: colors.border, width: 0.6),
        borderRadius: BorderRadius.circular(4),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.symmetric(
            inside: BorderSide(color: colors.border, width: 0.5),
          ),
          children: [
            for (var r = 0; r < rows.length; r++)
              TableRow(
                decoration: r == 0
                    ? BoxDecoration(color: colors.elev)
                    : const BoxDecoration(),
                children: [
                  for (var c = 0; c < cols; c++)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: Text.rich(
                        TextSpan(
                          children: _inline(
                            c < rows[r].length ? rows[r][c] : '',
                            TextStyle(
                              fontSize: 12.5,
                              height: 1.45,
                              fontWeight: r == 0
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                              color: colors.text,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  /// 行内格式：**粗体**、`代码`、[链接](url)（链接只显示文字）。
  List<InlineSpan> _inline(String text, TextStyle base) {
    final spans = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`|\[([^\]]+)\]\(([^)]+)\)');
    var last = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > last) {
        spans.add(TextSpan(text: text.substring(last, m.start), style: base));
      }
      if (m.group(1) != null) {
        spans.add(
          TextSpan(
            text: m.group(1),
            style: base.copyWith(fontWeight: FontWeight.w700),
          ),
        );
      } else if (m.group(2) != null) {
        spans.add(
          TextSpan(
            text: m.group(2),
            style: base.copyWith(
              fontFamily: 'monospace',
              fontSize: (base.fontSize ?? 14) - 1.5,
              color: colors.accent2,
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: m.group(3), style: base));
      }
      last = m.end;
    }
    if (last < text.length) {
      spans.add(TextSpan(text: text.substring(last), style: base));
    }
    return spans;
  }
}
