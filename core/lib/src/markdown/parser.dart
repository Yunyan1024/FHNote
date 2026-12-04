/// Markdown 解析器。
///
/// 职责：把 Markdown 文本解析为结构化块（block）+ 行内（inline）元素，
/// 供预览渲染使用；同时识别 NoteCode 扩展语法：
/// - `[[双向链接]]`：内部链接
/// - `#标签`：标签（以字母开头）
/// - `==高亮==`：高亮（也是「挖空」的标记来源——高亮部分制卡后即挖空）
/// - ```` ``` ````：代码块
/// - `> `：引用块
/// - `- [ ]` / `- [x]`：待办
/// - `![](url)` / `![alt](url)`：图片 / 视频（按扩展名区分，见 `media_type.dart`）
///
/// 解析结果中包含从正文提取出的「卡片候选」，为 M3 笔记↔闪卡联动提供数据。
library;

import '../media/media_type.dart';

/// 行内元素类型。
///
/// [media] 表示 `![](url)` 形式的图片 / 视频。
enum InlineType {
  text,
  bold,
  italic,
  code,
  link,
  wikiLink,
  tag,
  highlight,
  media
}

/// 一个行内元素。
class Inline {
  const Inline(
    this.type,
    this.text, {
    this.mediaUrl,
    this.isVideo = false,
    this.width,
  });

  final InlineType type;

  /// 原始文本（不含标记符号）。媒体元素里等于 URL。
  final String text;

  /// 媒体 URL（仅 [InlineType.media]）。
  final String? mediaUrl;

  /// 是否是视频（仅 [InlineType.media]）。
  final bool isVideo;

  /// 显示宽度（仅 `![[路径|320]]` 这种嵌入写法，融合同步用，F-101）。
  final int? width;

  @override
  String toString() => 'Inline($type, "$text")';

  @override
  bool operator ==(Object other) =>
      other is Inline &&
      other.type == type &&
      other.text == text &&
      other.isVideo == isVideo &&
      other.width == width;

  @override
  int get hashCode => Object.hash(type, text, isVideo, width);
}

/// 块类型。
///
/// [media] 表示独占一行的图片 / 视频块。
enum BlockType { heading, paragraph, listItem, task, quote, code, hr, media }

/// 一个 Markdown 块。
class Block {
  Block({
    required this.type,
    this.level = 0,
    this.text = '',
    this.inlines = const [],
    this.checked = false,
    this.language,
    this.url,
    this.isVideo = false,
    this.raw = '',
  });

  final BlockType type;

  /// 标题层级（仅 heading），1-6。
  final int level;

  /// 原始文本（不含块级标记符）。
  final String text;

  /// 解析后的行内元素。
  final List<Inline> inlines;

  /// 待办勾选状态（仅 task）。
  final bool checked;

  /// 代码块语言（仅 code）。
  final String? language;

  /// 媒体 URL（仅 media）。
  final String? url;

  /// 是否是视频（仅 media）。
  final bool isVideo;

  /// 该块对应的原始 Markdown 源码（含标记符，如 `## 标题`、围栏代码块）。
  ///
  /// 用于「拖动重排」后按原样拼回正文，避免改写格式。
  final String raw;

  /// 该块中的挖空（高亮）数量。
  ///
  /// `==...==` 即高亮，也是挖空的标记来源，故二者共用。
  int get clozeCount =>
      inlines.where((i) => i.type == InlineType.highlight).length;

  /// 该块中是否存在制卡候选（高亮/挖空）。
  bool get hasCardCandidate =>
      inlines.any((i) => i.type == InlineType.highlight);

  @override
  String toString() => 'Block($type, level=$level, "$text")';
}

/// 笔记正文中的一张「卡片候选」。
///
/// 用户选中正文里的高亮/挖空后，可据此制作闪卡。
class CardCandidate {
  CardCandidate({
    required this.blockIndex,
    required this.inline,
    required this.blockText,
  });

