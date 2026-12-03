import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import 'occlusion_page.dart';
import 'review_page.dart';

/// 卡片模板。
const List<String> kCardTemplates = ['填空题', '问答题', '图片遮挡'];

/// 闪卡页 —— 添加卡片折叠面板 + 卡组列表（对齐 Anki 的卡组首页）。
class CardsPage extends StatefulWidget {
  const CardsPage({super.key, required this.state});

  final AppState state;

  @override
  State<CardsPage> createState() => _CardsPageState();
}

class _CardsPageState extends State<CardsPage> {
  /// 当前展开的折叠面板（一次只展开一个）。
  String? _expandedPanel;

  /// 选中的卡组（空 = 自动取第一个）。
  String? _selectedDeck;

  /// 选中的模板。
  String _template = kCardTemplates.first;

  /// 本次添加卡片带的标签。
  final List<String> _tags = [];

  final TextEditingController _tagInput = TextEditingController();

  @override
  void dispose() {
    _tagInput.dispose();
    super.dispose();
  }

  /// 按钮上的简称：填空 / 问答 / 遮挡。
  String get _templateShort {
    switch (_template) {
      case '问答题':
        return '问答';
      case '图片遮挡':
        return '遮挡';
      default:
        return '填空';
    }
  }

  String _deckOrDefault() {
    final decks = widget.state.cardIndex.deckNames();
    final selected = _selectedDeck;
    if (selected != null && selected.isNotEmpty) return selected;
    return decks.isEmpty ? '默认' : decks.first;
  }

  Future<void> _createDeck() async {
    final name = await promptText(context, title: '新建卡组', hint: '卡组名称');
    if (name == null) return; // 取消
    if (name.isEmpty) {
      toast(context, '卡组名称不能为空');
      return;
    }
    final ok = await widget.state.createDeck(name);
    if (!mounted) return;
    if (ok) {
      setState(() {
        _selectedDeck = name;
        _expandedPanel = null;
      });
      toast(context, '已创建卡组「$name」');
    } else {
      toast(context, '卡组「$name」已存在');
    }
  }

  Future<void> _addCard() async {
    switch (_template) {
      case '问答题':
        await _addBasicCard();
        break;
      case '图片遮挡':
        await _addOcclusionCards();
        break;
      default:
        await _addClozeCard();
        break;
    }
  }

