/// 白板（Obsidian 画布）数据模型。
///
/// 文件格式与 Obsidian 的 JSON Canvas 规范保持一致，
/// 因此 NoteCode 生成的 `.canvas` 文件可直接用 Obsidian 桌面版打开：
/// ```json
/// {
///   "nodes": [
///     {"id":"1","type":"text","text":"…","x":0,"y":0,"width":260,"height":140}
///   ],
///   "edges": [
///     {"id":"e1","fromNode":"1","toNode":"2","fromSide":"right","toSide":"left"}
///   ]
/// }
/// ```
/// 本模块为纯 Dart（无 Flutter 依赖），几何计算与 JSON 读写均可单元测试。
library;

import 'dart:convert';

/// 画布节点类型（对应 JSON Canvas 的 `type` 字段）。
enum CanvasNodeType { text, file, group, link }

/// 连线的端点方向（对应 `fromSide` / `toSide`）。
enum CanvasSide { top, right, bottom, left }

/// Obsidian 的 6 个预设颜色（值 "1"–"6"）。
const Map<String, String> kCanvasPresetColors = {
  '1': '#FB464C', // 红
  '2': '#E9973F', // 橙
  '3': '#E0DE71', // 黄
  '4': '#44CF6E', // 绿
  '5': '#53DFDD', // 青
  '6': '#A882FF', // 紫
};

/// 把白板颜色值解析成十六进制色值。
///
/// 支持预设 `"1"`–`"6"` 与自定义 `"#RRGGBB"`；无法识别时返回 null。
String? canvasColorHex(String? color) {
  if (color == null || color.isEmpty) return null;
  final preset = kCanvasPresetColors[color];
  if (preset != null) return preset;
  var hex = color.trim();
  if (hex.startsWith('#')) hex = hex.substring(1);
  if (hex.length == 3) {
    hex = hex.split('').map((c) => '$c$c').join();
  }
  if (hex.length != 6) return null;
  final value = int.tryParse(hex, radix: 16);
  return value == null ? null : '#${hex.toUpperCase()}';
}

/// 解析节点类型，未知类型退化为文本节点。
CanvasNodeType canvasNodeTypeFrom(String? raw) {
  switch (raw) {
    case 'file':
      return CanvasNodeType.file;
    case 'group':
      return CanvasNodeType.group;
    case 'link':
      return CanvasNodeType.link;
    default:
      return CanvasNodeType.text;
  }
}

/// 解析端点方向，未知返回 null（由 Obsidian 自行选边）。
CanvasSide? canvasSideFrom(String? raw) {
  switch (raw) {
    case 'top':
      return CanvasSide.top;
    case 'right':
      return CanvasSide.right;
    case 'bottom':
      return CanvasSide.bottom;
    case 'left':
      return CanvasSide.left;
    default:
      return null;
  }
}

/// 画布上的一个节点（卡片 / 笔记引用 / 分组 / 链接）。
class CanvasNode {
  CanvasNode({
    required this.id,
    required this.type,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.color,
    this.text,
    this.file,
    this.subpath,
    this.label,
    this.url,
  });

  /// 文本卡片。
  factory CanvasNode.text({
    required String id,
    required String text,
    required double x,
    required double y,
    double width = 260,
    double height = 140,
    String? color,
  }) =>
      CanvasNode(
        id: id,
        type: CanvasNodeType.text,
        x: x,
        y: y,
        width: width,
        height: height,
        text: text,
        color: color,
      );

  /// 引用一条笔记（`file` 为工作区相对路径）。
  factory CanvasNode.fileRef({
    required String id,
    required String file,
    required double x,
    required double y,
    double width = 260,
    double height = 120,
    String? color,
    String? subpath,
  }) =>
      CanvasNode(
        id: id,
        type: CanvasNodeType.file,
        x: x,
        y: y,
        width: width,
        height: height,
        file: file,
        subpath: subpath,
        color: color,
      );

  /// 分组框。
  factory CanvasNode.group({
    required String id,
    required String label,
    required double x,
    required double y,
    double width = 420,
    double height = 280,
    String? color,
  }) =>
      CanvasNode(
        id: id,
        type: CanvasNodeType.group,
        x: x,
        y: y,
        width: width,
        height: height,
        label: label,
        color: color,
      );

  /// 外部链接。
  factory CanvasNode.link({
    required String id,
    required String url,
    required double x,
    required double y,
    double width = 260,
    double height = 80,
    String? color,
  }) =>
      CanvasNode(
        id: id,
        type: CanvasNodeType.link,
        x: x,
        y: y,
        width: width,
        height: height,
        url: url,
        color: color,
      );

  final String id;
  final CanvasNodeType type;

  double x;
  double y;
  double width;
  double height;

  /// 颜色：预设 `"1"`–`"6"` 或 `"#RRGGBB"`。
  String? color;

  /// 文本节点的正文。
  String? text;

  /// 文件节点引用的工作区相对路径。
  String? file;

  /// 文件节点的子路径（如 `#标题`）。
  String? subpath;

  /// 分组节点的标题。
  String? label;

  /// 链接节点的地址。
  String? url;

