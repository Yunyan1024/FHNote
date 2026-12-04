
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/media_block.dart';
import '../widgets/media_toolbar.dart';
import '../platform/local_fs.dart';

/// 复习工具（PRD 5.18）。
enum ReviewTool { pen, laser, eraser, clear }

const List<ReviewTool> kReviewTools = [
  ReviewTool.pen,
  ReviewTool.laser,
  ReviewTool.eraser,
  ReviewTool.clear,
];

String reviewToolKey(ReviewTool t) => t.name;

String reviewToolLabel(ReviewTool t) {
  switch (t) {
    case ReviewTool.pen:
      return '写字笔';
    case ReviewTool.laser:
      return '激光笔';
    case ReviewTool.eraser:
      return '橡皮';
    case ReviewTool.clear:
      return '清空笔迹';
  }
}

IconData reviewToolIcon(ReviewTool t) {
  switch (t) {
    case ReviewTool.pen:
      return Icons.edit_outlined;
    case ReviewTool.laser:
      return Icons.podcasts_outlined;
    case ReviewTool.eraser:
      return Icons.cleaning_services_outlined;
    case ReviewTool.clear:
      return Icons.layers_clear_outlined;
  }
}

/// 工具摆在顶栏还是二级菜单。
enum ToolSlot { top, menu }

/// 字号范围（PRD 5.18：50%–250%）。
const double kReviewMinScale = 0.5;
const double kReviewMaxScale = 2.5;
const double kReviewScaleStep = 0.1;

/// 100% 时的正文字号。
const double kReviewBaseFontSize = 19;

/// 默认摆放：写字笔 / 激光笔常驻顶栏，橡皮 / 清空放二级菜单。
ToolSlot defaultToolSlot(ReviewTool t) =>
    t == ReviewTool.pen || t == ReviewTool.laser ? ToolSlot.top : ToolSlot.menu;

/// 间隔文案：`30s` / `10m` / `4d` / `1.2y`。
String intervalLabel(Duration d) {
  if (d.inSeconds < 60) return '${d.inSeconds}s';
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h';
  if (d.inDays < 30) return '${d.inDays}d';
  if (d.inDays < 365) return '${(d.inDays / 30).toStringAsFixed(1)}mo';
  return '${(d.inDays / 365).toStringAsFixed(1)}y';
}

/// 抽屉里的笔迹（不保存，翻卡即清空）。
class InkStroke {
  InkStroke(this.points);

  final List<Offset> points;
}

/// 激光轨迹上的一个点：位置 + 落笔时间（帧时间戳，测试可复现）。
class LaserPoint {
  LaserPoint(this.pos, this.t);

  final Offset pos;
  final Duration t;
}

/// 激光轨迹寿命与开始收细的比例（PRD 16.1）。
const Duration kLaserLife = Duration(milliseconds: 2000);
const double kLaserFadeStart = 0.82;

/// 笔宽范围与默认值（PRD 16.2）。
const double kPenMinWidth = 0.5;
const double kPenMaxWidth = 6.0;
const double kPenDefaultWidth = 2.5;
const double kLaserMinWidth = 1.0;
const double kLaserMaxWidth = 8.0;
const double kLaserDefaultWidth = 3.0;

/// 复习页（Anki 风）：卡面去背景、四档常显、三点菜单、笔迹、字号缩放。
class ReviewPage extends StatefulWidget {
  const ReviewPage({
    super.key,
    required this.state,
    required this.deck,
    this.imageAspect,
  });

  final AppState state;
  final String deck;

