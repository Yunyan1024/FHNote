import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import '../widgets/add_card_sheet.dart';
import 'card_manager_page.dart';
import 'occlusion_page.dart';
import 'review_page.dart';

/// 闪卡页 —— 卡组列表 + 右下角「＋」（添加卡片 / 新建卡组）。
///
/// 添加表单不再常驻页面，全部收进右下角 FAB 的二级菜单里（对齐文档页的 ＋）。
class CardsPage extends StatefulWidget {
  const CardsPage({super.key, required this.state});

  final AppState state;

  @override
  State<CardsPage> createState() => _CardsPageState();
}

class _CardsPageState extends State<CardsPage> {
  NoteColors get _colors => Theme.of(context).brightness == Brightness.dark
      ? NoteTheme.darkColors
      : NoteTheme.lightColors;

  /// 右下角 ＋ 的二级菜单。
  Future<void> _showAddMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('menu-add-card'),
              leading: const Icon(Icons.add_card),
              title: const Text('添加卡片'),
              subtitle: const Text('选卡组、模板，写好内容直接建卡'),
              onTap: () => Navigator.pop(ctx, 'card'),
            ),
            ListTile(
              key: const Key('menu-new-deck'),
              leading: const Icon(Icons.create_new_folder_outlined),
              title: const Text('新建卡组'),
              subtitle: const Text('按科目或主题分开整理'),
              onTap: () => Navigator.pop(ctx, 'deck'),
            ),
            ListTile(
              key: const Key('menu-manager'),
              leading: const Icon(Icons.folder_open_outlined),
              title: const Text('卡片管理器'),
              subtitle: const Text('搜索、筛选、批量整理全部卡片'),
              onTap: () => Navigator.pop(ctx, 'manager'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'card':
        await _openAddSheet();
      case 'deck':
        await _createDeck();
      case 'manager':
        await _openManager();
    }
  }

  /// 打开添加卡片弹层；遮挡卡选完图后再推框选页。
  Future<void> _openAddSheet() async {
    final result = await showAddCardSheet(context, state: widget.state);
    if (!mounted) return;
    setState(() {});
    if (result == null) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => OcclusionPage(
          state: widget.state,
          imageUrl: result.imageUrl,
          source: '手动添加',
          deck: result.deck,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  /// 进卡片管理器，回来后刷新卡组统计。
  Future<void> _openManager() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CardManagerPage(state: widget.state),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _createDeck() async {
    final name = await promptText(context, title: '新建卡组', hint: '卡组名称');
    if (name == null || !mounted) return;
    if (name.isEmpty) {
      toast(context, '卡组名称不能为空');
      return;
    }
    final ok = await widget.state.createDeck(name);
    if (!mounted) return;
    if (ok) {
      setState(() {});
      toast(context, '已创建卡组「$name」');
    } else {
      toast(context, '卡组「$name」已存在');
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    final decks = widget.state.cardIndex.deckNames();

    return Scaffold(
      appBar: AppBar(title: const Text('闪卡')),
      floatingActionButton: FloatingActionButton(
        key: const Key('cards-fab'),
        onPressed: _showAddMenu,
        child: const Icon(Icons.add),
      ),
      body: ListView(
        // 底部留出 FAB 的位置，最后一行卡组不被挡。
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
        children: [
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
                '还没有卡组。\n\n去「文档」里打开一篇笔记，用 ==文字== 包住要背的内容，点右上角 ✨ 一键制卡；\n或者点右下角 + 手动添加。',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.text2, height: 1.6),
              ),
            )
          else
            for (final deck in decks)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _DeckCard(
                  key: Key('deck-card-$deck'),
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
}

class _DeckCard extends StatelessWidget {
  const _DeckCard({
    super.key,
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
