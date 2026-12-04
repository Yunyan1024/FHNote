import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import 'media_block.dart';

/// Markdown 预览渲染：把解析出的块画成 Widget（只读）。
///
/// 支持：标题 / 段落 / 列表 / 待办 / 引用 / 代码 / 分割线 / 图片 / 视频封面。
/// 媒体块用 [MediaBlock]，可长按呼出工具栏、拖角缩放；[sortMode] 打开时
/// 变成可拖动排序的列表，用于「在当前文档移动位置」。
class EditorPreview extends StatelessWidget {
  const EditorPreview({
    super.key,
    required this.state,
    required this.markdown,
    this.onOpenVideo,
    this.onMediaLongPress,
    this.onMediaWidthChanged,
    this.onMediaWidthChangeEnd,
    this.mediaWidths = const {},
    this.liveVideos = const {},
    this.showResizeHandle = true,
    this.sortMode = false,
    this.onBlocksReordered,
    this.editingIndex,
    this.editingController,
    this.onBlockTap,
    this.onEditDone,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 8),
  });

  final AppState state;

  /// 原始 Markdown 正文。
  final String markdown;

  /// 点视频封面（全屏播放器）。
  final void Function(String url)? onOpenVideo;

  /// 长按媒体块（呼出媒体工具栏），带屏幕坐标。
  final void Function(String url, Offset globalPosition)? onMediaLongPress;

  /// 拖角缩放中的实时宽度回调。
  final void Function(String url, double factor)? onMediaWidthChanged;

  /// 拖角缩放结束（用于落盘）。
  final VoidCallback? onMediaWidthChangeEnd;

  /// 媒体宽度比例（url → 0.1–1.0）。
  final Map<String, double> mediaWidths;

  /// Live 图配对视频（图片 url → 视频 url）。
  final Map<String, String> liveVideos;

  /// 是否显示右上角缩放角标。
  final bool showResizeHandle;

  /// 排序模式（拖动重排块）。
  final bool sortMode;

  /// 排序完成后回调新顺序的源码块。
  final ValueChanged<List<String>>? onBlocksReordered;

  /// 正在就地编辑的块下标（v1.4：预览里点一段改一段）。
  final int? editingIndex;

  /// 就地编辑用的输入框控制器（由编辑页持有，内容为块的源码）。
  final TextEditingController? editingController;

  /// 点了某个块（进入就地编辑或切换编辑目标）。
  final ValueChanged<int>? onBlockTap;

  /// 就地编辑「完成」/输入框提交。
  final VoidCallback? onEditDone;

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    final parsed = nc.parseMarkdown(markdown);

    if (parsed.blocks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            '这篇笔记还是空的。\n回到编辑模式写点东西吧。',
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.text3, height: 1.6),
          ),
        ),
      );
    }

    if (sortMode) return _buildSortList(parsed.blocks, colors);

    return ListView.builder(
      padding: padding,
      itemCount: parsed.blocks.length,
      itemBuilder: (context, i) {
        final block = parsed.blocks[i];
        if (editingIndex == i && editingController != null) {
          return Padding(
            key: Key('md-editing-$i'),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const Key('preview-edit-field'),
                  controller: editingController,
                  autofocus: true,
                  maxLines: null,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.6,
                    color: colors.text,
                    fontFamily: 'monospace',
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.all(10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: colors.accent),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: colors.accent, width: 1.5),
                    ),
                  ),
                  onSubmitted: (_) => onEditDone?.call(),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const Key('preview-edit-done'),
                    onPressed: onEditDone,
                    child: const Text('完成'),
                  ),
                ),
              ],
            ),
          );
        }
        return GestureDetector(
          key: Key('md-${block.type.name}-$i'),
          behavior: HitTestBehavior.opaque,
          onTap: onBlockTap == null ? null : () => onBlockTap!(i),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: _buildBlock(block, colors),
          ),
        );
      },
    );
  }

  /// 排序模式：每个块左侧有拖动手柄，拖动后按源码拼回正文。
  Widget _buildSortList(List<nc.Block> blocks, NoteColors colors) {
    return ReorderableListView.builder(
      padding: padding,
      itemCount: blocks.length,
      onReorder: (oldIndex, newIndex) {
        final list = List<nc.Block>.of(blocks);
        var target = newIndex;
        if (target > oldIndex) target -= 1;
        final moved = list.removeAt(oldIndex);
        list.insert(target, moved);
        onBlocksReordered?.call([for (final b in list) b.raw]);
      },
      itemBuilder: (context, i) {
        final block = blocks[i];
        return Container(
          key: ValueKey('sort-$i'),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: colors.elev,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ReorderableDragStartListener(
                index: i,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 2, 4, 8),
                  child: Icon(Icons.drag_indicator, color: colors.text3),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _buildBlock(block, colors),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBlock(nc.Block block, NoteColors colors) {
    switch (block.type) {
      case nc.BlockType.heading:
        final sizes = const [0.0, 26.0, 23.0, 20.0, 18.0, 16.0, 15.0];
        return Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Text(
            block.text,
            style: TextStyle(
              fontSize: sizes[block.level.clamp(0, 6)],
              fontWeight: FontWeight.w700,
              height: 1.4,
              color: colors.text,
            ),
          ),
        );
      case nc.BlockType.paragraph:
        return _inlineColumn(block.inlines, colors);
      case nc.BlockType.listItem:
        return Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('•  ', style: _baseStyle(colors)),
              Expanded(child: _inlineColumn(block.inlines, colors)),
            ],
          ),
        );
      case nc.BlockType.task:
        return Padding(
          padding: const EdgeInsets.only(left: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                block.checked ? Icons.check_box : Icons.check_box_outline_blank,
                size: 18,
                color: block.checked ? colors.accent : colors.text3,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: DefaultTextStyle(
                  style: _baseStyle(colors).copyWith(
                    decoration: block.checked
                        ? TextDecoration.lineThrough
                        : null,
                    color: block.checked ? colors.text3 : colors.text,
                  ),
                  child: _inlineColumn(block.inlines, colors),
                ),
              ),
            ],
          ),
        );
      case nc.BlockType.quote:
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.only(left: 12, top: 2, bottom: 2),
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: colors.accent.withValues(alpha: 0.5),
                width: 3,
              ),
            ),
          ),
          child: DefaultTextStyle(
            style: _baseStyle(colors).copyWith(color: colors.text2),
            child: _inlineColumn(block.inlines, colors),
          ),
        );
      case nc.BlockType.code:
        return Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(12),
          width: double.infinity,
          decoration: BoxDecoration(
            color: colors.elev,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            block.text,
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              height: 1.5,
              color: colors.text,
            ),
          ),
        );
      case nc.BlockType.hr:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Divider(color: colors.border, height: 1),
        );
      case nc.BlockType.media:
        return _mediaWidget(
          url: block.url ?? '',
          isVideo: block.isVideo,
          colors: colors,
        );
    }
  }

  Widget _mediaWidget({
    required String url,
    required bool isVideo,
    required NoteColors colors,
  }) {
    if (url.isEmpty) return const SizedBox.shrink();
    final liveVideo = liveVideos[url];
    return MediaBlock(
      url: url,
      absPath: state.absPathFor(url),
      isVideo: isVideo,
      widthFactor: mediaWidths[url] ?? 1.0,
      isLive: liveVideo != null,
      liveVideoAbsPath: liveVideo == null ? null : state.absPathFor(liveVideo),
      showResizeHandle: showResizeHandle && !sortMode,
      onTap: isVideo && onOpenVideo != null ? () => onOpenVideo!(url) : null,
      onLongPressStart: onMediaLongPress == null
          ? null
          : (pos) => onMediaLongPress!(url, pos),
      onWidthChanged: onMediaWidthChanged == null
          ? null
          : (factor) => onMediaWidthChanged!(url, factor),
      onWidthChangeEnd: onMediaWidthChangeEnd,
    );
  }

  /// 同一块里可能有文字 + 行内图片，拆成若干 Widget。
  Widget _inlineColumn(List<nc.Inline> inlines, NoteColors colors) {
    final children = <Widget>[];
    final run = <TextSpan>[];

    void flushRun() {
      if (run.isEmpty) return;
      children.add(
        Text.rich(
          TextSpan(children: List<TextSpan>.of(run)),
          style: _baseStyle(colors),
        ),
      );
      run.clear();
    }

    for (final inline in inlines) {
      if (inline.type == nc.InlineType.media) {
        flushRun();
        children.add(
          _mediaWidget(
            url: inline.mediaUrl ?? inline.text,
            isVideo: inline.isVideo,
            colors: colors,
          ),
        );
      } else {
        run.add(
          TextSpan(text: inline.text, style: _inlineStyle(inline.type, colors)),
        );
      }
    }
    flushRun();

    if (children.isEmpty) return const SizedBox(height: 6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  TextStyle _baseStyle(NoteColors colors) =>
      TextStyle(fontSize: 15, height: 1.75, color: colors.text);

  TextStyle _inlineStyle(nc.InlineType type, NoteColors colors) {
    final base = _baseStyle(colors);
    switch (type) {
      case nc.InlineType.bold:
        return base.copyWith(fontWeight: FontWeight.w700);
      case nc.InlineType.italic:
        return base.copyWith(fontStyle: FontStyle.italic);
      case nc.InlineType.code:
        return base.copyWith(
          fontFamily: 'monospace',
          fontSize: 13.5,
          backgroundColor: colors.elev,
        );
      case nc.InlineType.highlight:
        return base.copyWith(
          backgroundColor: colors.warn.withValues(alpha: 0.35),
        );
      case nc.InlineType.tag:
      case nc.InlineType.wikiLink:
      case nc.InlineType.link:
        return base.copyWith(color: colors.accent);
      case nc.InlineType.text:
      case nc.InlineType.media:
        return base;
    }
  }
}