  /// 所在块的索引。
  final int blockIndex;

  /// 对应的行内元素。
  final Inline inline;

  /// 所在块的完整文本（用于定位上下文）。
  final String blockText;
}

/// Markdown 解析结果。
class ParsedMarkdown {
  const ParsedMarkdown({
    this.blocks = const [],
    this.candidates = const [],
    this.wikiLinks = const [],
    this.tags = const [],
  });

  final List<Block> blocks;
  final List<CardCandidate> candidates;
  final List<String> wikiLinks;
  final List<String> tags;

  /// 正文中出现的全部媒体（按出现顺序，含块级与行内）。
  List<MediaRef> get media => [
        for (final b in blocks) ...[
          if (b.type == BlockType.media && b.url != null)
            MediaRef(b.url!, isVideo: b.isVideo),
          for (final i in b.inlines)
            if (i.type == InlineType.media && i.mediaUrl != null)
              MediaRef(i.mediaUrl!, isVideo: i.isVideo),
        ],
      ];
}

/// 一处媒体引用。
class MediaRef {
  const MediaRef(this.url, {this.isVideo = false});

  final String url;
  final bool isVideo;
}

/// 独占一行的媒体语法：`![](url)`（可带 alt 与 title）。
final RegExp _mediaLinePattern =
    RegExp(r'^\s*!\[([^\]]*)\]\(([^)\s]+)(?:\s+"[^"]*")?\)\s*$');

/// 独占一行的 Obsidian 嵌入：`![[路径]]` 或 `![[路径|320]]`（融合约定 §4）。
final RegExp _embedLinePattern =
    RegExp(r'^\s*!\[\[([^\]|]+)(?:\|(\d+))?\]\]\s*$');

/// 标签正则：以字母开头，后续可含字母/数字/下划线/连字符。
final RegExp _tagPattern = RegExp(r'^#(\p{L}[\p{L}\p{N}_-]*)', unicode: true);

