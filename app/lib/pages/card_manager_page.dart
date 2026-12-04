import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/card_detail_sheet.dart';
import '../widgets/card_dialogs.dart';
import '../widgets/card_text.dart';
import 'editor_page.dart';
import 'occlusion_page.dart';

/// 「状态」筛选的六个选项（暂停 / 搁置 是独立开关，不是 FSRS 状态）。
enum _StateChoice {
  all('全部'),
  fresh('新'),
  learning('学习'),
  review('复习'),
  suspended('暂停'),
  buried('搁置');

  const _StateChoice(this.label);

  final String label;
}

/// 卡片管理器：搜索、筛选、排序、详情、单张操作、多选批量。
class CardManagerPage extends StatefulWidget {
  const CardManagerPage({super.key, required this.state});

  final AppState state;

  @override
  State<CardManagerPage> createState() => _CardManagerPageState();
}

class _CardManagerPageState extends State<CardManagerPage> {
  final TextEditingController _searchCtrl = TextEditingController();

  /// null = 全部卡组。
  String? _deck;

  /// null = 全部模板。
  nc.CardType? _type;

  _StateChoice _state = _StateChoice.all;
  nc.CardSortField _sort = nc.CardSortField.due;

  bool _selecting = false;
  final Set<String> _selected = <String>{};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  NoteColors get _colors => Theme.of(context).brightness == Brightness.dark
      ? NoteTheme.darkColors
      : NoteTheme.lightColors;

  nc.CardFilter get _filter => nc.CardFilter(
        query: _searchCtrl.text,
        deck: _deck,
        type: _type,
        states: switch (_state) {
          _StateChoice.fresh => const {nc.CardState.newCard},
          _StateChoice.learning => const {
              nc.CardState.learning,
              nc.CardState.relearning,
            },
          _StateChoice.review => const {nc.CardState.review},
          _ => const <nc.CardState>{},
        },
        status: switch (_state) {
          _StateChoice.suspended => nc.CardStatusFilter.suspended,
          _StateChoice.buried => nc.CardStatusFilter.buried,
          _ => nc.CardStatusFilter.all,
        },
      );

  List<nc.CardInfo> get _visible =>
      nc.sortCards(nc.filterCards(widget.state.cardIndex.cards, _filter), _sort);

  bool get _hasFilter =>
      _searchCtrl.text.trim().isNotEmpty ||
      _deck != null ||
      _type != null ||
      _state != _StateChoice.all;

  String get _sortLabel => switch (_sort) {
        nc.CardSortField.due => '到期',
        nc.CardSortField.deck => '卡组',
        nc.CardSortField.state => '状态',
        nc.CardSortField.reps => '复习次数',
      };

  String _typeLabel(nc.CardType type) => switch (type) {
        nc.CardType.cloze => '填空题',
        nc.CardType.basic => '问答题',
        nc.CardType.occlusion => '图片遮挡',
        nc.CardType.mindmap => '导图卡',
      };

  IconData _typeIcon(nc.CardType type) => switch (type) {
        nc.CardType.cloze => Icons.text_fields,
        nc.CardType.basic => Icons.help_outline,
        nc.CardType.occlusion => Icons.image_outlined,
        nc.CardType.mindmap => Icons.account_tree_outlined,
      };

  Future<void> _persist() async {
    await widget.state.persistCards();
    if (mounted) setState(() {});
  }

