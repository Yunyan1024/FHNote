import 'package:notecode_core/src/markdown/parser.dart';
import 'package:test/test.dart';

void main() {
  group('parseMarkdown - 块级结构', () {
    test('标题层级', () {
      final r = parseMarkdown('# 一级\n## 二级\n###### 六级');
      final headings = r.blocks.where((b) => b.type == BlockType.heading).toList();
      expect(headings.length, 3);
      expect(headings[0].level, 1);
      expect(headings[0].text, '一级');
      expect(headings[2].level, 6);
    });

    test('段落合并', () {
      final r = parseMarkdown('第一行\n第二行\n\n第三行');
      final paras = r.blocks.where((b) => b.type == BlockType.paragraph).toList();
      expect(paras.length, 2);
      expect(paras[0].text, '第一行\n第二行');
      expect(paras[1].text, '第三行');
    });

    test('引用块', () {
      final r = parseMarkdown('> 引用内容');
      final quotes = r.blocks.where((b) => b.type == BlockType.quote).toList();
      expect(quotes.length, 1);
      expect(quotes[0].text, '引用内容');
    });

    test('代码块与语言', () {
      final r = parseMarkdown('```yaml\ntype: note\n```');
      final codes = r.blocks.where((b) => b.type == BlockType.code).toList();
      expect(codes.length, 1);
      expect(codes[0].language, 'yaml');
      expect(codes[0].text, 'type: note');
    });

    test('代码块内的标记不解析为块', () {
      final r = parseMarkdown('```\n# 不是标题\n- 不是列表\n```\n# 是标题');
      final headings = r.blocks.where((b) => b.type == BlockType.heading).toList();
      expect(headings.length, 1);
      expect(headings[0].text, '是标题');
    });

    test('待办勾选状态', () {
      final r = parseMarkdown('- [ ] 未完成\n- [x] 已完成\n- [X] 也完成');
      final tasks = r.blocks.where((b) => b.type == BlockType.task).toList();
      expect(tasks.length, 3);
      expect(tasks[0].checked, false);
      expect(tasks[1].checked, true);
      expect(tasks[2].checked, true);
    });

    test('水平线', () {
      final r = parseMarkdown('a\n---\nb');
      expect(r.blocks.any((b) => b.type == BlockType.hr), true);
    });
  });

  group('parseInlines - 行内元素', () {
    test('加粗与斜体', () {
      final inlines = parseInlines('**粗** 和 *斜* 文本');
      expect(inlines.any((i) => i.type == InlineType.bold && i.text == '粗'),
          true);
      expect(
          inlines.any((i) => i.type == InlineType.italic && i.text == '斜'), true);
    });

    test('行内代码', () {
      final inlines = parseInlines('用 `flutter test` 测试');
      expect(inlines.any((i) => i.type == InlineType.code && i.text == 'flutter test'),
          true);
    });

    test('双向链接', () {
      final inlines = parseInlines('参考 [[思源笔记]] 的交互');
      expect(inlines.any((i) => i.type == InlineType.wikiLink && i.text == '思源笔记'),
          true);
    });

    test('标签', () {
      final inlines = parseInlines('这是 #生活 标签');
      expect(inlines.any((i) => i.type == InlineType.tag && i.text == '生活'),
          true);
    });

    test('高亮 ==...==', () {
      final inlines = parseInlines('这是 ==高亮== 内容');
      expect(
          inlines.any((i) => i.type == InlineType.highlight && i.text == '高亮'),
          true);
    });

    test('# 后接数字不应识别为标签', () {
      // "#1" 不视为标签
      final inlines = parseInlines('排名 #1 的内容');
      expect(inlines.where((i) => i.type == InlineType.tag), isEmpty);
    });
  });

  group('卡片候选与元数据提取', () {
    test('提取高亮候选', () {
      final r = parseMarkdown('整理「==笔记选段制卡==」的交互');
      expect(r.candidates.length, 1);
      expect(r.candidates[0].inline.text, '笔记选段制卡');
      expect(r.candidates[0].inline.type, InlineType.highlight);
    });

    test('提取双向链接列表', () {
      final r = parseMarkdown('见 [[A]] 与 [[B]] 和 [[A]]');
      expect(r.wikiLinks, ['A', 'B', 'A']);
    });

    test('提取标签列表', () {
      final r = parseMarkdown('#生活 #工作 记录');
      expect(r.tags, ['生活', '工作']);
    });

    test('块级 clozeCount 统计', () {
      final r = parseMarkdown('研究 FSRS 的 ==最优参数== 和 ==间隔==');
      final para = r.blocks.firstWhere((b) => b.type == BlockType.paragraph);
      expect(para.clozeCount, 2);
      expect(para.hasCardCandidate, true);
    });
  });
}
