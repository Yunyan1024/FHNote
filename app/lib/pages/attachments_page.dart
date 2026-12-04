
import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import '../platform/local_fs.dart';

/// 附件管理（PRD 5.19）：看占用、查引用、压缩图片、清理无引用。
class AttachmentsPage extends StatefulWidget {
  const AttachmentsPage({super.key, required this.state});

  final AppState state;

  @override
  State<AttachmentsPage> createState() => _AttachmentsPageState();
}

class _AttachmentsPageState extends State<AttachmentsPage> {
  List<nc.AttachmentStat> _stats = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final stats = await widget.state.scanAttachments();
    if (!mounted) return;
    setState(() {
      _stats = stats;
      _loading = false;
    });
  }

  int get _totalSize => nc.totalAttachmentSize(_stats);

  List<nc.AttachmentStat> get _orphans => nc.orphanAttachments(_stats);

  Future<void> _cleanOrphans() async {
    final orphans = _orphans;
    if (orphans.isEmpty) {
      toast(context, '没有无引用的附件');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('清理 ${orphans.length} 个无引用附件？'),
        content: Text(
          '共 ${nc.formatBytes(orphans.fold<int>(0, (a, b) => a + b.size))}，'
          '删了就找不回来。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            key: const Key('confirm-clean'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('清理'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    var removed = 0;
    for (final s in orphans) {
      if (await widget.state.deleteAttachment(s.rel)) removed++;
    }
    await _reload();
    if (!mounted) return;
    toast(context, '已清理 $removed 个附件');
  }

  Future<void> _delete(nc.AttachmentStat stat) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('删除 ${stat.name}？'),
        content: Text(
          stat.orphan
              ? '没有笔记引用它。'
              : '还有 ${stat.referenceCount} 篇笔记在用它，删掉后图片会显示不出来。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            key: const Key('confirm-delete-attachment'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.state.deleteAttachment(stat.rel);
    await _reload();
    if (!mounted) return;
    toast(context, '已删除 ${stat.name}');
  }

  Future<void> _compress(nc.AttachmentStat stat) async {
    if (!nc.isCompressibleImage(stat.rel)) {
      toast(context, '视频压缩需要系统硬编码，第二版再做');
      return;
    }
    final ok = await widget.state.compressAttachment(stat.rel);
    await _reload();
    if (!mounted) return;
    toast(context, ok ? '已压缩 ${stat.name}' : '这张图压不动（已经很小了）');
  }

  Future<void> _showReferences(nc.AttachmentStat stat) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(stat.name),
        content: stat.orphan
            ? const Text('没有笔记引用这个附件。')
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('被这些笔记引用：'),
                  const SizedBox(height: 8),
                  for (final note in stat.referencedBy)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '· $note',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                ],
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('附件管理'),
        actions: [
          IconButton(
            key: const Key('att-refresh'),
            icon: const Icon(Icons.refresh),
            tooltip: '刷新',
            onPressed: _reload,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _summaryCard(colors),
                const SizedBox(height: 12),
                if (_stats.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 40),
                    child: Center(
                      child: Text(
                        '还没有附件。\n在笔记里插入图片后，这里能看到占用和引用。',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.text3, fontSize: 13),
                      ),
                    ),
                  )
                else
                  for (final stat in _stats) _statTile(colors, stat),
              ],
            ),
    );
  }

  Widget _summaryCard(NoteColors colors) {
    Widget metric(String label, String value, String keyName, Color color) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              key: Key(keyName),
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11.5, color: colors.text3)),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.elev,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              metric('附件数', '${_stats.length}', 'att-total', colors.text),
              metric('占用', nc.formatBytes(_totalSize), 'att-size', colors.text),
              metric(
                '无引用',
                '${_orphans.length}',
                'att-orphans',
                _orphans.isEmpty ? colors.good : colors.warn,
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('att-clean'),
              onPressed: _orphans.isEmpty ? null : _cleanOrphans,
              icon: const Icon(Icons.cleaning_services_outlined, size: 18),
              label: Text(
                _orphans.isEmpty ? '没有可清理的附件' : '清理 ${_orphans.length} 个无引用附件',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statTile(NoteColors colors, nc.AttachmentStat stat) {
    final isImage = nc.isImagePath(stat.rel);
    final isVideo = nc.isVideoPath(stat.rel);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.elev,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: isImage
                      ? localImage(
                          widget.state.absPathFor(stat.rel),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stack) => Container(
                            color: colors.bg,
                            child: Icon(
                              Icons.broken_image_outlined,
                              size: 18,
                              color: colors.text3,
                            ),
                          ),
                        )
                      : Container(
                          color: colors.bg,
                          child: Icon(
                            isVideo
                                ? Icons.movie_outlined
                                : Icons.insert_drive_file_outlined,
                            size: 18,
                            color: colors.text3,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      stat.name,
                      key: Key('att-name-${stat.rel}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, color: colors.text),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${nc.formatBytes(stat.size)} · '
                      '${stat.orphan ? '无引用' : '被 ${stat.referenceCount} 篇笔记引用'}',
                      key: Key('att-meta-${stat.rel}'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: stat.orphan ? colors.warn : colors.text3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              TextButton(
                key: Key('att-refs-${stat.rel}'),
                onPressed: () => _showReferences(stat),
                child: const Text('查引用', style: TextStyle(fontSize: 12.5)),
              ),
              TextButton(
                key: Key('att-compress-${stat.rel}'),
                onPressed: () => _compress(stat),
                child: Text(
                  isVideo ? '压缩（第二版）' : '压缩',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
              TextButton(
                key: Key('att-delete-${stat.rel}'),
                onPressed: () => _delete(stat),
                child: Text(
                  '删除',
                  style: TextStyle(fontSize: 12.5, color: colors.bad),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