  /// 填空题：输入带 `==挖空==` 的文本。
  Future<void> _addClozeCard() async {
    final text = await promptText(
      context,
      title: '填空题',
      hint: '把要挖空的部分用 ==双等号== 包起来',
      initial: '==挖空== 后面的文字',
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    if (!text.contains('==')) {
      toast(context, '要用 ==双等号== 标出挖空的部分');
      return;
    }
    final deck = _deckOrDefault();
    widget.state.cardService!.createCard(
      type: nc.CardType.cloze,
      deck: deck,
      source: '手动添加',
      anchor: text.trim(),
      tags: List.of(_tags),
    );
    await widget.state.persistCards();
    if (!mounted) return;
    toast(context, '已添加 1 张填空题到「$deck」');
    setState(() {});
  }

  /// 问答题：正面 / 背面两次输入。
  Future<void> _addBasicCard() async {
    final front = await promptText(context, title: '正面（问题）', hint: '问题');
    if (front == null || front.trim().isEmpty || !mounted) return;
    final back = await promptText(context, title: '背面（答案）', hint: '答案');
    if (back == null || !mounted) return;
    final deck = _deckOrDefault();
    widget.state.cardService!.createCard(
      type: nc.CardType.basic,
      deck: deck,
      source: '手动添加',
      anchor: nc.joinBasicAnchor(front.trim(), back.trim()),
      tags: List.of(_tags),
    );
    await widget.state.persistCards();
    if (!mounted) return;
    toast(context, '已添加 1 张问答题到「$deck」');
    setState(() {});
  }

  /// 图片遮挡：选一张附件图片 → 进入框选页。
  Future<void> _addOcclusionCards() async {
    final all = await widget.state.listAttachments();
    final images = all.where(nc.isImagePath).toList();
    if (!mounted) return;
    if (images.isEmpty) {
      toast(context, '先去笔记里插入一张图片，再来做遮挡卡');
      return;
    }
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('选一张图片'),
        children: [
          for (final img in images)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(img),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(img, style: const TextStyle(fontSize: 13)),
              ),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OcclusionPage(
          state: widget.state,
          imageUrl: picked,
          source: '手动添加',
          deck: _deckOrDefault(),
        ),
      ),
    );
    if (!mounted) return;
    setState(() {});
  }

  void _addTag() {
    final tag = _tagInput.text.trim();
    if (tag.isEmpty) return;
    if (_tags.contains(tag)) {
      _tagInput.clear();
      return;
    }
    setState(() {
      _tags.add(tag);
      _tagInput.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    final decks = widget.state.cardIndex.deckNames();

    return Scaffold(
      appBar: AppBar(
        title: const Text('闪卡'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: '新建卡组',
            onPressed: _createDeck,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _buildAddPanel(colors, decks),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.only(bottom: 8, left: 4),
            child: Text(
              '卡组',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.text2,
              ),
            ),
          ),
          if (decks.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                '还没有卡组。\n\n去「文档」里打开一篇笔记，用 ==文字== 包住要背的内容，点右上角 ✨ 一键制卡；\n或者用上面的面板手动添加。',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.text2, height: 1.6),
              ),
            )
          else
            for (final deck in decks)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _DeckCard(
                  colors: colors,
                  name: deck,
                  stats: widget.state.cardIndex.deckStats(deck),
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ReviewPage(state: widget.state, deck: deck),
                          ),
                        )
                        .then((_) => setState(() {}));
                  },
                ),
              ),
        ],
      ),
    );
  }

  // ── 添加卡片折叠面板 ─────────────────────────
  Widget _buildAddPanel(NoteColors colors, List<String> decks) {
    // 用 Material 而不是带背景色的 Container：ListTile 的水波纹要画在 Material 上，
    // 否则 Flutter 会报「ListTile background color or ink splashes may be invisible」。
    return Material(
      color: colors.elev,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: colors.border),
      ),
      child: Column(
        children: [
          _panel(
            key: 'deck',
            colors: colors,
            title: '牌组',
            subtitle: _selectedDeck == null ? '未选（用第一个）' : '已选：$_selectedDeck',
            children: [
              for (final deck in decks)
                ListTile(
                  dense: true,
                  title: Text(
                    deck,
                    style: TextStyle(fontSize: 14, color: colors.text),
                  ),
                  trailing: deck == _deckOrDefault()
                      ? Icon(Icons.check, color: colors.accent, size: 18)
                      : null,
                  onTap: () => setState(() {
                    _selectedDeck = deck;
                    _expandedPanel = null;
                  }),
                ),
              if (decks.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Text(
                    '还没有卡组，会先用「默认」。',
                    style: TextStyle(fontSize: 12, color: colors.text3),
                  ),
                ),
            ],
          ),
          Divider(height: 1, color: colors.border),
          _panel(
            key: 'template',
            colors: colors,
            title: '模板',
            subtitle: _template,
            children: [
              for (final t in kCardTemplates)
                ListTile(
                  dense: true,
                  title: Text(
                    t,
                    style: TextStyle(fontSize: 14, color: colors.text),
                  ),
                  trailing: t == _template
                      ? Icon(Icons.check, color: colors.accent, size: 18)
                      : null,
                  onTap: () => setState(() {
                    _template = t;
                    _expandedPanel = null;
                  }),
                ),
            ],
          ),
          Divider(height: 1, color: colors.border),
          _panel(
            key: 'tags',
            colors: colors,
            title: '标签',
            subtitle: _tags.isEmpty ? '未添加' : _tags.join('、'),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('tag-input'),
                        controller: _tagInput,
                        style: TextStyle(fontSize: 13, color: colors.text),
                        decoration: const InputDecoration(hintText: '标签名'),
                        onSubmitted: (_) => _addTag(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      key: const Key('tag-add'),
                      onPressed: _addTag,
                      child: const Text('添加'),
                    ),
                  ],
                ),
              ),
              if (_tags.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final tag in _tags)
                        Chip(
                          label: Text(
                            tag,
                            style: const TextStyle(fontSize: 12),
                          ),
                          visualDensity: VisualDensity.compact,
                          onDeleted: () => setState(() => _tags.remove(tag)),
                        ),
                    ],
                  ),
                ),
            ],
          ),
          Divider(height: 1, color: colors.border),
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('add-card-button'),
                onPressed: _addCard,
                icon: const Icon(Icons.add_card, size: 18),
                label: Text('添加$_templateShort卡片'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 一个可折叠区（同一时间只展开一个）。
  Widget _panel({
    required String key,
    required NoteColors colors,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    final open = _expandedPanel == key;
    return Column(
      children: [
        ListTile(
          key: Key('panel-$key'),
          dense: true,
          title: Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: colors.text,
            ),
          ),
          subtitle: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: colors.text3),
          ),
          trailing: Icon(
            open ? Icons.expand_less : Icons.expand_more,
            color: colors.text3,
          ),
          onTap: () => setState(() => _expandedPanel = open ? null : key),
        ),
        if (open) ...children,
      ],
    );
  }
}

class _DeckCard extends StatelessWidget {
  const _DeckCard({
    required this.colors,
    required this.name,
    required this.stats,
    required this.onTap,
  });

  final NoteColors colors;
  final String name;
  final nc.DeckStats stats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.elev,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Icon(Icons.style, color: colors.accent),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                name,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: colors.text,
                ),
              ),
            ),
            Text(
              '新 ${stats.newCount} · 学 ${stats.learningCount} · 复 ${stats.reviewCount}',
              style: TextStyle(fontSize: 12.5, color: colors.text3),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right, color: colors.text3),
          ],
        ),
      ),
    );
  }
}
