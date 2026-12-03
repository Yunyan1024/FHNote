/// 思维导图模型（幕布式大纲）。
///
/// 幕布式导图 = 缩进层级的大纲文本。每个节点是一行，缩进表示层级。
/// 存储为 Markdown 无序列表（`- ` 前缀 + 缩进），既是大纲又是导图数据。
///
/// 挖空：节点文字中的 `==...==` 即挖空（复用高亮语法）。
/// 整图生成闪卡：整张导图可作为一张卡片（挖空变填空）。
library;

import '../markdown/parser.dart';

/// 气泡形状。
enum MindNodeShape { rounded, capsule, square }

/// 形状 → 字符串。
String mindNodeShapeToString(MindNodeShape s) => s.name;

/// 字符串 → 形状（未知回落 rounded）。
MindNodeShape mindNodeShapeFromString(String s) {
  switch (s) {
    case 'capsule':
      return MindNodeShape.capsule;
    case 'square':
      return MindNodeShape.square;
    default:
      return MindNodeShape.rounded;
  }
}

/// 一个导图节点。
class MindNode {
  MindNode({
    required this.text,
    this.level = 0,
    List<MindNode>? children,
    this.x = 0,
    this.y = 0,
    this.color,
    this.shape = MindNodeShape.rounded,
  }) : children = children ?? [];

  /// 节点文字（不含 `- ` 前缀与缩进，保留 `==...==` 挖空标记）。
  /// 可变：画布里点选可改字。
  String text;

  /// 层级（0 = 根）。
  final int level;

  /// 子节点（可变，供解析时追加）。
  final List<MindNode> children;

  /// 画布坐标（气泡左上角，逻辑像素）。
  double x;
  double y;

  /// 气泡颜色（十六进制字符串，如 `#8B5CF6`；null = 默认）。
  String? color;

  /// 气泡形状。
  MindNodeShape shape;

  /// 序列化（供侧车 JSON）。
  Map<String, dynamic> toJson() => {
        'text': text,
        'level': level,
        'x': x,
        'y': y,
        if (color != null) 'color': color,
        'shape': mindNodeShapeToString(shape),
        if (children.isNotEmpty)
          'children': children.map((c) => c.toJson()).toList(),
      };

  /// 反序列化（兼容旧数据：缺字段用默认值）。
  factory MindNode.fromJson(Map<String, dynamic> json) => MindNode(
        text: json['text'] as String? ?? '',
        level: (json['level'] as num?)?.toInt() ?? 0,
        x: (json['x'] as num?)?.toDouble() ?? 0,
        y: (json['y'] as num?)?.toDouble() ?? 0,
        color: json['color'] as String?,
        shape: mindNodeShapeFromString(json['shape'] as String? ?? 'rounded'),
        children: (json['children'] as List?)
                ?.map((e) => MindNode.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );

  /// 该节点的纯文本（去除挖空标记）。
  String get plainText => text.replaceAll('==', '');

  /// 该节点是否为挖空节点（含 `==...==`）。
  bool get isCloze => text.contains('==');

  /// 该节点中的挖空数量。
  int get clozeCount => parseInlines(text)
      .where((i) => i.type == InlineType.highlight)
      .length;

  /// 深度优先遍历所有节点（含自身）。
  List<MindNode> traverse() {
    final result = <MindNode>[this];
    for (final c in children) {
      result.addAll(c.traverse());
    }
    return result;
  }

  /// 整棵树（含自身）的挖空总数。
  int get totalClozeCount =>
      traverse().fold(0, (sum, n) => sum + n.clozeCount);

  MindNode copyWith({List<MindNode>? children}) => MindNode(
        text: text,
        level: level,
        x: x,
        y: y,
        color: color,
        shape: shape,
        children: children ?? this.children,
      );
}

/// 思维导图（一棵大纲树）。
class MindMap {
  MindMap({required this.title, this.root});

  final String title;
  MindNode? root;

  /// 所有顶层节点（不含虚拟根）。
  List<MindNode> get topLevelNodes =>
      root == null ? const [] : List.unmodifiable(root!.children);

  /// 所有节点（深度优先，不含虚拟根）。
  List<MindNode> get nodes {
    final result = <MindNode>[];
    for (final n in root?.children ?? const <MindNode>[]) {
      result.addAll(n.traverse());
    }
    return result;
  }