  /// 左上角坐标。
  ({double x, double y}) get topLeft => (x: x, y: y);

  /// 右下角坐标。
  ({double x, double y}) get bottomRight => (x: x + width, y: y + height);

  /// 是否包含画布坐标点。
  bool contains(double px, double py) =>
      px >= x && px <= x + width && py >= y && py <= y + height;

  /// 展示用的标题（文本 / 文件名 / 分组名 / 链接）。
  String get displayTitle {
    switch (type) {
      case CanvasNodeType.text:
        final t = text?.trim();
        return t == null || t.isEmpty ? '（空文本）' : t;
      case CanvasNodeType.file:
        final f = file ?? '';
        return f.isEmpty ? '（缺文件）' : f.split('/').last;
      case CanvasNodeType.group:
        final l = label?.trim();
        return l == null || l.isEmpty ? '分组' : l;
      case CanvasNodeType.link:
        return url ?? '';
    }
  }

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{
      'id': id,
      'type': type.name,
      'x': x,
      'y': y,
      'width': width,
      'height': height,
    };
    if (color != null) json['color'] = color;
    switch (type) {
      case CanvasNodeType.text:
        json['text'] = text ?? '';
      case CanvasNodeType.file:
        json['file'] = file ?? '';
        if (subpath != null) json['subpath'] = subpath;
      case CanvasNodeType.group:
        json['label'] = label ?? '';
      case CanvasNodeType.link:
        json['url'] = url ?? '';
    }
    return json;
  }

  /// 宽松解析：缺字段用默认值补齐，`id` 缺失时返回 null。
  static CanvasNode? fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) return null;
    final type = canvasNodeTypeFrom(json['type'] as String?);
    double num_(Object? v, double fallback) =>
        v is num ? v.toDouble() : fallback;
    return CanvasNode(
      id: id,
      type: type,
      x: num_(json['x'], 0),
      y: num_(json['y'], 0),
      width: num_(json['width'], 260),
      height: num_(json['height'], 140),
      color: json['color'] as String?,
      text: json['text'] as String?,
      file: json['file'] as String?,
      subpath: json['subpath'] as String?,
      label: json['label'] as String?,
      url: json['url'] as String?,
    );
  }
}

/// 画布上的一条连线。
class CanvasEdge {
  CanvasEdge({
    required this.id,
    required this.fromNode,
    required this.toNode,
    this.fromSide,
    this.toSide,
    this.fromEnd = 'none',
    this.toEnd = 'arrow',
    this.label,
    this.color,
  });

  final String id;
  final String fromNode;
  final String toNode;
  final CanvasSide? fromSide;
  final CanvasSide? toSide;

  /// 起点端点样式：`none` / `arrow`。
  final String fromEnd;

  /// 终点端点样式：`none` / `arrow`。
  final String toEnd;

  final String? label;
  final String? color;

  Map<String, dynamic> toJson() {
    final json = <String, dynamic>{
      'id': id,
      'fromNode': fromNode,
      'toNode': toNode,
    };
    if (fromSide != null) json['fromSide'] = fromSide!.name;
    if (toSide != null) json['toSide'] = toSide!.name;
    if (fromEnd != 'none') json['fromEnd'] = fromEnd;
    if (toEnd != 'none') json['toEnd'] = toEnd;
    if (label != null) json['label'] = label;
    if (color != null) json['color'] = color;
    return json;
  }

  static CanvasEdge? fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final from = json['fromNode'];
    final to = json['toNode'];
    if (id is! String || id.isEmpty || from is! String || to is! String) {
      return null;
    }
    return CanvasEdge(
      id: id,
      fromNode: from,
      toNode: to,
      fromSide: canvasSideFrom(json['fromSide'] as String?),
      toSide: canvasSideFrom(json['toSide'] as String?),
      fromEnd: json['fromEnd'] as String? ?? 'none',
      toEnd: json['toEnd'] as String? ?? 'arrow',
      label: json['label'] as String?,
      color: json['color'] as String?,
    );
  }
}