/// 解析 Markdown 文本。
ParsedMarkdown parseMarkdown(String markdown) {
  final normalized = markdown.replaceAll('\r\n', '\n');
  final lines = normalized.split('\n');
  final blocks = <Block>[];
  final candidates = <CardCandidate>[];
  final wikiLinks = <String>[];
  final tags = <String>[];

  final buffer = <String>[];
  String? codeLang;
  int blockStart = 0;

  void flushParagraph() {
    if (buffer.isEmpty) return;
    final text = buffer.join('\n');
    final block = _parseBlock(BlockType.paragraph, text, blockStart);
    blocks.add(block);
    _collect(block, blockStart, candidates, wikiLinks, tags);
    buffer.clear();
  }

  for (int i = 0; i < lines.length; i++) {
    final line = lines[i];

    // 代码块
    if (line.trimLeft().startsWith('```')) {
      if (codeLang == null) {
        flushParagraph();
        codeLang = line.trim().substring(3).trim();
        blockStart = i;
        buffer.clear();
      } else {
        final codeText = buffer.join('\n');
        final fence = '```${codeLang.isEmpty ? '' : codeLang}';
        blocks.add(Block(
          type: BlockType.code,
          text: codeText,
          language: codeLang.isEmpty ? null : codeLang,
          raw: '$fence\n$codeText\n```',
        ));
        codeLang = null;
        buffer.clear();
      }
      continue;
    }

    if (codeLang != null) {
      buffer.add(line);
      continue;
    }

    // 水平线
    if (line.trim() == '---' || line.trim() == '***') {
      flushParagraph();
      blocks.add(Block(type: BlockType.hr, raw: '---'));
      continue;
    }

    // 标题
    final headingMatch = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(line);
    if (headingMatch != null) {
      flushParagraph();
      final level = headingMatch.group(1)!.length;
      final text = headingMatch.group(2)!;
      final block = _parseBlock(BlockType.heading, text, i, level: level, raw: line);
      blocks.add(block);
      _collect(block, i, candidates, wikiLinks, tags);
      continue;
    }

    // 引用块
    if (line.startsWith('> ')) {
      flushParagraph();
      final text = line.substring(2);
      final block = _parseBlock(BlockType.quote, text, i, raw: line);
      blocks.add(block);
      _collect(block, i, candidates, wikiLinks, tags);
      continue;
    }

    // 独占一行的 Obsidian 嵌入（融合兼容读）
    final embedMatch = _embedLinePattern.firstMatch(line);
    if (embedMatch != null) {
      flushParagraph();
      final url = embedMatch.group(1)!.trim();
      blocks.add(Block(
        type: BlockType.media,
        text: url,
        url: url,
        isVideo: isVideoPath(url),
        raw: line.trim(),
      ));
      continue;
    }

    // 独占一行的图片 / 视频
    final mediaMatch = _mediaLinePattern.firstMatch(line);
    if (mediaMatch != null) {
      flushParagraph();
      final url = mediaMatch.group(2)!;
      blocks.add(Block(
        type: BlockType.media,
        text: url,
        url: url,
        isVideo: isVideoPath(url),
        raw: line.trim(),
      ));
      continue;
    }

    // 待办
    final taskMatch =
        RegExp(r'^\s*[-*+]\s+\[( |x|X)\]\s+(.*)$').firstMatch(line);
    if (taskMatch != null) {
      flushParagraph();
      final checked = taskMatch.group(1)!.toLowerCase() == 'x';
      final text = taskMatch.group(2)!;
      final block = _parseBlock(BlockType.task, text, i, checked: checked, raw: line);
      blocks.add(block);
      _collect(block, i, candidates, wikiLinks, tags);
      continue;
    }

    // 列表
    final listMatch = RegExp(r'^\s*[-*+]\s+(.*)$').firstMatch(line);
    if (listMatch != null) {
      flushParagraph();
      final text = listMatch.group(1)!;
      final block = _parseBlock(BlockType.listItem, text, i, raw: line);
      blocks.add(block);
      _collect(block, i, candidates, wikiLinks, tags);
      continue;
    }

    // 空行 → 段落分隔
    if (line.trim().isEmpty) {
      flushParagraph();
      continue;
    }

    // 普通文本，累积到段落
    if (buffer.isEmpty) blockStart = i;
    buffer.add(line);
  }
  flushParagraph();

  return ParsedMarkdown(
    blocks: blocks,
    candidates: candidates,
    wikiLinks: wikiLinks,
    tags: tags,
  );
}

Block _parseBlock(
  BlockType type,
  String text,
  int blockIndex, {
  int level = 0,
  bool checked = false,
  String? raw,
}) {
  return Block(
    type: type,
    level: level,
    text: text,
    inlines: parseInlines(text),
    checked: checked,
    raw: raw ?? text,
  );
}

void _collect(
  Block block,
  int blockIndex,
  List<CardCandidate> candidates,
  List<String> wikiLinks,
  List<String> tags,
) {
  for (final inline in block.inlines) {
    switch (inline.type) {
      case InlineType.wikiLink:
        wikiLinks.add(inline.text);
      case InlineType.tag:
        tags.add(inline.text);
      case InlineType.highlight:
        candidates.add(CardCandidate(
          blockIndex: blockIndex,
          inline: inline,
          blockText: block.text,
        ));
      default:
        break;
    }
  }
}