  /// 挖空总数。
  int get clozeCount => nodes.fold(0, (sum, n) => sum + n.clozeCount);

  /// 序列化为 Markdown 大纲文本（幕布格式）。
  String toMarkdown() {
    final buffer = StringBuffer();
    for (final n in root?.children ?? const <MindNode>[]) {
      _writeNode(buffer, n, 0);
    }
    return buffer.toString();
  }

  void _writeNode(StringBuffer buffer, MindNode node, int indent) {
    buffer.write('  ' * indent);
    buffer.write('- ');
    buffer.writeln(node.text);
    for (final c in node.children) {
      _writeNode(buffer, c, indent + 1);
    }
  }

  /// 从 Markdown 大纲文本解析。
  factory MindMap.parse(String title, String markdown) {
    final lines = markdown.replaceAll('\r\n', '\n').split('\n');
    // 先解析为（level, text）列表
    final entries = <(int, String)>[];
    for (final raw in lines) {
      if (raw.trim().isEmpty) continue;
      final m = RegExp(r'^(\s*)-\s+(.*)$').firstMatch(raw);
      if (m == null) continue;
      final indent = m.group(1)!.length;
      final text = m.group(2)!.trim();
      entries.add((indent ~/ 2, text));
    }

    if (entries.isEmpty) return MindMap(title: title);

    // 虚拟根：title 作为根，所有顶层节点挂其下。
    final root = MindNode(text: title, level: -1);
    final stack = <MindNode>[root];
    final stackLevels = <int>[-1];

    for (final (level, text) in entries) {
      final node = MindNode(text: text, level: level);
      // 回退到严格小于 level 的最近父节点
      while (stackLevels.isNotEmpty && stackLevels.last >= level) {
        stack.removeLast();
        stackLevels.removeLast();
      }
      stack.last.children.add(node);
      stack.add(node);
      stackLevels.add(level);
    }

    return MindMap(title: title, root: root);
  }

  /// 整图生成闪卡的前置数据：挖空节点的文本列表。
  List<String> clozeTexts() {
    return nodes.where((n) => n.isCloze).map((n) => n.plainText).toList();
  }

  /// 序列化为侧车 JSON（含坐标/颜色/形状，供 `.notecode/mindmaps/<name>.json`）。
  Map<String, dynamic> toSidecarJson() => {
        'title': title,
        'nodes': [
          for (final n in root?.children ?? const <MindNode>[]) n.toJson(),
        ],
      };

  /// 从侧车 JSON 恢复整棵树（含坐标/颜色/形状）。
  factory MindMap.fromSidecarJson(Map<String, dynamic> json) {
    final title = json['title'] as String? ?? '';
    final root = MindNode(text: title, level: -1);
    final nodes = (json['nodes'] as List?)
            ?.map((e) => MindNode.fromJson(e as Map<String, dynamic>))
            .toList() ??
        const [];
    root.children.addAll(nodes);
    return MindMap(title: title, root: root);
  }

  /// 自动布局（左→右树）：叶子按序排 y，父节点 y = 子节点均值。
  void autoLayout() {
    double y = 40;
    void lay(MindNode node, int depth) {
      node.x = 40 + depth * 190.0;
      if (node.children.isEmpty) {
        node.y = y;
        y += 90.0;
      } else {
        for (final c in node.children) {
          lay(c, depth + 1);
        }
        node.y =
            node.children.map((c) => c.y).reduce((a, b) => a + b) /
                node.children.length;
      }
    }
    for (final n in root?.children ?? const <MindNode>[]) {
      lay(n, 0);
    }
  }

  /// 用另一棵树的坐标/颜色/形状覆盖当前树（按 DFS 顺序匹配，节点数取较小者）。
  ///
  /// 用于「大纲文本是权威，侧车只提供布局」的合并：文字保留当前树，
  /// 位置/颜色/形状取自 [layout]。
  void applyLayout(MindMap layout) {
    final mine = nodes;
    final theirs = layout.nodes;
    final n = mine.length < theirs.length ? mine.length : theirs.length;
    for (var i = 0; i < n; i++) {
      mine[i].x = theirs[i].x;
      mine[i].y = theirs[i].y;
      mine[i].color = theirs[i].color;
      mine[i].shape = theirs[i].shape;
    }
  }
}
