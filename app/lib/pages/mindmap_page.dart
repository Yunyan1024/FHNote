import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';

/// 思维导图页 —— 自由画布（无边记式）+ 幕布式大纲切换。
///
/// 画布：`InteractiveViewer` 缩放/平移 + `Stack` 气泡 + `CustomPainter` 贝塞尔连线；
/// 节点坐标/颜色/形状持久化到侧车 `.notecode/mindmaps/<name>.json`，
/// 正文仍是 Markdown 大纲，供大纲模式与制卡使用。
class MindmapPage extends StatefulWidget {
  const MindmapPage({super.key, required this.state, required this.name});

  final AppState state;
  final String name;

  @override
  State<MindmapPage> createState() => _MindmapPageState();
}

class _MindmapPageState extends State<MindmapPage> {
  nc.MindMap? _map;
  bool _loaded = false;
  bool _canvasMode = true;
  nc.MindNode? _selected;
  final TextEditingController _outline = TextEditingController();

  static const double _canvasW = 4000;
  static const double _canvasH = 4000;

  // 气泡预设颜色（十六进制）
  static const List<String> _palette = [
    '#8B5CF6', '#4CAF7D', '#E0A82E', '#E06C6C', '#3B82F6', '#EC4899',
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _outline.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final note = await widget.state.readMindmap(widget.name);
    _outline.text = note.body;
    final map = await _mapFromOutline(note.body);
    if (!mounted) return;
    setState(() {
      _map = map;
      _loaded = true;
    });
  }

  /// 从大纲文本构造导图：有侧车且节点数一致则沿用布局，否则自动布局。
  Future<nc.MindMap> _mapFromOutline(String text) async {
    final map = nc.MindMap.parse(widget.name, text);
    final sidecar = await widget.state.readMindmapSidecar(widget.name);
    if (sidecar != null) {
      final sm = nc.MindMap.fromSidecarJson(sidecar);
      if (sm.nodes.length == map.nodes.length) {
        map.applyLayout(sm);
      } else {
        map.autoLayout();
      }
    } else {
      map.autoLayout();
    }
    return map;
  }

  /// 保存正文（大纲）+ 侧车（坐标/颜色/形状）。
  Future<void> _persist() async {
    final map = _map;
    if (map == null) return;
    await widget.state.writeMindmap(widget.name, map.toMarkdown());
    await widget.state.writeMindmapSidecar(widget.name, map.toSidecarJson());
  }

  Future<void> _save() async {
    if (_canvasMode) {
      await _persist();
    } else {
      await widget.state.writeMindmap(widget.name, _outline.text);
      final map = await _mapFromOutline(_outline.text);
      await widget.state.writeMindmapSidecar(widget.name, map.toSidecarJson());
    }
  }