/// 解析行内元素。
///
/// 顺序：先匹配代码 `` ` ``，再匹配高亮 `==...==`、
/// 双向链接 `[[...]]`、标签 `#tag`、加粗 `**...**`、斜体 `*...*`。
List<Inline> parseInlines(String text) {
  final result = <Inline>[];
  int i = 0;
  final n = text.length;

  while (i < n) {
    final rest = text.substring(i);

    // Obsidian 风格嵌入 ![[路径|320]]：融合后要能读 CRM 的日记（F-101）
    if (rest.startsWith('![[')) {
      final end = text.indexOf(']]', i + 3);
      if (end > i + 3) {
        final inner = text.substring(i + 3, end);
        final bar = inner.indexOf('|');
        final url = (bar < 0 ? inner : inner.substring(0, bar)).trim();
        final width = bar < 0 ? null : int.tryParse(inner.substring(bar + 1).trim());
        if (url.isNotEmpty) {
          result.add(Inline(
            InlineType.media,
            url,
            mediaUrl: url,
            isVideo: isVideoPath(url),
            width: width,
          ));
          i = end + 2;
          continue;
        }
      }
    }

    // 图片 / 视频 ![alt](url)
    if (rest.startsWith('![')) {
      final close = text.indexOf('](', i + 2);
      if (close > i) {
        final end = text.indexOf(')', close + 2);
        if (end > close) {
          final url = text.substring(close + 2, end).trim();
          if (url.isNotEmpty && !url.contains(' ')) {
            result.add(Inline(
              InlineType.media,
              url,
              mediaUrl: url,
              isVideo: isVideoPath(url),
            ));
            i = end + 1;
            continue;
          }
        }
      }
    }

    // 代码 `code`
    if (rest.startsWith('`')) {
      final end = text.indexOf('`', i + 1);
      if (end > i) {
        result.add(Inline(InlineType.code, text.substring(i + 1, end)));
        i = end + 1;
        continue;
      }
    }

    // 高亮 ==...==
    if (rest.startsWith('==')) {
      final end = text.indexOf('==', i + 2);
      if (end > i) {
        result.add(Inline(InlineType.highlight, text.substring(i + 2, end)));
        i = end + 2;
        continue;
      }
    }

    // 双向链接 [[...]]
    if (rest.startsWith('[[')) {
      final end = text.indexOf(']]', i + 2);
      if (end > i) {
        result.add(Inline(InlineType.wikiLink, text.substring(i + 2, end)));
        i = end + 2;
        continue;
      }
    }

    // 标签 #tag（# 后接字母，且前一个字符不是词字符）
    final tagMatch = _tagPattern.firstMatch(rest);
    if (tagMatch != null && (i == 0 || !_isWordChar(text[i - 1]))) {
      result.add(Inline(InlineType.tag, tagMatch.group(1)!));
      i += tagMatch.group(0)!.length;
      continue;
    }

    // 加粗 **...**
    if (rest.startsWith('**')) {
      final end = text.indexOf('**', i + 2);
      if (end > i) {
        result.add(Inline(InlineType.bold, text.substring(i + 2, end)));
        i = end + 2;
        continue;
      }
    }

    // 斜体 *...*
    if (rest.startsWith('*')) {
      final end = text.indexOf('*', i + 1);
      if (end > i) {
        result.add(Inline(InlineType.italic, text.substring(i + 1, end)));
        i = end + 1;
        continue;
      }
    }

    // 普通文本（累积连续普通字符）
    final start = i;
    while (i < n && !_isSpecialStart(text, i)) {
      i++;
    }
    if (i > start) {
      result.add(Inline(InlineType.text, text.substring(start, i)));
    } else {
      // 未识别的特殊字符，作为单个文本字符
      result.add(Inline(InlineType.text, text[i]));
      i++;
    }
  }

  return result;
}

bool _isSpecialStart(String text, int i) {
  final c = text[i];
  if (c == '`' || c == '*') return true;
  if (c == '!') return text.startsWith('![', i);
  if (c == '=') return text.startsWith('==', i);
  if (c == '[') return text.startsWith('[[', i);
  if (c == '#') return _tagPattern.hasMatch(text.substring(i));
  return false;
}

bool _isWordChar(String c) {
  return RegExp(r'[\p{L}\p{N}_-]', unicode: true).hasMatch(c);
}
