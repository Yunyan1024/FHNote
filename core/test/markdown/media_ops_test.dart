import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

void main() {
  group('mediaUrlOfLine', () {
    test('识别各种媒体行写法', () {
      expect(mediaUrlOfLine('![](Attachments/a.png)'), 'Attachments/a.png');
      expect(mediaUrlOfLine('  ![](a.png)  '), 'a.png');
      expect(mediaUrlOfLine('![封面](a.mp4 "标题")'), 'a.mp4');
    });

    test('普通文本返回 null', () {
      expect(mediaUrlOfLine('看 ![](a.png) 图'), isNull);
      expect(mediaUrlOfLine('普通一行'), isNull);
      expect(mediaUrlOfLine(''), isNull);
    });
  });

  group('findMediaLines', () {
    test('返回所有引用该 url 的行号', () {
      const md = '![](a.png)\n\n![](a.png)\n\n![](b.png)';
      expect(findMediaLines(md, 'a.png'), [0, 2]);
      expect(findMediaLines(md, 'b.png'), [4]);
      expect(findMediaLines(md, 'c.png'), isEmpty);
    });
  });

  group('insertMediaLine', () {
    test('空文档插入', () {
      expect(insertMediaLine('', 'a.png'), '![](a.png)');
    });

    test('追加到末尾时自动空行分隔', () {
      final out = insertMediaLine('一段文字', 'a.png');
      expect(out, '一段文字\n\n![](a.png)');
    });

    test('插到指定行前，并在媒体后补空行', () {
      final out = insertMediaLine('A\n\nB', 'a.png', line: 2);
      expect(out, 'A\n\n![](a.png)\n\nB');
    });

    test('行号越界按末尾处理', () {
      final out = insertMediaLine('A', 'a.png', line: 99);
      expect(out, contains('![](a.png)'));
      expect(out, startsWith('A'));
    });
  });

  group('removeMediaLine', () {
    test('删掉第一处引用', () {
      final (out, ok) = removeMediaLine('A\n\n![](a.png)\n\nB', 'a.png');
      expect(ok, isTrue);
      expect(out.contains('![](a.png)'), isFalse);
      expect(out, contains('A'));
      expect(out, contains('B'));
    });

    test('没有该媒体时原样返回', () {
      final (out, ok) = removeMediaLine('A', 'a.png');
      expect(ok, isFalse);
      expect(out, 'A');
    });

    test('重复引用只删一处', () {
      final (out, _) = removeMediaLine('![](a.png)\n\n![](a.png)', 'a.png');
      expect(findMediaLines(out, 'a.png'), hasLength(1));
    });
  });

  group('duplicateMediaLine', () {
    test('在原文后面插入同样的媒体行', () {
      final (out, ok) = duplicateMediaLine('A\n\n![](a.png)\n\nB', 'a.png');
      expect(ok, isTrue);
      expect(findMediaLines(out, 'a.png'), hasLength(2));
      expect(out.indexOf('![](a.png)'), lessThan(out.indexOf('B')));
    });

    test('没有该媒体时不改', () {
      final (out, ok) = duplicateMediaLine('A', 'x.png');
      expect(ok, isFalse);
      expect(out, 'A');
    });
  });

  group('moveMediaLine', () {
    test('上移与上一段交换', () {
      const md = '第一段\n\n![](a.png)\n\n第二段';
      final out = moveMediaLine(md, 'a.png', up: true);
      expect(out, '![](a.png)\n\n第一段\n\n第二段');
    });

    test('下移与下一段交换', () {
      const md = '第一段\n\n![](a.png)\n\n第二段';
      final out = moveMediaLine(md, 'a.png', up: false);
      expect(out, '第一段\n\n第二段\n\n![](a.png)');
    });

    test('已是最前时上移无效', () {
      const md = '![](a.png)\n\n第二段';
      expect(moveMediaLine(md, 'a.png', up: true), md);
    });

    test('已是最后时下移无效', () {
      const md = '第一段\n\n![](a.png)';
      expect(moveMediaLine(md, 'a.png', up: false), md);
    });

    test('与多行段落交换保持段落完整', () {
      const md = '第一行\n第二行\n\n![](a.png)';
      final out = moveMediaLine(md, 'a.png', up: true);
      expect(out, '![](a.png)\n\n第一行\n第二行');
    });

    test('与列表段落交换', () {
      const md = '- 项目一\n- 项目二\n\n![](v.mp4)\n\n结尾';
      final out = moveMediaLine(md, 'v.mp4', up: true);
      expect(out, '![](v.mp4)\n\n- 项目一\n- 项目二\n\n结尾');
    });

    test('url 不存在时原样返回', () {
      const md = 'A\n\nB';
      expect(moveMediaLine(md, 'a.png', up: true), md);
    });

    test('重复上移直到最前', () {
      const md = 'A\n\nB\n\n![](a.png)';
      var out = md;
      for (var i = 0; i < 5; i++) {
        out = moveMediaLine(out, 'a.png', up: true);
      }
      expect(out, '![](a.png)\n\nA\n\nB');
    });
  });

  group('moveMediaLineTo', () {
    test('移到指定块前', () {
      const md = 'A\n\n![](a.png)\n\nB';
      final out = moveMediaLineTo(md, 'a.png', 0);
      expect(out, '![](a.png)\n\nA\n\nB');
    });
  });

  group('Block.raw 源码', () {
    test('标题 / 列表 / 待办保留原始标记', () {
      final p = parseMarkdown('## 标题\n\n- 列表\n\n- [x] 待办');
      expect(p.blocks[0].raw, '## 标题');
      expect(p.blocks[1].raw, '- 列表');
      expect(p.blocks[2].raw, '- [x] 待办');
    });

    test('代码块保留围栏', () {
      final p = parseMarkdown('```dart\nvoid main() {}\n```');
      expect(p.blocks.single.raw, '```dart\nvoid main() {}\n```');
    });

    test('媒体块 raw 为媒体行', () {
      final p = parseMarkdown('![](a.png)');
      expect(p.blocks.single.raw, '![](a.png)');
    });

    test('段落 raw 为原文', () {
      final p = parseMarkdown('第一行\n第二行');
      expect(p.blocks.single.raw, '第一行\n第二行');
    });

    test('按 raw 拼回正文能还原内容', () {
      const md = '## 标题\n\n段落\n\n![](a.png)\n\n- [x] 完成';
      final p = parseMarkdown(md);
      final rebuilt = p.blocks.map((b) => b.raw).join('\n\n');
      expect(rebuilt, md);
    });
  });
}