  // ── 筛选弹层 ───────────────────────────────────
  Future<void> _pickFromSheet<T>({
    required String title,
    required List<MapEntry<String, T>> options,
    required T current,
    required void Function(T) onPick,
  }) async {
    final colors = _colors;
    final picked = await showModalBottomSheet<MapEntry<String, T>>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: colors.text,
                ),
              ),
            ),
            for (final option in options)
              ListTile(
                key: Key('cm-pick-${option.key}'),
                title: Text(option.key),
                trailing: option.value == current
                    ? Icon(Icons.check, color: colors.accent, size: 20)
                    : null,
                onTap: () => Navigator.of(ctx).pop(option),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    onPick(picked.value);
  }

  Future<void> _pickDeckFilter() async {
    final decks = <String>['全部', ...widget.state.cardIndex.deckNames()];
    final picked = await showDeckPicker(
      context,
      decks: decks,
      current: _deck ?? '全部',
      title: '按卡组筛选',
    );
    if (picked == null || !mounted) return;
    setState(() => _deck = picked == '全部' ? null : picked);
  }

  Future<void> _pickTypeFilter() {
    return _pickFromSheet<nc.CardType?>(
      title: '按模板筛选',
      options: const [
        MapEntry<String, nc.CardType?>('全部', null),
        MapEntry<String, nc.CardType?>('填空题', nc.CardType.cloze),
        MapEntry<String, nc.CardType?>('问答题', nc.CardType.basic),
        MapEntry<String, nc.CardType?>('图片遮挡', nc.CardType.occlusion),
      ],
      current: _type,
      onPick: (v) => setState(() => _type = v),
    );
  }

  Future<void> _pickStateFilter() {
    return _pickFromSheet<_StateChoice>(
      title: '按状态筛选',
      options: [
        for (final s in _StateChoice.values) MapEntry<String, _StateChoice>(s.label, s),
      ],
      current: _state,
      onPick: (v) => setState(() => _state = v),
    );
  }

  Future<void> _pickSort() {
    return _pickFromSheet<nc.CardSortField>(
      title: '排序',
      options: const [
        MapEntry<String, nc.CardSortField>('到期', nc.CardSortField.due),
        MapEntry<String, nc.CardSortField>('卡组', nc.CardSortField.deck),
        MapEntry<String, nc.CardSortField>('状态', nc.CardSortField.state),
        MapEntry<String, nc.CardSortField>('复习次数', nc.CardSortField.reps),
      ],
      current: _sort,
      onPick: (v) => setState(() => _sort = v),
    );
  }

  void _clearFilter() {
    setState(() {
      _searchCtrl.clear();
      _deck = null;
      _type = null;
      _state = _StateChoice.all;
    });
  }

  // ── 卡片操作 ───────────────────────────────────
  Future<void> _openDetail(nc.CardInfo card) async {
    final action = await showCardDetailSheet(context, card: card);
    if (!mounted || action == null) return;
    switch (action) {
      case CardDetailAction.editContent:
        await _editContent(card);
      case CardDetailAction.moveDeck:
        await _moveDeck(card);
      case CardDetailAction.editTags:
        await _editTags(card);
      case CardDetailAction.toggleSuspend:
        await _toggleSuspend(card);
      case CardDetailAction.toggleBury:
        await _toggleBury(card);
      case CardDetailAction.openSource:
        await _openSource(card);
      case CardDetailAction.delete:
        await _deleteCard(card);
    }
  }

  Future<void> _editContent(nc.CardInfo card) async {
    if (card.type == nc.CardType.occlusion) {
      await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => OcclusionPage(
            state: widget.state,
            imageUrl: card.image ?? '',
            source: card.source,
            deck: card.deck,
          ),
        ),
      );
      if (mounted) setState(() {});
      return;
    }
    final anchor = await showEditCardContent(context, card: card);
    if (anchor == null || !mounted) return;
    widget.state.cardService!.updateAnchor(card.id, anchor);
    await _persist();
    if (!mounted) return;
    toast(context, '已保存，只改了这张卡');
  }

  Future<void> _moveDeck(nc.CardInfo card) async {
    final decks = widget.state.cardIndex.deckNames();
    final picked = await showDeckPicker(
      context,
      decks: decks.isEmpty ? const ['默认'] : decks,
      current: card.deck,
      title: '移到卡组',
    );
    if (picked == null || !mounted) return;
    widget.state.cardService!.moveToDeck(card.id, picked);
    await _persist();
    if (!mounted) return;
    toast(context, '已移动到「$picked」');
  }

  Future<void> _editTags(nc.CardInfo card) async {
    final tags = await showEditCardTags(context, tags: card.tags);
    if (tags == null || !mounted) return;
    widget.state.cardService!.updateTags(card.id, tags);
    await _persist();
    if (!mounted) return;
    toast(context, tags.isEmpty ? '已清空标签' : '已更新标签');
  }

  Future<void> _toggleSuspend(nc.CardInfo card) async {
    final next = !card.suspended;
    widget.state.cardService!.setSuspended(card.id, next);
    await _persist();
    if (!mounted) return;
    toast(context, next ? '已暂停，不进复习' : '已恢复复习');
  }

  Future<void> _toggleBury(nc.CardInfo card) async {
    final buried = nc.isBuried(card);
    if (buried) {
      widget.state.cardService!.unburyCard(card.id);
    } else {
      widget.state.cardService!.buryCard(card.id);
    }
    await _persist();
    if (!mounted) return;
    toast(context, buried ? '已取消搁置' : '已搁置，过一阵自动回来');
  }

  Future<void> _deleteCard(nc.CardInfo card) async {
    final ok = await confirmDeleteCards(context, count: 1);
    if (!ok || !mounted) return;
    widget.state.cardService!.deleteCard(card.id);
    await _persist();
    if (!mounted) return;
    toast(context, '已删除 1 张卡片');
  }

  Future<void> _openSource(nc.CardInfo card) async {
    final paths = await widget.state.listNotePaths();
    if (!mounted) return;
    if (!paths.contains(card.source)) {
      toast(context, '来源笔记不存在');
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EditorPage(state: widget.state, notePath: card.source),
      ),
    );
    if (mounted) setState(() {});
  }

  // ── 多选 ───────────────────────────────────────
  void _toggleSelecting([bool? value]) {
    setState(() {
      _selecting = value ?? !_selecting;
      if (!_selecting) _selected.clear();
    });
  }

  Future<void> _batchMove() async {
    final ids = _selected.toList();
    if (ids.isEmpty) {
      toast(context, '先勾选卡片');
      return;
    }
    final decks = widget.state.cardIndex.deckNames();
    final picked = await showDeckPicker(
      context,
      decks: decks.isEmpty ? const ['默认'] : decks,
      title: '移到卡组',
    );
    if (picked == null || !mounted) return;
    for (final id in ids) {
      widget.state.cardService!.moveToDeck(id, picked);
    }
    await _persist();
    if (!mounted) return;
    toast(context, '已移动 ${ids.length} 张到「$picked」');
    _toggleSelecting(false);
  }

  Future<void> _batchSuspend() async {
    final ids = _selected.toList();
    if (ids.isEmpty) {
      toast(context, '先勾选卡片');
      return;
    }
    for (final id in ids) {
      widget.state.cardService!.setSuspended(id, true);
    }
    await _persist();
    if (!mounted) return;
    toast(context, '已暂停 ${ids.length} 张卡片');
    _toggleSelecting(false);
  }

  Future<void> _batchDelete() async {
    final ids = _selected.toList();
    if (ids.isEmpty) {
      toast(context, '先勾选卡片');
      return;
    }
    final ok = await confirmDeleteCards(context, count: ids.length);
    if (!ok || !mounted) return;
    for (final id in ids) {
      widget.state.cardService!.deleteCard(id);
    }
    await _persist();
    if (!mounted) return;
    toast(context, '已删除 ${ids.length} 张卡片');
    _toggleSelecting(false);
  }

  // ── 构建 ───────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    final cards = _visible;

    return Scaffold(
      appBar: AppBar(
        title: const Text('卡片管理器'),
        actions: [
          TextButton(
            key: const Key('cm-select-btn'),
            onPressed: () => _toggleSelecting(),
            child: Text(_selecting ? '完成' : '选择'),
          ),
        ],
      ),
      bottomNavigationBar: _selecting ? _selectionBar(colors) : null,
      body: Column(
        children: [
          _toolbar(colors),
          Expanded(
            child: widget.state.cardIndex.cards.isEmpty
                ? _emptyAll(colors)
                : cards.isEmpty
                    ? _emptyFiltered(colors)
                    : ListView.builder(
                        padding: EdgeInsets.fromLTRB(
                          12,
                          4,
                          12,
                          _selecting ? 96 : 24,
                        ),
                        itemCount: cards.length,
                        itemBuilder: (_, i) => _cardRow(colors, cards[i]),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _toolbar(NoteColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('cm-search'),
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: '搜内容、卡组、标签',
              prefixIcon: const Icon(Icons.search, size: 18),
              suffixIcon: _searchCtrl.text.isEmpty
                  ? null
                  : IconButton(
                      key: const Key('cm-search-clear'),
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                    ),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterChip(
                  colors,
                  key: 'cm-filter-deck',
                  label: '卡组：${_deck ?? '全部'}',
                  active: _deck != null,
                  onPressed: _pickDeckFilter,
                ),
                _filterChip(
                  colors,
                  key: 'cm-filter-type',
                  label: '模板：${_type == null ? '全部' : _typeLabel(_type!)}',
                  active: _type != null,
                  onPressed: _pickTypeFilter,
                ),
                _filterChip(
                  colors,
                  key: 'cm-filter-state',
                  label: '状态：${_state.label}',
                  active: _state != _StateChoice.all,
                  onPressed: _pickStateFilter,
                ),
                _filterChip(
                  colors,
                  key: 'cm-filter-sort',
                  label: '排序：$_sortLabel',
                  active: _sort != nc.CardSortField.due,
                  onPressed: _pickSort,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
            child: Text(
              _summary(_visible),
              key: const Key('cm-summary'),
              style: TextStyle(fontSize: 11, color: colors.text3),
            ),
          ),
          Divider(height: 1, color: colors.border),
        ],
      ),
    );
  }

  Widget _filterChip(
    NoteColors colors, {
    required String key,
    required String label,
    required bool active,
    required VoidCallback onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Material(
        color: active ? colors.accent.withAlpha(41) : colors.elev,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: active ? colors.accent : colors.border),
        ),
        child: InkWell(
          key: Key(key),
          borderRadius: BorderRadius.circular(8),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: active ? colors.accent : colors.text2,
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _summary(List<nc.CardInfo> visible) {
    final all = widget.state.cardIndex.cards;
    if (_hasFilter) {
      return '筛选出 ${visible.length} 张（全部 ${all.length} 张）';
    }
    var fresh = 0;
    var learning = 0;
    var review = 0;
    for (final c in all) {
      switch (c.state) {
        case nc.CardState.newCard:
          fresh++;
        case nc.CardState.learning:
        case nc.CardState.relearning:
          learning++;
        case nc.CardState.review:
          review++;
      }
    }
    return '共 ${all.length} 张 · 新 $fresh · 学 $learning · 复 $review';
  }

  Widget _emptyAll(NoteColors colors) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '还没有卡片。\n\n去闪卡页点右下角 ＋ 手动添加，\n或者在笔记里用 ==文字== 一键制卡。',
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.text3, height: 1.8, fontSize: 12.5),
        ),
      ),
    );
  }

  Widget _emptyFiltered(NoteColors colors) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '没有符合条件的卡片',
              style: TextStyle(fontSize: 13, color: colors.text3),
            ),
            const SizedBox(height: 6),
            TextButton(
              key: const Key('cm-clear-filter'),
              onPressed: _clearFilter,
              child: const Text('清除筛选'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardRow(NoteColors colors, nc.CardInfo card) {
    final selected = _selected.contains(card.id);
    final paused = card.suspended;
    final buried = nc.isBuried(card);
    final dim = paused || buried;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        key: Key('card-row-${card.id}'),
        borderRadius: BorderRadius.circular(8),
        onTap: () => _onRowTap(card),
        child: Opacity(
          opacity: dim ? 0.6 : 1,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.elev,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? colors.accent : colors.border,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_selecting)
                  Padding(
                    padding: const EdgeInsets.only(right: 10, top: 1),
                    child: Icon(
                      selected
                          ? Icons.check_box
                          : Icons.check_box_outline_blank,
                      size: 20,
                      color: selected ? colors.accent : colors.text3,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 10, top: 1),
                  child: Icon(
                    _typeIcon(card.type),
                    size: 17,
                    color: colors.text3,
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _preview(colors, card),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${card.deck} · ${nc.cardStateLabel(card.state)} · ${dueLabel(card.due)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  TextStyle(fontSize: 11, color: colors.text3),
                            ),
                          ),
                          for (final tag in card.tags.take(2))
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: Text(
                                '#$tag',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: colors.accent,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (dim)
                  Padding(
                    padding: const EdgeInsets.only(left: 6, top: 1),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (paused) _badge(colors, '暂停', colors.warn),
                        if (paused && buried) const SizedBox(height: 4),
                        if (buried) _badge(colors, '搁置', colors.accent),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge(NoteColors colors, String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(41),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: TextStyle(fontSize: 9.5, color: color)),
    );
  }

  Widget _preview(NoteColors colors, nc.CardInfo card) {
    final text = nc.cardPreviewText(card);
    if (card.type == nc.CardType.cloze || card.type == nc.CardType.mindmap) {
      return clozeHighlightText(
        text,
        color: colors.text,
        accent: colors.accent,
        fontSize: 13.5,
        maxLines: 2,
      );
    }
    return Text(
      text,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 13.5, color: colors.text),
    );
  }

  void _onRowTap(nc.CardInfo card) {
    if (_selecting) {
      setState(() {
        if (!_selected.remove(card.id)) _selected.add(card.id);
      });
      return;
    }
    _openDetail(card);
  }

  Widget _selectionBar(NoteColors colors) {
    return Container(
      key: const Key('cm-selbar'),
      decoration: BoxDecoration(
        color: colors.elev,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: Row(
            children: [
              Text(
                '${_selected.length} 张已选',
                style: TextStyle(fontSize: 12, color: colors.text2),
              ),
              const Spacer(),
              TextButton(
                key: const Key('cm-batch-move'),
                onPressed: _batchMove,
                child: const Text('改卡组'),
              ),
              TextButton(
                key: const Key('cm-batch-suspend'),
                onPressed: _batchSuspend,
                child: const Text('暂停'),
              ),
              TextButton(
                key: const Key('cm-batch-delete'),
                onPressed: _batchDelete,
                child: Text('删除', style: TextStyle(color: colors.bad)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
