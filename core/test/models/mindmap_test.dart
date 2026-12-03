import 'package:notecode_core/src/models/mindmap.dart';
import 'package:test/test.dart';

void main() {
  group('MindMap.parse', () {
    test('解析多层级大纲', () {
      const md = '- 产品知识\n'
          '  - 竞品分析\n'
          '    - SWOT\n'
          '  - 用户研究\n'
          '    - 访谈法';
      final map = MindMap.parse('产品知识', md);
      expect(map.topLevelNodes.length, 1);
      final root = map.topLevelNodes.first;
      expect(root.text, '产品知识');
      expect(root.level, 0);
      expect(root.children.length, 2);
      expect(root.children[0].text, '竞品分析');
      expect(root.children[0].children[0].text, 'SWOT');
      expect(root.children[1].text, '用户研究');
      expect(root.children[1].children[0].text, '访谈法');
    });

    test('空文本返回空树', () {
      final map = MindMap.parse('x', '');
      expect(map.topLevelNodes, isEmpty);
      expect(map.nodes, isEmpty);
    });

    test('无 `-` 前缀的行被忽略', () {
      const md = '没有前缀\n- 有效节点';
      final map = MindMap.parse('x', md);
      expect(map.nodes.length, 1);
      expect(map.nodes.first.text, '有效节点');
    });

    test('多个同级顶层节点', () {
      const md = '- 节点1\n- 节点2\n- 节点3';
      final map = MindMap.parse('x', md);
      expect(map.topLevelNodes.length, 3);
      expect(map.nodes.map((n) => n.text).toList(), ['节点1', '节点2', '节点3']);
    });
  });

  group('MindMap.toMarkdown - round-trip', () {
    test('序列化后重新解析一致', () {
      final map = MindMap.parse('产品知识', '- 根\n  - 子1\n    - 孙\n  - 子2');
      final md = map.toMarkdown();
      final reparsed = MindMap.parse('产品知识', md);
      expect(reparsed.topLevelNodes.first.text, '根');
      expect(reparsed.topLevelNodes.first.children.length, 2);
      expect(reparsed.topLevelNodes.first.children[0].children[0].text, '孙');
    });
  });

  group('挖空', () {
    test('isCloze 识别 ==...==', () {
      final map = MindMap.parse('x', '- 普通节点\n- ==需求文档==');
      final nodes = map.nodes;
      expect(nodes[0].isCloze, false);
      expect(nodes[1].isCloze, true);
      expect(nodes[1].plainText, '需求文档');
    });

    test('clozeCount 统计节点内挖空数量', () {
      final map = MindMap.parse('x', '- ==a== 和 ==b==');
      expect(map.nodes.first.clozeCount, 2);
    });

    test('totalClozeCount / map.clozeCount 统计整树', () {
      final map = MindMap.parse('x', '- 根\n  - ==a==\n  - ==b== 和 ==c==');
      expect(map.clozeCount, 3);
    });

    test('clozeTexts 提取挖空节点纯文本', () {
      final map = MindMap.parse('x', '- 根\n  - ==竞品==\n  - 普通\n  - ==需求==');
      expect(map.clozeTexts(), ['竞品', '需求']);
    });
  });

  group('traverse', () {
    test('深度优先遍历', () {
      final map = MindMap.parse('x', '- a\n  - b\n    - c\n  - d');
      final texts = map.nodes.map((n) => n.text).toList();
      expect(texts, ['a', 'b', 'c', 'd']);
    });
  });
}
