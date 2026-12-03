import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import 'review_page.dart';

/// 闪卡页 —— 卡组列表（对齐 Anki 的卡组首页）。
class CardsPage extends StatefulWidget {
  const CardsPage({super.key, required this.state});

  final AppState state;

  @override
  State<CardsPage> createState() => _CardsPageState();
}

class _CardsPageState extends State<CardsPage> {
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
      setState(() {});
      toast(context, '已创建卡组「$name」');
    } else {
      toast(context, '卡组「$name」已存在');
    }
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
      body: decks.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  '还没有卡组。\n\n去「文档」里打开一篇笔记，用 ==文字== 包住要背的内容，点右上角 ✨ 一键制卡。',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: colors.text2, height: 1.6),
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: decks.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final deck = decks[i];
                final stats = widget.state.cardIndex.deckStats(deck);
                return _DeckCard(
                  colors: colors,
                  name: deck,
                  stats: stats,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            ReviewPage(state: widget.state, deck: deck),
                      ),
                    ).then((_) => setState(() {}));
                  },
                );
              },
            ),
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
  final dynamic stats;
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
