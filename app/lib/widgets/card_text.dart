import 'package:flutter/material.dart';

/// 把 `==挖空==` 渲染成高亮文本（管理器列表、卡片详情共用）。
Widget clozeHighlightText(
  String text, {
  required Color color,
  required Color accent,
  double fontSize = 14,
  double height = 1.6,
  int? maxLines,
}) {
  final spans = <TextSpan>[];
  final re = RegExp(r'==(.+?)==');
  var last = 0;
  for (final m in re.allMatches(text)) {
    if (m.start > last) {
      spans.add(TextSpan(text: text.substring(last, m.start)));
    }
    spans.add(
      TextSpan(
        text: m.group(1),
        style: TextStyle(color: accent, fontWeight: FontWeight.w600),
      ),
    );
    last = m.end;
  }
  if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
  if (spans.isEmpty) spans.add(TextSpan(text: text));
  return Text.rich(
    TextSpan(children: spans),
    style: TextStyle(fontSize: fontSize, height: height, color: color),
    maxLines: maxLines,
    overflow: maxLines == null ? TextOverflow.clip : TextOverflow.ellipsis,
  );
}
