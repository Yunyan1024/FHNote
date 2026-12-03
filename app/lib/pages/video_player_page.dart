import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import '../video_engine.dart';

/// 可选倍速（PRD 5.15）。
const List<double> kVideoSpeeds = [0.5, 0.75, 1.0, 1.5, 2.0, 3.0];

/// 倍速文案：`0.5x` / `1x` / `1.5x`。
String speedLabel(double speed) {
  final text = speed.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
  return '${text}x';
}

/// 时长文案：`1:23`。
String formatDuration(Duration d) {
  final total = d.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  final mm = h > 0 ? m.toString().padLeft(2, '0') : m.toString();
  return h > 0
      ? '$h:$mm:${s.toString().padLeft(2, '0')}'
      : '$mm:${s.toString().padLeft(2, '0')}';
}

/// 全屏视频播放器：倍速、进度条（带书签刻度）、书签瀑布流、长按 1 秒 2×。
class VideoPlayerPage extends StatefulWidget {
  const VideoPlayerPage({
    super.key,
    required this.state,
    required this.url,
    this.engine,
  });

  final AppState state;

  /// 视频相对路径（Markdown 里的写法）。
  final String url;

  /// 测试注入：假播放引擎。
  final VideoEngine? engine;

  @override
  State<VideoPlayerPage> createState() => _VideoPlayerPageState();
}

class _VideoPlayerPageState extends State<VideoPlayerPage> {
  late final VideoEngine _engine =
      widget.engine ?? FileVideoEngine(widget.state.absPathFor(widget.url));

  nc.BookmarkIndex _bookmarks = nc.BookmarkIndex();

  /// 用户选定的倍速（长按 2× 结束后恢复它）。
  double _speed = 1.0;

  /// 是否正按住 2×。
  bool _holding2x = false;

  /// 控制条是否可见。
  bool _controlsVisible = true;

