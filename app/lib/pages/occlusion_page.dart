import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';

/// 图片遮挡模板：在图片上拖框，每个框生成一张遮挡卡。
class OcclusionPage extends StatefulWidget {
  const OcclusionPage({
    super.key,
    required this.state,
    required this.imageUrl,
    required this.source,
    this.deck = '默认',
    this.aspectOverride,
  });

  final AppState state;

  /// 图片相对路径（Markdown 里的写法）。
  final String imageUrl;

  /// 来源笔记路径。
  final String source;

  /// 默认卡组。
  final String deck;

  /// 测试注入：图片宽高比（跳过异步解码）。
  final double? aspectOverride;

  @override
  State<OcclusionPage> createState() => _OcclusionPageState();
}

class _OcclusionPageState extends State<OcclusionPage> {
  /// 已框选的遮挡区域（归一化 0–1）。
  final List<nc.Occlusion> _boxes = [];

  /// 正在拖的框（本地像素坐标）。
  Rect? _draft;
  Offset? _dragStart;

  double? _aspect;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _aspect = widget.aspectOverride;
    if (_aspect == null) _loadAspect();
  }

  Future<void> _loadAspect() async {
    try {
      final bytes = await File(widget.state.absPathFor(widget.imageUrl))
          .readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final w = frame.image.width;
      final h = frame.image.height;
      if (!mounted) return;
      setState(() {
        _aspect = (w > 0 && h > 0) ? w / h : 4 / 3;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _aspect = 4 / 3;
        _loadFailed = true;
      });
    }
  }

  void _startDrag(Offset local) {
    setState(() {
      _dragStart = local;
      _draft = Rect.fromPoints(local, local);
    });
  }

  void _updateDrag(Offset local, Size size) {
    final start = _dragStart;
    if (start == null) return;
    final p = Offset(
      local.dx.clamp(0.0, size.width),
      local.dy.clamp(0.0, size.height),
    );
    setState(() => _draft = Rect.fromPoints(start, p));
  }

  void _endDrag(Size size) {
    final draft = _draft;
    setState(() {
      _draft = null;
      _dragStart = null;
    });
    if (draft == null || size.width <= 0 || size.height <= 0) return;
    // 太小的框忽略（防误触）
    if (draft.width < 8 || draft.height < 8) return;
    final box = nc.Occlusion(
      x: draft.left / size.width,
      y: draft.top / size.height,
      w: draft.width / size.width,
      h: draft.height / size.height,
    ).clamped();
    setState(() => _boxes.add(box));
  }

  Future<void> _generate() async {
    if (_boxes.isEmpty) {
      toast(context, '先在图片上拖出至少一个遮挡区域');
      return;
    }
    final deck = await promptText(
      context,
      title: '生成遮挡卡',
      hint: '卡组名称',
      initial: widget.deck,
    );
    if (deck == null || deck.trim().isEmpty || !mounted) return;

    final n = widget.state.addOcclusionCards(
      imageUrl: widget.imageUrl,
      deck: deck.trim(),
      source: widget.source,
      boxes: List.of(_boxes),
    );
    await widget.state.persistCards();
    if (!mounted) return;
    toast(context, '已生成 $n 张遮挡卡到「${deck.trim()}」');
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('图片遮挡'),
        actions: [
          IconButton(
            key: const Key('occlusion-undo'),
            icon: const Icon(Icons.undo),
            tooltip: '撤销上一个框',
            onPressed: _boxes.isEmpty
                ? null
                : () => setState(() => _boxes.removeLast()),
          ),
          IconButton(
            key: const Key('occlusion-clear'),
            icon: const Icon(Icons.delete_outline),
            tooltip: '清空',
            onPressed: _boxes.isEmpty
                ? null
                : () => setState(() => _boxes.clear()),
          ),
          TextButton(
            key: const Key('occlusion-generate'),
            onPressed: _generate,
            child: const Text('生成卡片'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              _boxes.isEmpty
                  ? '在图上拖动框选要遮住的内容，每个框会生成一张卡。'
                  : '已框选 ${_boxes.length} 处，点右上角「生成卡片」。',
              style: TextStyle(fontSize: 12.5, color: colors.text2),
            ),
          ),
          Expanded(
            child: Center(
              child: _aspect == null
                  ? const CircularProgressIndicator()
                  : AspectRatio(
                      aspectRatio: _aspect!,
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final size = Size(
                            constraints.maxWidth,
                            constraints.maxHeight,
                          );
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              if (_loadFailed)
                                Container(
                                  color: colors.elev,
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: colors.text3,
                                  ),
                                )
                              else
                                Image.file(
                                  File(
                                    widget.state.absPathFor(widget.imageUrl),
                                  ),
                                  key: const Key('occlusion-image'),
                                  fit: BoxFit.fill,
                                  errorBuilder: (context, error, stack) =>
                                      Container(
                                        color: colors.elev,
                                        alignment: Alignment.center,
                                        child: Icon(
                                          Icons.broken_image_outlined,
                                          color: colors.text3,
                                        ),
                                      ),
                                ),
                              // 已选遮挡框
                              for (var i = 0; i < _boxes.length; i++)
                                Positioned(
                                  left: _boxes[i].x * size.width,
                                  top: _boxes[i].y * size.height,
                                  width: _boxes[i].w * size.width,
                                  height: _boxes[i].h * size.height,
                                  child: _boxOverlay(colors, index: i + 1),
                                ),
                              if (_draft != null)
                                Positioned.fromRect(
                                  rect: _draft!,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: colors.warn.withValues(
                                        alpha: 0.35,
                                      ),
                                      border: Border.all(
                                        color: colors.warn,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                              // 手势层：用 Listener 直接吃原始指针事件。
                              // 不用 onPan*：拖动框选不需要 18px 的触摸容差，
                              // 手指按下就起框，体验更接近画布。
                              Positioned.fill(
                                child: Listener(
                                  key: const Key('occlusion-canvas'),
                                  behavior: HitTestBehavior.opaque,
                                  onPointerDown: (e) =>
                                      _startDrag(e.localPosition),
                                  onPointerMove: (e) =>
                                      _updateDrag(e.localPosition, size),
                                  onPointerUp: (_) => _endDrag(size),
                                  onPointerCancel: (_) => _endDrag(size),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _boxes.isEmpty ? null : _generate,
                  icon: const Icon(Icons.style_outlined),
                  label: Text(
                    _boxes.isEmpty ? '先框选区域' : '生成 ${_boxes.length} 张遮挡卡',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _boxOverlay(NoteColors colors, {required int index}) {
    return Container(
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.35),
        border: Border.all(color: colors.accent, width: 1.5),
        borderRadius: BorderRadius.circular(2),
      ),
      alignment: Alignment.topLeft,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Text(
          '$index',
          style: const TextStyle(
            fontSize: 10,
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
