import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';

/// 复习页 —— 一次复习一张卡，四档评分（FSRS）。
class ReviewPage extends StatefulWidget {
  const ReviewPage({super.key, required this.state, required this.deck});

  final AppState state;
  final String deck;

  @override
  State<ReviewPage> createState() => _ReviewPageState();
}

class _ReviewPageState extends State<ReviewPage> {
  List<nc.CardInfo> _queue = [];
  int _pos = 0;
  bool _showAnswer = false;
  int _done = 0;

  @override
  void initState() {
    super.initState();
    _buildQueue();
  }

  void _buildQueue() {
    final now = DateTime.now();
    final cards = widget.state.cardIndex.cards.where((c) => c.deck == widget.deck);
    final due = <nc.CardInfo>[];
    for (final c in cards) {
      if (c.state == nc.CardState.newCard) {
        due.add(c);
      } else if (c.due != null && !c.due!.isAfter(now)) {
        due.add(c);
      }
    }
    _queue = due;
    _pos = 0;
    _done = 0;
  }

  nc.CardInfo? get _current =>
      _pos < _queue.length ? _queue[_pos] : null;

  String _front(nc.CardInfo c) {
    final a = c.anchor ?? '';
    if (c.type == nc.CardType.cloze) {
      return a.replaceAll(RegExp(r'==(.+?)=='), '____');
    }
    return a.isEmpty ? c.source : a;
  }

  String _back(nc.CardInfo c) {
    final a = c.anchor ?? '';
    return a.replaceAll('==', '').isEmpty ? (c.anchor ?? '') : a.replaceAll('==', '');
  }

  Future<void> _rate(nc.Rating rating) async {
    final c = _current;
    if (c == null) return;
    widget.state.cardService!.review(c.id, rating);
    await widget.state.persistCards();
    setState(() {
      _done++;
      _pos++;
      _showAnswer = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    final c = _current;

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.deck} · 复习'),
        actions: [
          if (_queue.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  '${_pos + 1}/${_queue.length}',
                  style: TextStyle(color: colors.text3),
                ),
              ),
            ),
        ],
      ),
      body: c == null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.done_all, size: 56, color: Color(0xFF4CAF7D)),
                  const SizedBox(height: 16),
                  Text(
                    '今日复习完成（共 $_done 张）',
                    style: TextStyle(fontSize: 17, color: colors.text),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '到期卡片和新卡都复习完了，明天再来。',
                    style: TextStyle(color: colors.text3),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          c.source,
                          style: TextStyle(fontSize: 12, color: colors.text3),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: colors.elev,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: colors.border),
                          ),
                          child: Text(
                            _front(c),
                            style: TextStyle(
                              fontSize: 19,
                              height: 1.6,
                              color: colors.text,
                            ),
                          ),
                        ),
                        if (_showAnswer) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: 0.10),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: colors.accent.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              _back(c),
                              style: TextStyle(
                                fontSize: 17,
                                height: 1.6,
                                color: colors.accent2,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: _showAnswer
                      ? _ratingBar(colors)
                      : SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => setState(() => _showAnswer = true),
                            child: const Text('显示答案'),
                          ),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _ratingBar(NoteColors colors) {
    return Row(
      children: [
        _rateBtn(colors, nc.Rating.again, '重来', const Color(0xFFE06C6C)),
        _rateBtn(colors, nc.Rating.hard, '困难', const Color(0xFFE0A82E)),
        _rateBtn(colors, nc.Rating.good, '良好', const Color(0xFF4CAF7D)),
        _rateBtn(colors, nc.Rating.easy, '简单', const Color(0xFF58A6FF)),
      ],
    );
  }

  Widget _rateBtn(NoteColors colors, nc.Rating r, String label, Color color) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: color),
          onPressed: () => _rate(r),
          child: Text(label, style: const TextStyle(fontSize: 14)),
        ),
      ),
    );
  }
}