  /// 书签面板是否展开。
  bool _bookmarksOpen = false;

  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _engine.addListener(_onEngineChange);
    _boot();
  }

  Future<void> _boot() async {
    _bookmarks = await widget.state.readBookmarkIndex();
    try {
      await _engine.initialize();
    } catch (_) {
      // 错误会体现在 engine.value.error 上
    }
    if (!mounted) return;
    setState(() => _loaded = true);
  }

  void _onEngineChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _engine.removeListener(_onEngineChange);
    if (widget.engine == null) _engine.close();
    super.dispose();
  }

  Future<void> _persistBookmarks() =>
      widget.state.writeBookmarkIndex(_bookmarks);

  // ── 播放控制 ─────────────────────────────────
  Future<void> _togglePlay() async {
    if (_engine.value.isPlaying) {
      await _engine.pause();
    } else {
      await _engine.play();
    }
  }

  Future<void> _seekTo(Duration position) async {
    var target = position;
    if (target.isNegative) target = Duration.zero;
    final total = _engine.value.duration;
    if (total > Duration.zero && target > total) target = total;
    await _engine.seekTo(target);
  }

  Future<void> _seekFraction(double fraction) {
    final total = _engine.value.duration;
    final ms = (total.inMilliseconds * fraction.clamp(0.0, 1.0)).round();
    return _seekTo(Duration(milliseconds: ms));
  }

  /// 长按 1 秒 → 2×；松手恢复用户倍速。
  void _startHold2x() {
    if (_holding2x) return;
    _holding2x = true;
    _engine.setPlaybackSpeed(2.0);
    setState(() {});
  }

  void _endHold2x() {
    if (!_holding2x) return;
    _holding2x = false;
    _engine.setPlaybackSpeed(_speed);
    setState(() {});
  }

  Future<void> _pickSpeed() async {
    final colors = _colors(context);
    final picked = await showModalBottomSheet<double>(
      context: context,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '播放速度',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              for (final s in kVideoSpeeds)
                ListTile(
                  leading: Icon(
                    Icons.speed,
                    color: (s - _speed).abs() < 0.01
                        ? colors.accent
                        : colors.text3,
                  ),
                  title: Text(speedLabel(s)),
                  trailing: (s - _speed).abs() < 0.01
                      ? Icon(Icons.check, color: colors.accent)
                      : null,
                  onTap: () => Navigator.of(ctx).pop(s),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _speed = picked);
    await _engine.setPlaybackSpeed(picked);
  }

  // ── 书签 ─────────────────────────────────────
  Future<void> _addBookmark() async {
    final existing = _bookmarks.forUrl(widget.url);
    var name = '书签 ${existing.length + 1}';
    final input = await promptText(
      context,
      title: '添加书签',
      hint: '书签名字',
      initial: name,
    );
    if (input == null) return; // 取消
    if (input.trim().isNotEmpty) name = input.trim();
    _bookmarks.add(
      widget.url,
      nc.VideoBookmark(time: _engine.value.position, name: name),
    );
    await _persistBookmarks();
    if (!mounted) return;
    setState(() {});
    toast(context, '已添加书签「$name」');
  }

  Future<void> _renameBookmark(int index) async {
    final list = _bookmarks.forUrl(widget.url);
    if (index < 0 || index >= list.length) return;
    final input = await promptText(
      context,
      title: '重命名书签',
      hint: '书签名字',
      initial: list[index].name,
    );
    if (input == null || input.trim().isEmpty || !mounted) return;
    _bookmarks.rename(widget.url, index, input.trim());
    await _persistBookmarks();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _deleteBookmark(int index) async {
    _bookmarks.removeAt(widget.url, index);
    await _persistBookmarks();
    if (!mounted) return;
    setState(() {});
  }

  NoteColors _colors(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? NoteTheme.darkColors
      : NoteTheme.lightColors;

  @override
  Widget build(BuildContext context) {
    final colors = _colors(context);
    final value = _engine.value;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(colors),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    flex: _bookmarksOpen ? 58 : 100,
                    child: _videoArea(colors, value),
                  ),
                  if (_bookmarksOpen)
                    Expanded(flex: 42, child: _bookmarkPanel(colors)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar(NoteColors colors) {
    return SizedBox(
      height: 48,
      child: Row(
        children: [
          IconButton(
            key: const Key('video-back'),
            icon: const Icon(Icons.close, color: Colors.white),
            tooltip: '关闭',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: Text(
              widget.url.split('/').last,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ),
          if (_holding2x)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Text(
                '2x',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _videoArea(NoteColors colors, VideoProgress value) {
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!_loaded)
          const Center(child: CircularProgressIndicator(color: Colors.white54))
        else if (value.error != null)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                value.error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70),
              ),
            ),
          )
        else
          Center(child: _engine.buildView()),

        // 手势层：点画面切换控制条，长按 1 秒 2×
        Positioned.fill(
          child: RawGestureDetector(
            key: const Key('video-surface'),
            behavior: HitTestBehavior.opaque,
            gestures: <Type, GestureRecognizerFactory>{
              TapGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                    () => TapGestureRecognizer(),
                    (instance) => instance.onTap = () {
                      setState(() => _controlsVisible = !_controlsVisible);
                    },
                  ),
              LongPressGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    LongPressGestureRecognizer
                  >(
                    () => LongPressGestureRecognizer(
                      duration: const Duration(seconds: 1),
                    ),
                    (instance) {
                      instance.onLongPressStart = (_) => _startHold2x();
                      instance.onLongPressEnd = (_) => _endHold2x();
                      instance.onLongPressCancel = _endHold2x;
                    },
                  ),
            },
          ),
        ),

        // 控制条（在显示时才接收点击）
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: AnimatedOpacity(
            opacity: _controlsVisible ? 1 : 0,
            duration: const Duration(milliseconds: 180),
            child: IgnorePointer(
              ignoring: !_controlsVisible,
              child: _controls(colors, value),
            ),
          ),
        ),
      ],
    );
  }

  Widget _controls(NoteColors colors, VideoProgress value) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Color(0xCC000000)],
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _progressBar(colors, value),
          Row(
            children: [
              IconButton(
                key: const Key('video-play'),
                icon: Icon(
                  value.isPlaying ? Icons.pause : Icons.play_arrow,
                  color: Colors.white,
                ),
                tooltip: value.isPlaying ? '暂停' : '播放',
                onPressed: _togglePlay,
              ),
              Text(
                '${formatDuration(value.position)} / ${formatDuration(value.duration)}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const Spacer(),
              IconButton(
                key: const Key('video-bookmark'),
                icon: Icon(
                  _bookmarksOpen ? Icons.bookmark : Icons.bookmark_border,
                  color: Colors.white,
                ),
                tooltip: '书签',
                onPressed: () =>
                    setState(() => _bookmarksOpen = !_bookmarksOpen),
              ),
              TextButton(
                key: const Key('video-speed'),
                onPressed: _pickSpeed,
                child: Text(
                  speedLabel(_holding2x ? 2.0 : _speed),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _progressBar(NoteColors colors, VideoProgress value) {
    final marks = [
      for (final b in _bookmarks.forUrl(widget.url))
        if (value.duration.inMilliseconds > 0)
          b.time.inMilliseconds / value.duration.inMilliseconds,
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        void seek(double dx) {
          if (width <= 0) return;
          _seekFraction(dx / width);
        }

        return GestureDetector(
          key: const Key('video-progress'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => seek(d.localPosition.dx),
          onHorizontalDragUpdate: (d) => seek(d.localPosition.dx),
          child: SizedBox(
            height: 26,
            width: double.infinity,
            child: CustomPaint(
              painter: _ProgressPainter(
                fraction: value.fraction,
                marks: marks,
                accent: colors.accent2,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _bookmarkPanel(NoteColors colors) {
    final list = _bookmarks.forUrl(widget.url);
    // Material 而不是带背景色的 Container：书签列表用 ListTile，水波纹要画在 Material 上。
    return Material(
      color: const Color(0xFF141414),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
            child: Row(
              children: [
                const Text(
                  '书签',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                IconButton(
                  key: const Key('bookmark-add'),
                  icon: const Icon(Icons.add, color: Colors.white70, size: 20),
                  tooltip: '在当前时间加书签',
                  onPressed: _addBookmark,
                ),
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        '还没有书签。\n播到重点位置点 ＋ 添加。',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white38, fontSize: 12),
                      ),
                    ),
                  )
                : ListView.builder(
                    key: const Key('bookmark-list'),
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final b = list[i];
                      return ListTile(
                        dense: true,
                        key: Key('bookmark-item-$i'),
                        leading: Text(
                          b.label,
                          style: TextStyle(color: colors.accent2, fontSize: 12),
                        ),
                        title: Text(
                          b.name.isEmpty ? '未命名' : b.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                        onTap: () => _seekTo(b.time),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              key: Key('bookmark-rename-$i'),
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 16,
                                color: Colors.white54,
                              ),
                              tooltip: '重命名',
                              onPressed: () => _renameBookmark(i),
                            ),
                            IconButton(
                              key: Key('bookmark-delete-$i'),
                              icon: const Icon(
                                Icons.close,
                                size: 16,
                                color: Colors.white54,
                              ),
                              tooltip: '删除',
                              onPressed: () => _deleteBookmark(i),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// 进度条画笔：底色 + 已播放 + 手柄 + 书签刻度。
class _ProgressPainter extends CustomPainter {
  _ProgressPainter({
    required this.fraction,
    required this.marks,
    required this.accent,
  });

  final double fraction;
  final List<double> marks;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final cy = size.height / 2;
    final bg = Paint()
      ..color = Colors.white24
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final fg = Paint()
      ..color = accent
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(Offset(0, cy), Offset(size.width, cy), bg);
    final played = (size.width * fraction).clamp(0.0, size.width);
    canvas.drawLine(Offset(0, cy), Offset(played, cy), fg);

    final markPaint = Paint()..color = Colors.white70;
    for (final m in marks) {
      final x = (size.width * m).clamp(0.0, size.width);
      canvas.drawRect(Rect.fromLTWH(x - 1, cy - 7, 2, 14), markPaint);
    }

    canvas.drawCircle(Offset(played, cy), 6, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _ProgressPainter old) =>
      old.fraction != fraction ||
      old.accent != accent ||
      old.marks.length != marks.length;
}