  Future<void> _saveAndClose() async {
    await _save();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _makeCards() async {
    final text = _canvasMode ? _map!.toMarkdown() : _outline.text;
    final deck = await promptText(
      context,
      title: '整图生成闪卡',
      hint: '卡组名称',
      initial: '默认',
    );
    if (deck == null || deck.isEmpty) return;
    final n = widget.state.makeClozeFromMindmap(
      source: 'Mindmaps/${widget.name}.md',
      deck: deck,
      text: text,
    );
    if (n == 0) {
      toast(context, '没找到挖空节点。在节点文字里用 ==文字== 标出要背的部分。');
      return;
    }
    await widget.state.persistCards();
    if (!mounted) return;
    toast(context, '已生成 $n 张卡到卡组「$deck」');
  }

  // ── 模式切换 ─────────────────────────────────
  Future<void> _toggleMode() async {
    if (_canvasMode) {
      setState(() {
        _outline.text = _map!.toMarkdown();
        _canvasMode = false;
        _selected = null;
      });
    } else {
      final map = await _mapFromOutline(_outline.text);
      if (!mounted) return;
      setState(() {
        _map = map;
        _selected = null;
        _canvasMode = true;
      });
    }
  }

  // ── 节点操作 ─────────────────────────────────
  void _wrapSelected(String open, String close) {
    final n = _selected;
    if (n == null) return;
    setState(() => n.text = '$open${n.text}$close');
    _persist();
  }

  Future<void> _renameSelected() async {
    final n = _selected;
    if (n == null) return;
    final v = await promptText(context, title: '改字', initial: n.text);
    if (v == null) return;
    setState(() => n.text = v);
    _persist();
  }

  void _addChild() {
    final n = _selected;
    if (n == null) return;
    setState(() {
      n.children.add(nc.MindNode(
        text: '新节点',
        level: n.level + 1,
        x: n.x + 190,
        y: n.y + 70,
        color: n.color,
        shape: n.shape,
      ));
    });
    _persist();
  }

  void _deleteSelected() {
    final n = _selected;
    if (n == null || _map?.root == null) return;
    _removeNode(n);
    setState(() => _selected = null);
    _persist();
  }

  bool _removeNode(nc.MindNode target) {
    final root = _map!.root;
    if (root == null) return false;
    return _removeFrom(root, target);
  }

  bool _removeFrom(nc.MindNode parent, nc.MindNode target) {
    if (parent.children.remove(target)) return true;
    for (final c in parent.children) {
      if (_removeFrom(c, target)) return true;
    }
    return false;
  }

  // ── 样式 ─────────────────────────────────────
  void _applyColor(String hex) {
    setState(() {
      if (_selected != null) {
        _selected!.color = hex;
      } else {
        for (final n in _map!.nodes) {
          n.color = hex;
        }
      }
    });
    _persist();
  }

  void _applyShape(nc.MindNodeShape shape) {
    setState(() {
      if (_selected != null) {
        _selected!.shape = shape;
      } else {
        for (final n in _map!.nodes) {
          n.shape = shape;
        }
      }
    });
    _persist();
  }

  Future<void> _showStyleMenu() async {
    final colors = _colors(context);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _selected == null ? '气泡颜色（应用到全部）' : '气泡颜色',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.text,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final hex in _palette)
                    GestureDetector(
                      onTap: () {
                        Navigator.pop(ctx);
                        _applyColor(hex);
                      },
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: _hexToColor(hex),
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.border),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                '气泡形状',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.text,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  for (final (shape, label) in const [
                    (nc.MindNodeShape.rounded, '圆角'),
                    (nc.MindNodeShape.capsule, '胶囊'),
                    (nc.MindNodeShape.square, '方形'),
                  ])
                    ActionChip(
                      label: Text(label),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _applyShape(shape);
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── 构建 ─────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final colors = _colors(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _saveAndClose,
        ),
        title: Text(widget.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome_outlined),
            tooltip: '整图生成闪卡',
            onPressed: _makeCards,
          ),
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: '保存',
            onPressed: () async {
              await _save();
              if (mounted) toast(context, '已保存');
            },
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                Positioned.fill(
                  child: _canvasMode ? _buildCanvas(colors) : _buildOutline(colors),
                ),
                Positioned(
                  right: 14,
                  bottom: 14,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _roundBtn(
                        colors,
                        _canvasMode ? Icons.list : Icons.hub_outlined,
                        _canvasMode ? '大纲' : '画布',
                        _toggleMode,
                      ),
                      const SizedBox(height: 10),
                      if (_canvasMode)
                        _roundBtn(colors, Icons.palette_outlined, '样式', _showStyleMenu),
                    ],
                  ),
                ),
                if (_canvasMode && _selected != null)
                  Positioned(
                    left: 14,
                    right: 80,
                    bottom: 14,
                    child: _buildNodeToolbar(colors),
                  ),
              ],
            ),
    );
  }

  Widget _buildCanvas(NoteColors colors) {
    final nodes = _map!.nodes;
    return InteractiveViewer(
      constrained: false,
      minScale: 0.2,
      maxScale: 3,
      boundaryMargin: const EdgeInsets.all(600),
      child: SizedBox(
        width: _canvasW,
        height: _canvasH,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _LinkPainter(nodes: nodes, color: colors.border),
              ),
            ),
            for (final node in nodes) _bubble(colors, node),
          ],
        ),
      ),
    );
  }

  Widget _buildOutline(NoteColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: TextField(
        controller: _outline,
        maxLines: null,
        expands: true,
        textAlignVertical: TextAlignVertical.top,
        style: TextStyle(
          fontSize: 15,
          height: 1.75,
          color: colors.text,
          fontFamily: 'monospace',
        ),
        decoration: InputDecoration(
          hintText: '幕布式大纲：每行一个节点，缩进表示层级。\n\n'
              '- 中心主题\n  - 分支 1\n    - ==要背的点==\n  - 分支 2\n\n'
              '把要背的用 ==文字== 包起来，点右上角 ✨ 整图生成闪卡。',
          hintStyle: TextStyle(color: colors.text3),
          border: InputBorder.none,
        ),
      ),
    );
  }

  Widget _bubble(NoteColors colors, nc.MindNode node) {
    final selected = identical(node, _selected);
    final fill = _colorFromHex(node.color) ?? colors.accent;
    final radius = _radiusForShape(node.shape);
    return Positioned(
      left: node.x,
      top: node.y,
      child: GestureDetector(
        onTap: () => setState(() => _selected = node),
        onPanUpdate: (d) {
          setState(() {
            node.x += d.delta.dx;
            node.y += d.delta.dy;
          });
        },
        onPanEnd: (_) => _persist(),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: radius,
            border: Border.all(
              color: selected ? colors.text : Colors.transparent,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Text(
            node.plainText.isEmpty ? '（空）' : node.plainText,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNodeToolbar(NoteColors colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: BoxDecoration(
        color: colors.elev,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _tbBtn(colors, Icons.edit_outlined, '改字', _renameSelected),
            _tbBtn(colors, Icons.add_circle_outline, '子节点', _addChild),
            _tbBtn(colors, Icons.format_bold, '加粗', () => _wrapSelected('**', '**')),
            _tbBtn(colors, Icons.format_italic, '倾斜', () => _wrapSelected('*', '*')),
            _tbBtn(colors, Icons.format_strikethrough, '删除线', () => _wrapSelected('~~', '~~')),
            _tbBtn(colors, Icons.border_color, '高亮', () => _wrapSelected('==', '==')),
            _tbBtn(colors, Icons.delete_outline, '删除', _deleteSelected),
          ],
        ),
      ),
    );
  }

  Widget _tbBtn(
    NoteColors colors,
    IconData icon,
    String tooltip,
    VoidCallback onTap,
  ) {
    return IconButton(
      icon: Icon(icon),
      tooltip: tooltip,
      color: colors.text2,
      visualDensity: VisualDensity.compact,
      onPressed: onTap,
    );
  }

  Widget _roundBtn(
    NoteColors colors,
    IconData icon,
    String tooltip,
    VoidCallback onTap,
  ) {
    return Material(
      color: colors.elev,
      shape: const CircleBorder(),
      elevation: 3,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(icon, size: 22, color: colors.text2),
          ),
        ),
      ),
    );
  }

  // ── 工具 ─────────────────────────────────────
  NoteColors _colors(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? NoteTheme.darkColors
          : NoteTheme.lightColors;

  Color _hexToColor(String hex) {
    var h = hex.replaceAll('#', '');
    if (h.length == 6) h = 'FF$h';
    return Color(int.parse(h, radix: 16));
  }

  Color? _colorFromHex(String? hex) => hex == null ? null : _hexToColor(hex);

  BorderRadius _radiusForShape(nc.MindNodeShape shape) {
    switch (shape) {
      case nc.MindNodeShape.rounded:
        return BorderRadius.circular(8);
      case nc.MindNodeShape.capsule:
        return BorderRadius.circular(24);
      case nc.MindNodeShape.square:
        return BorderRadius.circular(2);
    }
  }
}

/// 画连线：父子之间平滑贝塞尔曲线（画在气泡下层，缩放由 InteractiveViewer 处理）。
class _LinkPainter extends CustomPainter {
  _LinkPainter({required this.nodes, required this.color});

  final List<nc.MindNode> nodes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final node in nodes) {
      for (final child in node.children) {
        // 父右中点 → 子左中点（名义气泡半宽 110、半高 18）
        final p1 = Offset(node.x + 110, node.y + 18);
        final p2 = Offset(child.x, child.y + 18);
        final path = Path()..moveTo(p1.dx, p1.dy);
        final dx = (p2.dx - p1.dx) / 2;
        path.cubicTo(p1.dx + dx, p1.dy, p2.dx - dx, p2.dy, p2.dx, p2.dy);
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LinkPainter oldDelegate) =>
      oldDelegate.nodes != nodes || oldDelegate.color != color;
}
