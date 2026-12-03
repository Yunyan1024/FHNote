import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

void main() {
  group('媒体语法：块级', () {
    test('独占一行的图片成为 media 块', () {
      final p = parseMarkdown('![](Attachments/a.png)');
      expect(p.blocks, hasLength(1));
      final b = p.blocks.single;
      expect(b.type, BlockType.media);
      expect(b.url, 'Attachments/a.png');
      expect(b.isVideo, isFalse);
    });

    test('.mp4 判定为视频', () {
      final p = parseMarkdown('![](Attachments/a.mp4)');
      expect(p.blocks.single.type, BlockType.media);
      expect(p.blocks.single.isVideo, isTrue);
    });

    test('.mov / .webm 也判定为视频', () {
      expect(parseMarkdown('![](a.mov)').blocks.single.isVideo, isTrue);
      expect(parseMarkdown('![](a.webm)').blocks.single.isVideo, isTrue);
    });

    test('带 alt 与 title 的语法', () {
      final p = parseMarkdown('![封面](Attachments/v.mp4 "标题")');
      expect(p.blocks.single.url, 'Attachments/v.mp4');
      expect(p.blocks.single.isVideo, isTrue);
    });

    test('前后有段落时各自成块', () {
      final p = parseMarkdown('第一段\n\n![](a.png)\n\n第二段');
      expect(p.blocks.map((b) => b.type).toList(), [
        BlockType.paragraph,
        BlockType.media,
        BlockType.paragraph,
      ]);
      expect(p.blocks[1].url, 'a.png');
    });

    test('media 块不参与制卡候选', () {
      final p = parseMarkdown('![](a.png)');
      expect(p.candidates, isEmpty);
    });
  });

  group('媒体语法：行内', () {
    test('段落里的图片成为 media inline', () {
      final p = parseMarkdown('看图 ![](a.png) 结束');
      final block = p.blocks.single;
      expect(block.type, BlockType.paragraph);
      final media = block.inlines.where((i) => i.type == InlineType.media);
      expect(media, hasLength(1));
      expect(media.single.mediaUrl, 'a.png');
      expect(media.single.isVideo, isFalse);
      // 文字部分仍保留
      expect(
        block.inlines
            .where((i) => i.type == InlineType.text)
            .map((i) => i.text)
            .join(),
        contains('看图'),
      );
    });

    test('行内视频识别', () {
      final p = parseMarkdown('看视频 ![](a.mp4)');
      final media =
          p.blocks.single.inlines.firstWhere((i) => i.type == InlineType.media);
      expect(media.isVideo, isTrue);
    });
  });

  group('ParsedMarkdown.media', () {
    test('汇总块级与行内媒体，按出现顺序', () {
      final p = parseMarkdown(
        '![](a.png)\n\n文字 ![](b.mp4) 文字\n\n![](c.jpg)',
      );
      final refs = p.media;
      expect(refs.map((r) => r.url).toList(), ['a.png', 'b.mp4', 'c.jpg']);
      expect(refs[1].isVideo, isTrue);
    });

    test('没有媒体时返回空', () {
      expect(parseMarkdown('普通文本').media, isEmpty);
    });
  });

  group('向后兼容', () {
    test('普通文本 / 高亮 / 链接的解析不变', () {
      final p = parseMarkdown('==重点== 和 [链接](https://a.com)');
      final block = p.blocks.single;
      expect(block.clozeCount, 1);
      expect(p.candidates, hasLength(1));
    });

    test('感叹号开头的普通文本不会被误判为媒体', () {
      final p = parseMarkdown('!! 注意');
      expect(p.blocks.single.type, BlockType.paragraph);
      expect(p.media, isEmpty);
      expect(p.blocks.single.text, '!! 注意');
    });

    test('未闭合的图片语法按普通文本处理', () {
      final p = parseMarkdown('![](没闭合');
      expect(p.blocks.single.type, BlockType.paragraph);
      expect(p.media, isEmpty);
      expect(p.blocks.single.text, contains('没闭合'));
    });
  });
}