  /// 测试注入：卡片图片宽高比（跳过异步解码）。
  final double? imageAspect;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage>
    with SingleTickerProviderStateMixin {
  List<nc.CardInfo> _queue = [];
  int _pos = 0;
  int _done = 0;

  /// 字号缩放（0.5–2.5）。
  double _scale = 1.0;

  /// 卡组面包屑开关。
  bool _showBreadcrumb = false;

  /// 「显示下次复习时长」开关。
  bool _showNextInterval = false;

  /// 各工具摆放位置。
  final Map<ReviewTool, ToolSlot> _slots = {};

  /// 当前激活的画笔记工具。
  ReviewTool? _activeTool;

  final List<InkStroke> _strokes = [];

  /// 激光轨迹：每个触点一条（PRD 16.1），多指互不干扰。
  final Map<int, List<LaserPoint>> _laserTrails = {};
  final Set<int> _laserPressing = {};
  Ticker? _laserTicker;

  /// 写字笔 / 激光笔粗细（PRD 16.2），存进复习页偏好。
  double _penWidth = kPenDefaultWidth;
  double _laserWidth = kLaserDefaultWidth;

  /// 激光时钟：由 Ticker 累计推进，事件回调里也能安全取值（测试可复现）。
  Duration _laserClock = Duration.zero;
  Duration _laserBase = Duration.zero;

  /// 写字笔当前手指；多点触控时只认第一根，避免两条笔迹串在一起。
  int? _penPointer;

  /// 遮挡卡是否已揭示答案。
  bool _occlusionRevealed = false;

  /// 媒体宽度比例侧车。
  nc.MediaIndex _mediaIndex = nc.MediaIndex();

  /// 卡片图片宽高比（读不到时用 4:3）。
  double? _imageAspect;

  String? _aspectLoadedFor;

  @override
  void initState() {
    super.initState();
    _buildQueue();
    _loadPrefs();
    _loadMediaIndex();
    _laserTicker = createTicker(_onLaserTick);
  }

  @override
  void dispose() {
    _laserTicker?.dispose();
    super.dispose();
  }

  /// 有轨迹要淡出时让 Ticker 跑，全部消失后停掉（省电）。
  void _ensureLaserTicker() {
    final t = _laserTicker;
    if (t != null && !t.isActive) {
      _laserBase = _laserClock;
      t.start();
    }
  }

  /// 当前激光时钟（随 Ticker 推进）。
  Duration _frameNow() => _laserClock;

  void _onLaserTick(Duration elapsed) {
    _laserClock = _laserBase + elapsed;
    final now = _laserClock;
    var alive = false;
    for (final entry in _laserTrails.entries.toList()) {
      entry.value.removeWhere((p) => now - p.t > kLaserLife);
      if (entry.value.isEmpty) {
        _laserTrails.remove(entry.key);
      } else {
        alive = true;
      }
    }
    if (mounted) setState(() {});
    if (!alive) _laserTicker?.stop();
  }

  void _clearLaserTrails() {
    _laserTrails.clear();
    _laserPressing.clear();
    _laserTicker?.stop();
  }

  // ── 数据 ─────────────────────────────────────
  void _buildQueue() {
    final now = DateTime.now();
    final service = widget.state.cardService;
    final cards = widget.state.cardIndex.cards.where(
      (c) => c.deck == widget.deck,
    );
    _queue = [
      for (final c in cards)
        if (service == null || service.isDue(c, now: now)) c,
    ];
    _pos = 0;
    _done = 0;
  }

  nc.CardInfo? get _current => _pos < _queue.length ? _queue[_pos] : null;

  Future<void> _loadPrefs() async {
    final prefs = await widget.state.readPrefs();
    if (!mounted) return;
    setState(() {
      _scale = ((prefs['reviewFontScale'] as num?)?.toDouble() ?? 1.0).clamp(
        kReviewMinScale,
        kReviewMaxScale,
      );
      _showBreadcrumb = prefs['reviewShowBreadcrumb'] == true;
      _showNextInterval = prefs['reviewShowNextInterval'] == true;
      _penWidth = ((prefs['reviewPenWidth'] as num?)?.toDouble() ??
              kPenDefaultWidth)
          .clamp(kPenMinWidth, kPenMaxWidth);
      _laserWidth = ((prefs['reviewLaserWidth'] as num?)?.toDouble() ??
              kLaserDefaultWidth)
          .clamp(kLaserMinWidth, kLaserMaxWidth);
      final raw = prefs['reviewToolSlots'];
      if (raw is Map) {
        for (final t in kReviewTools) {
          final v = raw[reviewToolKey(t)];
          if (v == 'top') _slots[t] = ToolSlot.top;
          if (v == 'menu') _slots[t] = ToolSlot.menu;
        }
      }
    });
  }

  Future<void> _savePrefs() async {
    final prefs = await widget.state.readPrefs();
    prefs['reviewFontScale'] = _scale;
    prefs['reviewShowBreadcrumb'] = _showBreadcrumb;
    prefs['reviewShowNextInterval'] = _showNextInterval;
    prefs['reviewPenWidth'] = _penWidth;
    prefs['reviewLaserWidth'] = _laserWidth;
    prefs['reviewToolSlots'] = {
      for (final e in _slots.entries) reviewToolKey(e.key): e.value.name,
    };
    await widget.state.writePrefs(prefs);
  }

  Future<void> _loadMediaIndex() async {
    final index = await widget.state.readMediaIndex();
    if (!mounted) return;
    setState(() => _mediaIndex = index);
  }

  ToolSlot _slotOf(ReviewTool t) => _slots[t] ?? defaultToolSlot(t);

  /// 顶栏常驻工具（最多 2 个，PRD 5.18）。
  List<ReviewTool> get _topTools =>
      kReviewTools.where((t) => _slotOf(t) == ToolSlot.top).toList();

  // ── 复习 ─────────────────────────────────────
  Future<void> _rate(nc.Rating rating) async {
    final c = _current;
    if (c == null) return;
    widget.state.cardService!.review(c.id, rating);
    await widget.state.persistCards();
    if (!mounted) return;
    setState(() {
      _done++;
      _pos++;
      _resetCardArtifacts();
    });
  }

  /// 翻卡清空：笔迹、激光点、遮挡揭示状态（PRD 5.18）。
  void _resetCardArtifacts() {
    _strokes.clear();
    _clearLaserTrails();
    _occlusionRevealed = false;
    _activeTool = null;
  }

  /// 把当前卡从队列里拿掉（暂停 / 搁置 / 删除后）。
  void _dropCurrent() {
    setState(() {
      if (_pos < _queue.length) _queue.removeAt(_pos);
      _resetCardArtifacts();
    });
  }

  // ── 卡片内容 ─────────────────────────────────
  /// 正面文字（挖空卡把 `==x==` 变成 `____`）。
  String _frontText(nc.CardInfo c) {
    final a = c.anchor ?? '';
    if (a.isEmpty) return c.source;
    if (c.type == nc.CardType.cloze) {
      return a.replaceAll(RegExp(r'==(.+?)=='), '____');
    }
    final parts = nc.splitBasicAnchor(a);
    final front = parts.front.isEmpty ? a : parts.front;
    return front.replaceAll('==', '');
  }

  /// 背面文字（答案）。
  String _backText(nc.CardInfo c) {
    final a = c.anchor ?? '';
    if (a.isEmpty) return '';
    if (c.type == nc.CardType.cloze) return a.replaceAll('==', '');
    final parts = nc.splitBasicAnchor(a);
    if (parts.back.isNotEmpty) return parts.back;
    // 没有 `|||` 的话整段就是答案
    return a.replaceAll('==', '');
  }

  /// 面包屑：卡组名按 / 或 › 拆开，用 › 连接。
  String breadcrumbOf(String deck) {
    final parts = deck
        .split(RegExp(r'[/›>]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return parts.isEmpty ? deck : parts.join(' › ');
  }

  /// 把一段文字按 `![](...)` 拆成文字块与媒体块。
  List<Widget> _richBlock(
    String text,
    NoteColors colors, {
    Color? color,
    required String keyPrefix,
  }) {
    final out = <Widget>[];
    final media = RegExp(r'!\[[^\]]*\]\(([^)]+)\)');
    final style = _textStyle(colors, color: color);
    var index = 0;
    var i = 0;
    for (final m in media.allMatches(text)) {
      if (m.start > index) {
        final chunk = text.substring(index, m.start).trim();
        if (chunk.isNotEmpty) {
          out.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(chunk, key: Key('$keyPrefix-text-$i'), style: style),
            ),
          );
          i++;
        }
      }
      final url = m.group(1)!.trim();
      out.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _cardMedia(url, colors),
        ),
      );
      index = m.end;
    }
    final rest = text.substring(index).trim();
    if (rest.isNotEmpty) {
      out.add(Text(rest, key: Key('$keyPrefix-text-$i'), style: style));
    }
    if (out.isEmpty) {
      out.add(Text(text, key: Key('$keyPrefix-text-0'), style: style));
    }
    return out;
  }

  TextStyle _textStyle(NoteColors colors, {Color? color}) => TextStyle(
    fontSize: kReviewBaseFontSize * _scale,
    height: 1.55,
    color: color ?? colors.text,
  );

  /// 卡片里的图片 / 视频：长按调宽度，无右上角缩放手柄（PRD 5.18）。
  Widget _cardMedia(String url, NoteColors colors) {
    if (url.isEmpty) return const SizedBox.shrink();
    return MediaBlock(
      key: Key('card-media-$url'),
      url: url,
      absPath: widget.state.absPathFor(url),
      isVideo: nc.isVideoPath(url),
      widthFactor: _mediaIndex.widthOf(url),
      showResizeHandle: false,
      onLongPressStart: (pos) => _pickMediaWidth(url, pos, colors),
      onWidthChanged: (f) => setState(() => _mediaIndex.setWidth(url, f)),
      onWidthChangeEnd: () => widget.state.writeMediaIndex(_mediaIndex),
    );
  }

  Future<void> _pickMediaWidth(
    String url,
    Offset position,
    NoteColors colors,
  ) async {
    final overlay = Overlay.of(context).context.findRenderObject();
    final size = overlay is RenderBox
        ? overlay.size
        : MediaQuery.of(context).size;
    final rect = RelativeRect.fromRect(
      Rect.fromCenter(center: position, width: 1, height: 1),
      Offset.zero & size,
    );
    final picked = await showMenu<double>(
      context: context,
      position: rect,
      color: colors.elev,
      items: [
        for (final w in kMediaWidthPresets)
          PopupMenuItem<double>(
            value: w,
            child: Text('宽度 ${widthPresetLabel(w)}'),
          ),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() => _mediaIndex.setWidth(url, picked));
    await widget.state.writeMediaIndex(_mediaIndex);
  }

  // ── 页面 ─────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    final c = _current;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(colors),
            Expanded(
              child: c == null
                  ? _doneView(colors)
                  : Stack(
                      children: [
                        Positioned.fill(child: _cardArea(colors, c)),
                        ..._inkLayers(colors),
                      ],
                    ),
            ),
            if (c != null) ...[
              _fontBar(colors),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                child: _ratingBar(colors, c),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _topBar(NoteColors colors) {
    final topTools = _topTools;
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          IconButton(
            key: const Key('review-close'),
            icon: Icon(Icons.close, color: colors.text2),
            tooltip: '退出复习',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const Spacer(),
          for (final t in topTools)
            IconButton(
              key: Key('tool-${reviewToolKey(t)}'),
              icon: Icon(
                reviewToolIcon(t),
                size: 20,
                color: _activeTool == t ? colors.accent : colors.text2,
              ),
              tooltip: reviewToolLabel(t),
              onPressed: () => _activateTool(t),
            ),
          PopupMenuButton<String>(
            key: const Key('review-menu'),
            tooltip: '更多',
            icon: Icon(Icons.more_vert, color: colors.text2),
            color: colors.elev,
            onSelected: _onMenu,
            itemBuilder: (ctx) => _menuItems(colors),
          ),
          if (_queue.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                '${_pos + 1}/${_queue.length}',
                style: TextStyle(fontSize: 12, color: colors.text3),
              ),
            ),
        ],
      ),
    );
  }

  List<PopupMenuEntry<String>> _menuItems(NoteColors colors) {
    return [
      _menuGroup('工具', colors),
      for (final t in kReviewTools)
        if (_slotOf(t) == ToolSlot.menu)
          PopupMenuItem<String>(
            key: Key('menu-tool-${reviewToolKey(t)}'),
            value: 'tool:${reviewToolKey(t)}',
            child: Row(
              children: [
                Icon(reviewToolIcon(t), size: 18, color: colors.text2),
                const SizedBox(width: 10),
                Text(reviewToolLabel(t)),
              ],
            ),
          ),
      _menuItem(
        'width:pen',
        '写字笔粗细 ${_fmtWidth(_penWidth)}',
        Icons.line_weight,
        colors,
      ),
      _menuItem(
        'width:laser',
        '激光笔粗细 ${_fmtWidth(_laserWidth)}',
        Icons.line_weight,
        colors,
      ),
      _menuGroup('卡片', colors),
      _menuItem('card:moveDeck', '移动卡组', Icons.drive_file_move_outline, colors),
      _menuItem('card:editContent', '编辑卡片内容', Icons.edit_note, colors),
      _menuItem('card:editTags', '编辑标签', Icons.sell_outlined, colors),
      _menuItem('card:mark', '标记笔记', Icons.flag_outlined, colors),
      _menuItem('card:flag', '添加旗帜', Icons.outlined_flag, colors),
      _menuItem('card:bury', '搁置卡片', Icons.snooze_outlined, colors),
      _menuItem(
        'card:suspend',
        '暂停卡片',
        Icons.pause_circle_outline,
        colors,
      ),
      _menuItem(
        'card:delete',
        '删除笔记',
        Icons.delete_outline,
        colors,
        danger: true,
      ),
      _menuGroup('显示', colors),
      PopupMenuItem<String>(
        key: const Key('menu-toggle-breadcrumb'),
        value: 'toggle:breadcrumb',
        child: Row(
          children: [
            Text('卡组面包屑'),
            const Spacer(),
            if (_showBreadcrumb)
              Icon(Icons.check, size: 16, color: colors.accent),
          ],
        ),
      ),
      PopupMenuItem<String>(
        key: const Key('menu-toggle-interval'),
        value: 'toggle:interval',
        child: Row(
          children: [
            Text('显示下次复习时长'),
            const Spacer(),
            if (_showNextInterval)
              Icon(Icons.check, size: 16, color: colors.accent),
          ],
        ),
      ),
      _menuGroup('设置', colors),
      PopupMenuItem<String>(
        key: const Key('menu-tools-layout'),
        value: 'tools:layout',
        child: Row(
          children: [
            Icon(Icons.tune, size: 18, color: colors.text2),
            const SizedBox(width: 10),
            Text('自定义工具栏'),
          ],
        ),
      ),
    ];
  }

  String _fmtWidth(double v) => v.toStringAsFixed(1);

  PopupMenuEntry<String> _menuGroup(String title, NoteColors colors) {
    return PopupMenuItem<String>(
      enabled: false,
      height: 30,
      child: Text(
        title,
        style: TextStyle(fontSize: 12, color: colors.text3),
      ),
    );
  }

  /// 笔宽弹层：滑杆实时生效，完成后写入偏好（PRD 16.2）。
  Future<void> _showWidthSheet({required bool pen}) async {
    var value = pen ? _penWidth : _laserWidth;
    final min = pen ? kPenMinWidth : kLaserMinWidth;
    final max = pen ? kPenMaxWidth : kLaserMaxWidth;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pen ? '写字笔粗细' : '激光笔粗细',
                  key: const Key('width-sheet-title'),
                  style: const TextStyle(fontSize: 16),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Slider(
                        key: const Key('width-slider'),
                        value: value,
                        min: min,
                        max: max,
                        divisions: ((max - min) / 0.5).round(),
                        onChanged: (v) {
                          setSheet(() => value = v);
                          setState(() {
                            if (pen) {
                              _penWidth = v;
                            } else {
                              _laserWidth = v;
                            }
                          });
                        },
                      ),
                    ),
                    Text(
                      _fmtWidth(value),
                      key: const Key('width-value'),
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    key: const Key('width-done'),
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('完成'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await _savePrefs();
  }

  PopupMenuItem<String> _menuItem(
    String value,
    String label,
    IconData icon,
    NoteColors colors, {
    bool danger = false,
  }) {
    return PopupMenuItem<String>(
      key: Key('menu-$value'),
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: danger ? colors.bad : colors.text2),
          const SizedBox(width: 10),
          Text(
            label,
            style: danger ? TextStyle(color: colors.bad) : null,
          ),
        ],
      ),
    );
  }

  Widget _cardArea(NoteColors colors, nc.CardInfo c) {
    final children = <Widget>[];
    if (_showBreadcrumb) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            breadcrumbOf(c.deck),
            key: const Key('deck-breadcrumb'),
            style: TextStyle(fontSize: 12, color: colors.text3),
          ),
        ),
      );
    }

    final isOcclusion =
        c.type == nc.CardType.occlusion && (c.image ?? '').isNotEmpty;
    if (isOcclusion) {
      children.add(_occlusionBody(colors, c));
    } else {
      children.add(
        Text(
          c.source,
          key: const Key('review-source'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 12, color: colors.text3),
        ),
      );
      children.add(const SizedBox(height: 18));
      children.add(
        Column(
          key: const Key('review-front'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: _richBlock(_frontText(c), colors, keyPrefix: 'front'),
        ),
      );
      final back = _backText(c);
      if (back.trim().isNotEmpty) {
        children.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Divider(height: 1, color: colors.border),
          ),
        );
        children.add(
          Column(
            key: const Key('review-back'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: _richBlock(
              back,
              colors,
              color: colors.accent2,
              keyPrefix: 'back',
            ),
          ),
        );
      }
    }

    return SingleChildScrollView(
      key: const Key('review-body'),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _occlusionBody(NoteColors colors, nc.CardInfo c) {
    final url = c.image!;
    _ensureAspect(url);
    final boxes = c.occlusion == null ? const <nc.Occlusion>[] : [c.occlusion!];
    final aspect = _imageAspect ?? 4 / 3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          key: const Key('occlusion-image'),
          onTap: () => setState(() => _occlusionRevealed = true),
          child: AspectRatio(
            aspectRatio: aspect,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final w = constraints.maxWidth;
                final h = constraints.maxHeight;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    localImage(
                      widget.state.absPathFor(url),
                      fit: BoxFit.fill,
                      errorBuilder: (context, error, stack) => Container(
                        color: colors.elev,
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.broken_image_outlined,
                          color: colors.text3,
                        ),
                      ),
                    ),
                    if (!_occlusionRevealed)
                      for (var i = 0; i < boxes.length; i++)
                        Positioned(
                          key: Key('occlusion-mask-$i'),
                          left: boxes[i].x * w,
                          top: boxes[i].y * h,
                          width: boxes[i].w * w,
                          height: boxes[i].h * h,
                          child: Container(
                            decoration: BoxDecoration(
                              color: colors.bg.withValues(alpha: 0.96),
                              border: Border.all(
                                color: colors.accent,
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '?',
                              style: TextStyle(
                                color: colors.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _occlusionRevealed ? '已显示遮挡区域' : '点图片显示答案',
          key: const Key('occlusion-hint'),
          style: TextStyle(
            fontSize: 12.5,
            color: _occlusionRevealed ? colors.good : colors.text3,
          ),
        ),
      ],
    );
  }

  void _ensureAspect(String url) {
    if (_imageAspect != null || _aspectLoadedFor == url) return;
    _aspectLoadedFor = url;
    final injected = widget.imageAspect;
    if (injected != null) {
      _imageAspect = injected;
      return;
    }
    final stream = localImageProvider(widget.state.absPathFor(url))
        .resolve(ImageConfiguration.empty);
    late ImageStreamListener listener;
    listener = ImageStreamListener((info, _) {
      stream.removeListener(listener);
      final w = info.image.width;
      final h = info.image.height;
      if (!mounted || w <= 0 || h <= 0) return;
      setState(() => _imageAspect = w / h);
    }, onError: (error, stack) => stream.removeListener(listener));
    stream.addListener(listener);
  }

  // ── 底层：字号 / 评分 ────────────────────────
  Widget _fontBar(NoteColors colors) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: colors.elev.withValues(alpha: 0.75),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: const Key('review-font-minus'),
              iconSize: 18,
              tooltip: '字号变小',
              icon: Icon(Icons.remove, color: colors.text2),
              onPressed: () => _changeScale(-kReviewScaleStep),
            ),
            Text(
              '${(_scale * 100).round()}%',
              key: const Key('review-font-scale'),
              style: TextStyle(fontSize: 12, color: colors.text2),
            ),
            IconButton(
              key: const Key('review-font-plus'),
              iconSize: 18,
              tooltip: '字号变大',
              icon: Icon(Icons.add, color: colors.text2),
              onPressed: () => _changeScale(kReviewScaleStep),
            ),
          ],
        ),
      ),
    );
  }

  void _changeScale(double delta) {
    final next = (_scale + delta).clamp(kReviewMinScale, kReviewMaxScale);
    if (next == _scale) return;
    setState(() => _scale = next);
    _savePrefs();
  }

  Widget _ratingBar(NoteColors colors, nc.CardInfo c) {
    final preview = _showNextInterval
        ? widget.state.cardService!.previewIntervals(c.id)
        : const <nc.Rating, Duration>{};
    return Row(
      children: [
        _rateBtn(colors, nc.Rating.again, '重来', colors.bad, preview),
        _rateBtn(colors, nc.Rating.hard, '困难', colors.warn, preview),
        _rateBtn(colors, nc.Rating.good, '良好', colors.good, preview),
        _rateBtn(
          colors,
          nc.Rating.easy,
          '简单',
          const Color(0xFF58A6FF),
          preview,
        ),
      ],
    );
  }

  Widget _rateBtn(
    NoteColors colors,
    nc.Rating rating,
    String label,
    Color color,
    Map<nc.Rating, Duration> preview,
  ) {
    final gap = preview[rating];
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: FilledButton(
          key: Key('rating-${rating.name}'),
          style: FilledButton.styleFrom(
            backgroundColor: color,
            padding: const EdgeInsets.symmetric(vertical: 6),
            minimumSize: const Size(0, 46),
          ),
          onPressed: () => _rate(rating),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: const TextStyle(fontSize: 14)),
              if (gap != null)
                Text(
                  intervalLabel(gap),
                  key: Key('rating-interval-${rating.name}'),
                  style: const TextStyle(fontSize: 10.5, color: Colors.white70),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _doneView(NoteColors colors) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.done_all, size: 56, color: colors.good),
          const SizedBox(height: 16),
          Text(
            '今日复习完成（共 $_done 张）',
            key: const Key('review-done'),
            style: TextStyle(fontSize: 17, color: colors.text),
          ),
          const SizedBox(height: 8),
          Text('到期卡片和新卡都复习完了，明天再来。', style: TextStyle(color: colors.text3)),
        ],
      ),
    );
  }

  // ── 工具 / 笔迹 ─────────────────────────────
  void _activateTool(ReviewTool t) {
    if (t == ReviewTool.clear) {
      setState(() => _strokes.clear());
      return;
    }
    setState(() => _activeTool = _activeTool == t ? null : t);
  }

  List<Widget> _inkLayers(NoteColors colors) {
    final tool = _activeTool;
    return [
      Positioned.fill(
        child: IgnorePointer(
          child: CustomPaint(
            key: const Key('review-ink'),
            painter: ReviewInkPainter(
              strokes: List<InkStroke>.of(_strokes),
              laserTrails: {
                for (final e in _laserTrails.entries)
                  e.key: List<LaserPoint>.of(e.value),
              },
              penColor: colors.accent,
              penWidth: _penWidth,
              laserWidth: _laserWidth,
              now: _frameNow(),
            ),
          ),
        ),
      ),
      if (tool != null)
        Positioned.fill(
          child: Listener(
            key: const Key('review-ink-input'),
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) => _inkStart(e.localPosition, e.pointer),
            onPointerMove: (e) => _inkMove(e.localPosition, e.pointer),
            onPointerUp: (e) => _inkEnd(e.pointer),
            onPointerCancel: (e) => _inkEnd(e.pointer),
          ),
        ),
    ];
  }

  void _inkStart(Offset p, int pointer) {
    switch (_activeTool) {
      case ReviewTool.pen:
        if (_penPointer != null) return;
        _penPointer = pointer;
        setState(() => _strokes.add(InkStroke([p])));
        break;
      case ReviewTool.laser:
        _laserPressing.add(pointer);
        _laserTrails[pointer] = [LaserPoint(p, _frameNow())];
        _ensureLaserTicker();
        setState(() {});
        break;
      case ReviewTool.eraser:
        _eraseAt(p);
        break;
      case ReviewTool.clear:
      case null:
        break;
    }
  }

  void _inkMove(Offset p, int pointer) {
    switch (_activeTool) {
      case ReviewTool.pen:
        if (_penPointer != pointer || _strokes.isEmpty) return;
        setState(() => _strokes.last.points.add(p));
        break;
      case ReviewTool.laser:
        final pts = _laserTrails[pointer];
        if (pts == null) return;
        final last = pts.isEmpty ? null : pts.last.pos;
        if (last != null && (last - p).distance < 1.0) return;
        setState(() => pts.add(LaserPoint(p, _frameNow())));
        _ensureLaserTicker();
        break;
      case ReviewTool.eraser:
        _eraseAt(p);
        break;
      case ReviewTool.clear:
      case null:
        break;
    }
  }

  void _inkEnd(int pointer) {
    _penPointer = null;
    _laserPressing.remove(pointer);
  }

  void _eraseAt(Offset p) {
    const radius = 24.0;
    final removed = _strokes.any(
      (s) => s.points.any((q) => (q - p).distance <= radius),
    );
    if (!removed) return;
    setState(() {
      _strokes.removeWhere(
        (s) => s.points.any((q) => (q - p).distance <= radius),
      );
    });
  }

  // ── 菜单动作 ─────────────────────────────────
  Future<void> _onMenu(String value) async {
    if (value.startsWith('tool:')) {
      final key = value.substring(5);
      final tool = kReviewTools.firstWhere((t) => reviewToolKey(t) == key);
      _activateTool(tool);
      return;
    }
    if (value == 'toggle:breadcrumb') {
      setState(() => _showBreadcrumb = !_showBreadcrumb);
      await _savePrefs();
      return;
    }
    if (value == 'toggle:interval') {
      setState(() => _showNextInterval = !_showNextInterval);
      await _savePrefs();
      return;
    }
    if (value == 'width:pen') {
      await _showWidthSheet(pen: true);
      return;
    }
    if (value == 'width:laser') {
      await _showWidthSheet(pen: false);
      return;
    }
    if (value == 'tools:layout') {
      await _showToolLayout();
      return;
    }

    final c = _current;
    if (c == null) return;
    final service = widget.state.cardService!;

    switch (value) {
      case 'card:moveDeck':
        await _moveDeck(c);
        break;
      case 'card:editContent':
        await _editContent(c);
        break;
      case 'card:editTags':
        await _editTags(c);
        break;
      case 'card:bury':
        service.buryCard(c.id);
        await widget.state.persistCards();
        if (!mounted) return;
        _dropCurrent();
        toast(context, '已搁置，明天再来');
        break;
      case 'card:suspend':
        service.setSuspended(c.id, true);
        await widget.state.persistCards();
        if (!mounted) return;
        _dropCurrent();
        toast(context, '已暂停这张卡');
        break;
      case 'card:delete':
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('删除这张卡？'),
            content: const Text('只删卡片记录，不改笔记正文。'),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('取消'),
              ),
              TextButton(
                key: const Key('confirm-delete-card'),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('删除'),
              ),
            ],
          ),
        );
        if (ok != true || !mounted) return;
        service.deleteCard(c.id);
        await widget.state.persistCards();
        if (!mounted) return;
        _dropCurrent();
        toast(context, '已删除这张卡');
        break;
      case 'card:mark':
      case 'card:flag':
        toast(context, '标记 / 旗帜下一版接入，先记着');
        break;
    }
  }

  Future<void> _moveDeck(nc.CardInfo c) async {
    final decks = widget.state.cardIndex.deckNames();
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('移动到卡组'),
        children: [
          for (final d in decks)
            SimpleDialogOption(
              key: Key('move-deck-$d'),
              onPressed: () => Navigator.of(ctx).pop(d),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(d),
              ),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    widget.state.cardService!.moveToDeck(c.id, picked);
    await widget.state.persistCards();
    if (!mounted) return;
    setState(() {});
    toast(context, '已移动到「$picked」');
  }

  Future<void> _editContent(nc.CardInfo c) async {
    final input = await promptText(
      context,
      title: '编辑卡片内容',
      hint: '正面|||背面',
      initial: c.anchor ?? '',
    );
    if (input == null || !mounted) return;
    widget.state.cardService!.updateAnchor(c.id, input.trim());
    await widget.state.persistCards();
    if (!mounted) return;
    setState(() {});
    toast(context, '已更新卡片内容');
  }

  Future<void> _editTags(nc.CardInfo c) async {
    final input = await promptText(
      context,
      title: '编辑标签',
      hint: '用逗号分隔，如：英语,语法',
      initial: c.tags.join(','),
    );
    if (input == null || !mounted) return;
    final tags = input
        .split(RegExp(r'[,，、]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    widget.state.cardService!.updateTags(c.id, tags);
    await widget.state.persistCards();
    if (!mounted) return;
    setState(() {});
    toast(context, tags.isEmpty ? '已清空标签' : '已更新标签');
  }

  Future<void> _showToolLayout() async {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '自定义工具栏',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              Text(
                '每个工具放顶栏还是二级菜单，顶栏最多 2 个。',
                style: TextStyle(fontSize: 12, color: colors.text3),
              ),
              const SizedBox(height: 12),
              for (final t in kReviewTools)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Icon(reviewToolIcon(t), size: 18, color: colors.text2),
                      const SizedBox(width: 10),
                      Expanded(child: Text(reviewToolLabel(t))),
                      SegmentedButton<ToolSlot>(
                        key: Key('slot-${reviewToolKey(t)}'),
                        segments: const [
                          ButtonSegment(
                            value: ToolSlot.top,
                            label: Text('顶栏', style: TextStyle(fontSize: 12)),
                          ),
                          ButtonSegment(
                            value: ToolSlot.menu,
                            label: Text('二级', style: TextStyle(fontSize: 12)),
                          ),
                        ],
                        selected: {_slotOf(t)},
                        onSelectionChanged: (sel) =>
                            _setSlot(t, sel.first, ctx),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _setSlot(ReviewTool t, ToolSlot slot, BuildContext sheetContext) {
    if (slot == ToolSlot.top) {
      final others = _topTools.where((x) => x != t).length;
      if (others >= 2) {
        toast(context, '顶栏最多 2 个工具，先把别的挪到二级');
        return;
      }
    }
    setState(() => _slots[t] = slot);
    _savePrefs();
    Navigator.of(sheetContext).pop();
  }
}

/// 笔迹画笔：写字笔折线 + 激光轨迹（实心轮廓，靠宽度收细消失）。
class ReviewInkPainter extends CustomPainter {
  ReviewInkPainter({
    required this.strokes,
    required this.laserTrails,
    required this.penColor,
    this.penWidth = kPenDefaultWidth,
    this.laserWidth = kLaserDefaultWidth,
    Duration? now,
  }) : _now = now;

  final List<InkStroke> strokes;

  /// 每个触点一条激光轨迹（PRD 16.1）。
  final Map<int, List<LaserPoint>> laserTrails;
  final Color penColor;
  final double penWidth;
  final double laserWidth;

  /// 允许测试注入固定时间；为空时用当前时间。
  final Duration? _now;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = penColor
      ..strokeWidth = penWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    for (final s in strokes) {
      if (s.points.isEmpty) continue;
      if (s.points.length == 1) {
        canvas.drawCircle(
          s.points.first,
          penWidth / 2,
          Paint()..color = penColor,
        );
        continue;
      }
      final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
      for (final p in s.points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, pen);
    }

    _paintLaser(canvas);
  }

  void _paintLaser(Canvas canvas) {
    if (laserTrails.isEmpty) return;
    final now = _now ?? Duration.zero;
    for (final pts in laserTrails.values) {
      final live = <({Offset pos, double radius})>[];
      for (final lp in pts) {
        final age =
            (now - lp.t).inMilliseconds / kLaserLife.inMilliseconds;
        if (age >= 1) continue;
        var r = laserWidth;
        if (age > kLaserFadeStart) {
          r *= 1 - (age - kLaserFadeStart) / (1 - kLaserFadeStart);
        }
        if (r > 0.3) live.add((pos: lp.pos, radius: r));
      }
      if (live.length < 2) continue;

      final left = <Offset>[];
      final right = <Offset>[];
      for (var i = 0; i < live.length; i++) {
        final prev = live[i == 0 ? 0 : i - 1];
        final next = live[i == live.length - 1 ? i : i + 1];
        var d = next.pos - prev.pos;
        if (d.distance < 0.001) d = const Offset(1, 0);
        final n = Offset(-d.dy, d.dx) / d.distance;
        left.add(live[i].pos + n * live[i].radius);
        right.add(live[i].pos - n * live[i].radius);
      }
      final path = Path()
        ..addPolygon(<Offset>[...left, ...right.reversed], true);

      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFFF4D4D).withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      final solid = Paint()..color = const Color(0xFFFF4D4D);
      canvas.drawPath(path, solid);
      canvas.drawCircle(live.first.pos, live.first.radius, solid);
      canvas.drawCircle(live.last.pos, live.last.radius, solid);
    }
  }

  @override
  bool shouldRepaint(covariant ReviewInkPainter old) => true;
}
