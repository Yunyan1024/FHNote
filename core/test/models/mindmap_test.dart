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

  group('坐标 / 样式序列化', () {
    test('MindNode toJson/fromJson 往返保留坐标/颜色/形状', () {
      final node = MindNode(
        text: '节点',
        level: 1,
        x: 12.5,
        y: 30.0,
        color: '#8B5CF6',
        shape: MindNodeShape.capsule,
        children: [MindNode(text: '子', x: 1, y: 2)],
      );
      final restored = MindNode.fromJson(node.toJson());
      expect(restored.text, '节点');
      expect(restored.level, 1);
      expect(restored.x, 12.5);
      expect(restored.y, 30.0);
      expect(restored.color, '#8B5CF6');
      expect(restored.shape, MindNodeShape.capsule);
      expect(restored.children.single.text, '子');
    });

    test('MindNode.fromJson 旧数据（缺坐标/颜色/形状）回落默认值', () {
      final node = MindNode.fromJson(<String, dynamic>{'text': '旧节点'});
      expect(node.x, 0);
      expect(node.y, 0);
      expect(node.color, isNull);
      expect(node.shape, MindNodeShape.rounded);
    });

    test('MindMap toSidecarJson/fromSidecarJson 往返一致', () {
      final map = MindMap.parse('产品', '- 根\n  - 子1\n  - 子2');
      map.autoLayout();
      final restored = MindMap.fromSidecarJson(map.toSidecarJson());
      expect(restored.title, '产品');
      expect(restored.nodes.length, 3);
      expect(restored.nodes[0].text, '根');
      expect(restored.nodes[0].x, map.nodes[0].x);
      expect(restored.nodes[0].y, map.nodes[0].y);
    });
  });

  group('autoLayout / applyLayout', () {
    test('autoLayout 生成左→右树布局且父子不重叠', () {
      final map = MindMap.parse('x', '- 根\n  - 子1\n  - 子2\n    - 孙');
      map.autoLayout();
      final root = map.nodes[0];
      final child1 = map.nodes[1];
      final child2 = map.nodes[2];
      final grand = map.nodes[3];
      // 父在左，子/孙依次向右
      expect(root.x, lessThan(child1.x));
      expect(child1.x, lessThan(grand.x));
      // 同级兄弟 y 不同
      expect(child1.y, isNot(equals(child2.y)));
    });

    test('applyLayout 按 DFS 顺序覆盖坐标/颜色/形状，文字保留', () {
      final mine = MindMap.parse('x', '- a\n  - b\n  - c');
      final layout = MindMap.parse('x', '- a\n  - b\n  - c');
      layout.autoLayout();
      final before = layout.nodes[1].text;
      expect(before, 'b');
      mine.applyLayout(layout);
      expect(mine.nodes[0].text, 'a');
      expect(mine.nodes[0].x, layout.nodes[0].x);
      expect(mine.nodes[1].x, layout.nodes[1].x);
      expect(mine.nodes[2].x, layout.nodes[2].x);
    });
  });
}