/// 一批节点的包围盒（供「适应画布」使用）。
class CanvasBounds {
  const CanvasBounds({
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  double get width => maxX - minX;
  double get height => maxY - minY;
  double get centerX => (minX + maxX) / 2;
  double get centerY => (minY + maxY) / 2;

  /// 空画布包围盒（原点零尺寸）。
  static const CanvasBounds empty =
      CanvasBounds(minX: 0, minY: 0, maxX: 0, maxY: 0);
}

/// 一个白板文件（`.canvas`）。
class CanvasFile {
  CanvasFile({List<CanvasNode>? nodes, List<CanvasEdge>? edges})
      : nodes = nodes ?? <CanvasNode>[],
        edges = edges ?? <CanvasEdge>[];

  final List<CanvasNode> nodes;
  final List<CanvasEdge> edges;

  int _seq = 0;

  /// 解析 `JSON Canvas` 文本，无法解析时抛 [FormatException]。
  factory CanvasFile.parse(String text) {
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('画布文件格式不正确');
    }
    return CanvasFile.fromJson(decoded);
  }

  /// 解析失败时返回空画布（读文件更稳妥）。
  static CanvasFile decodeOrEmpty(String text) {
    if (text.trim().isEmpty) return CanvasFile();
    try {
      return CanvasFile.parse(text);
    } on FormatException {
      return CanvasFile();
    }
  }

  factory CanvasFile.fromJson(Map<String, dynamic> json) {
    final canvas = CanvasFile();
    final rawNodes = json['nodes'];
    if (rawNodes is List) {
      for (final raw in rawNodes) {
        if (raw is Map<String, dynamic>) {
          final node = CanvasNode.fromJson(raw);
          if (node != null) canvas.nodes.add(node);
        }
      }
    }
    final rawEdges = json['edges'];
    if (rawEdges is List) {
      for (final raw in rawEdges) {
        if (raw is Map<String, dynamic>) {
          final edge = CanvasEdge.fromJson(raw);
          if (edge != null) canvas.edges.add(edge);
        }
      }
    }
    return canvas;
  }

  Map<String, dynamic> toJson() => {
        'nodes': [for (final n in nodes) n.toJson()],
        'edges': [for (final e in edges) e.toJson()],
      };

  /// 序列化为 JSON 文本（Obsidian 可直接读取）。
  String encode() => jsonEncode(toJson());

  /// 生成一个新节点 / 连线的 id。
  String newId([String prefix = 'n']) {
    _seq++;
    final ts = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    return '$prefix$ts-$_seq';
  }

  /// 按 id 查节点。
  CanvasNode? node(String id) {
    for (final n in nodes) {
      if (n.id == id) return n;
    }
    return null;
  }

  /// 加一张文本卡片。
  CanvasNode addText({
    required String text,
    required double x,
    required double y,
    double width = 260,
    double height = 140,
    String? color,
    String? id,
  }) {
    final node = CanvasNode.text(
      id: id ?? newId('t'),
      text: text,
      x: x,
      y: y,
      width: width,
      height: height,
      color: color,
    );
    nodes.add(node);
    return node;
  }

  /// 加一个引用笔记的节点。
  CanvasNode addFileRef({
    required String file,
    required double x,
    required double y,
    double width = 260,
    double height = 120,
    String? color,
    String? id,
  }) {
    final node = CanvasNode.fileRef(
      id: id ?? newId('f'),
      file: file,
      x: x,
      y: y,
      width: width,
      height: height,
      color: color,
    );
    nodes.add(node);
    return node;
  }

  /// 加一个分组框。
  CanvasNode addGroup({
    required String label,
    required double x,
    required double y,
    double width = 420,
    double height = 280,
    String? color,
    String? id,
  }) {
    final node = CanvasNode.group(
      id: id ?? newId('g'),
      label: label,
      x: x,
      y: y,
      width: width,
      height: height,
      color: color,
    );
    nodes.add(node);
    return node;
  }

  /// 加一条连线（已存在同向连线时返回已有的那条）。
  CanvasEdge addEdge({
    required String fromNode,
    required String toNode,
    CanvasSide? fromSide,
    CanvasSide? toSide,
    String? label,
    String? color,
    String? id,
  }) {
    for (final e in edges) {
      if (e.fromNode == fromNode && e.toNode == toNode) return e;
    }
    final edge = CanvasEdge(
      id: id ?? newId('e'),
      fromNode: fromNode,
      toNode: toNode,
      fromSide: fromSide,
      toSide: toSide,
      label: label,
      color: color,
    );
    edges.add(edge);
    return edge;
  }

  /// 删除节点，并连带删除挂在它上面的连线。返回是否删到。
  bool removeNode(String id) {
    final before = nodes.length;
    nodes.removeWhere((n) => n.id == id);
    edges.removeWhere((e) => e.fromNode == id || e.toNode == id);
    return nodes.length != before;
  }

  /// 删除一条连线。
  bool removeEdge(String id) {
    final before = edges.length;
    edges.removeWhere((e) => e.id == id);
    return edges.length != before;
  }

  /// 所有节点的包围盒；空画布返回 [CanvasBounds.empty]。
  CanvasBounds bounds() {
    if (nodes.isEmpty) return CanvasBounds.empty;
    var minX = double.infinity;
    var minY = double.infinity;
    var maxX = double.negativeInfinity;
    var maxY = double.negativeInfinity;
    for (final n in nodes) {
      if (n.x < minX) minX = n.x;
      if (n.y < minY) minY = n.y;
      if (n.x + n.width > maxX) maxX = n.x + n.width;
      if (n.y + n.height > maxY) maxY = n.y + n.height;
    }
    return CanvasBounds(minX: minX, minY: minY, maxX: maxX, maxY: maxY);
  }

  /// 把画布坐标点 `(px, py)` 上最上层的节点找出来。
  ///
  /// 分组框只在没有命中普通节点时才算命中（避免挡住框内卡片）。
  CanvasNode? hitTest(double px, double py) {
    CanvasNode? group;
    for (final n in nodes.reversed) {
      if (!n.contains(px, py)) continue;
      if (n.type == CanvasNodeType.group) {
        group ??= n;
        continue;
      }
      return n;
    }
    return group;
  }
}
