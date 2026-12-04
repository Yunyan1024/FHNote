import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

/// 卡片查询模块：搜索 / 筛选 / 排序 / 摘要。
void main() {
  CardInfo card({
    String id = 'c1',
    CardType type = CardType.cloze,
    String deck = '英语',
    String source = 'Notes/a.md',
    String? anchor = '==挖空== 内容',
    String? image,
    CardState state = CardState.newCard,
    DateTime? due,
    int reps = 0,
    int lapses = 0,
    List<String> tags = const <String>[],
    bool suspended = false,
    DateTime? buriedUntil,
  }) {
    return CardInfo(
      id: id,
      type: type,
      deck: deck,
      source: source,
      anchor: anchor,
      image: image,
      state: state,
      due: due,
      reps: reps,
      lapses: lapses,
      tags: tags,
      suspended: suspended,
      buriedUntil: buriedUntil,
    );
  }

  group('搜索', () {
    test('空搜索词返回全部', () {
      final cards = [card(id: 'a'), card(id: 'b', deck: '编程')];
      expect(filterCards(cards, const CardFilter()), hasLength(2));
    });

    test('命中内容（锚点）', () {
      final cards = [
        card(id: 'a', anchor: '什么是闭包'),
        card(id: 'b', anchor: '==Provider== 模式'),
      ];
      final r = filterCards(cards, const CardFilter(query: '闭包'));
      expect(r.map((c) => c.id), ['a']);
    });

    test('命中卡组名', () {
      final cards = [card(id: 'a', deck: '英语'), card(id: 'b', deck: '编程')];
      final r = filterCards(cards, const CardFilter(query: '编程'));
      expect(r.single.id, 'b');
    });

    test('命中标签', () {
      final cards = [
        card(id: 'a', tags: const ['雅思']),
        card(id: 'b', tags: const ['Dart']),
      ];
      expect(
        filterCards(cards, const CardFilter(query: '雅思')).single.id,
        'a',
      );
    });

    test('命中来源笔记路径', () {
      final cards = [
        card(id: 'a', source: 'Flutter/状态管理.md'),
        card(id: 'b', source: '英语/词汇.md'),
      ];
      expect(
        filterCards(cards, const CardFilter(query: '状态管理')).single.id,
        'a',
      );
    });

    test('大小写不敏感', () {
      final cards = [card(id: 'a', anchor: 'Flutter Provider')];
      expect(filterCards(cards, const CardFilter(query: 'flutter')), hasLength(1));
      expect(filterCards(cards, const CardFilter(query: 'PROVIDER')), hasLength(1));
    });

    test('多个词要全部命中（AND）', () {
      final cards = [
        card(id: 'a', anchor: 'Flutter 状态管理', deck: '编程'),
        card(id: 'b', anchor: 'Flutter 渲染', deck: '编程'),
      ];
      expect(
        filterCards(cards, const CardFilter(query: 'flutter 状态')).single.id,
        'a',
      );
      expect(filterCards(cards, const CardFilter(query: 'flutter 词汇')), isEmpty);
    });

    test('问答卡按正面搜索也能命中背面', () {
      final cards = [
        card(
          id: 'a',
          type: CardType.basic,
          anchor: '什么是闭包？|||函数与词法环境',
        ),
      ];
      expect(
        filterCards(cards, const CardFilter(query: '词法环境')),
        hasLength(1),
      );
    });
  });

  group('筛选', () {
    test('按卡组', () {
      final cards = [card(id: 'a', deck: '英语'), card(id: 'b', deck: '编程')];
      expect(
        filterCards(cards, const CardFilter(deck: '编程')).single.id,
        'b',
      );
    });

    test('按模板', () {
      final cards = [
        card(id: 'a', type: CardType.cloze),
        card(id: 'b', type: CardType.basic),
        card(id: 'c', type: CardType.occlusion, anchor: null, image: 'x.png'),
      ];
      expect(
        filterCards(cards, const CardFilter(type: CardType.occlusion)).single.id,
        'c',
      );
    });

    test('按状态多选', () {
      final cards = [
        card(id: 'a', state: CardState.newCard),
        card(id: 'b', state: CardState.learning),
        card(id: 'c', state: CardState.review),
      ];
      final r = filterCards(
        cards,
        const CardFilter(states: {CardState.newCard, CardState.review}),
      );
      expect(r.map((c) => c.id), ['a', 'c']);
    });

    test('只看暂停', () {
      final cards = [
        card(id: 'a'),
        card(id: 'b', suspended: true),
      ];
      expect(
        filterCards(cards, const CardFilter(status: CardStatusFilter.suspended))
            .single
            .id,
        'b',
      );
    });

    test('只看搁置（未到期的才算）', () {
      final now = DateTime(2026, 12, 4, 12);
      final cards = [
        card(id: 'a'),
        card(id: 'b', buriedUntil: now.add(const Duration(hours: 6))),
        card(id: 'c', buriedUntil: now.subtract(const Duration(hours: 6))),
      ];
      final r = filterCards(
        cards,
        const CardFilter(status: CardStatusFilter.buried),
        now: now,
      );
      expect(r.single.id, 'b');
    });

    test('组合条件：卡组 + 模板 + 状态 + 搜索', () {
      final cards = [
        card(
          id: 'a',
          deck: '编程',
          type: CardType.cloze,
          state: CardState.review,
          anchor: 'Flutter 的 ==Provider== 模式',
        ),
        card(
          id: 'b',
          deck: '编程',
          type: CardType.basic,
          state: CardState.review,
          anchor: '的 ==Provider== 模式',
        ),
        card(
          id: 'c',
          deck: '英语',
          type: CardType.cloze,
          state: CardState.review,
          anchor: 'Flutter 的 ==Provider== 模式',
        ),
      ];
      final r = filterCards(
        cards,
        const CardFilter(
          query: 'flutter',
          deck: '编程',
          type: CardType.cloze,
          states: {CardState.review},
        ),
      );
      expect(r.single.id, 'a');
    });
  });

  group('排序', () {
    final now = DateTime(2026, 12, 4);

    test('按到期升序，没有到期时间的排最后', () {
      final cards = [
        card(id: 'a', due: now.add(const Duration(days: 3))),
        card(id: 'b', due: null),
        card(id: 'c', due: now),
      ];
      expect(
        sortCards(cards, CardSortField.due).map((c) => c.id),
        ['c', 'a', 'b'],
      );
    });

    test('按卡组，同组内按到期', () {
      final cards = [
        card(id: 'a', deck: '英语', due: now.add(const Duration(days: 5))),
        card(id: 'b', deck: '编程', due: now),
        card(id: 'c', deck: '英语', due: now),
      ];
      expect(
        sortCards(cards, CardSortField.deck).map((c) => c.id),
        ['b', 'c', 'a'],
      );
    });

    test('按状态：新 → 学习 → 重学 → 复习', () {
      final cards = [
        card(id: 'a', state: CardState.review),
        card(id: 'b', state: CardState.relearning),
        card(id: 'c', state: CardState.newCard),
        card(id: 'd', state: CardState.learning),
      ];
      expect(
        sortCards(cards, CardSortField.state).map((c) => c.id),
        ['c', 'd', 'b', 'a'],
      );
    });

    test('按复习次数降序', () {
      final cards = [
        card(id: 'a', reps: 2),
        card(id: 'b', reps: 9),
        card(id: 'c', reps: 0),
      ];
      expect(
        sortCards(cards, CardSortField.reps).map((c) => c.id),
        ['b', 'a', 'c'],
      );
    });

    test('排序不改入参顺序', () {
      final cards = [
        card(id: 'a', due: now.add(const Duration(days: 2))),
        card(id: 'b', due: now),
      ];
      sortCards(cards, CardSortField.due);
      expect(cards.map((c) => c.id), ['a', 'b']);
    });
  });

  group('摘要与文案', () {
    test('填空卡保留 == 原文', () {
      final c = card(type: CardType.cloze, anchor: 'Flutter 的 ==Provider== 模式');
      expect(cardPreviewText(c), 'Flutter 的 ==Provider== 模式');
    });

    test('问答卡只显示正面', () {
      final c = card(
        type: CardType.basic,
        anchor: '什么是闭包？|||函数与词法环境',
      );
      expect(cardPreviewText(c), '什么是闭包？');
    });

    test('遮挡卡显示图片文件名', () {
      final c = card(
        type: CardType.occlusion,
        anchor: null,
        image: 'Attachments/arch.png',
      );
      expect(cardPreviewText(c), '图片遮挡卡 · arch.png');
    });

    test('空锚点给占位文案', () {
      expect(cardPreviewText(card(anchor: null)), '（无内容）');
      expect(cardPreviewText(card(anchor: '   ')), '（无内容）');
    });

    test('导图卡按锚点显示', () {
      final c = card(type: CardType.mindmap, anchor: '节点：==闭包==');
      expect(cardPreviewText(c), '节点：==闭包==');
    });

    test('搜索串包含四类来源且小写', () {
      final c = card(
        id: 'a',
        deck: '英语',
        source: 'Notes/A.md',
        anchor: 'Ubiquitous',
        tags: const ['雅思'],
      );
      final hay = cardSearchText(c);
      expect(hay, contains('ubiquitous'));
      expect(hay, contains('英语'));
      expect(hay, contains('雅思'));
      expect(hay, contains('notes/a.md'));
    });

    test('状态文案（重学并入学习）', () {
      expect(cardStateLabel(CardState.newCard), '新');
      expect(cardStateLabel(CardState.learning), '学习');
      expect(cardStateLabel(CardState.relearning), '学习');
      expect(cardStateLabel(CardState.review), '复习');
    });

    test('isBuried 边界：刚好到点就不算搁置', () {
      final now = DateTime(2026, 12, 4, 12);
      expect(isBuried(card(), now: now), isFalse);
      expect(
        isBuried(card(buriedUntil: now), now: now),
        isFalse,
      );
      expect(
        isBuried(card(buriedUntil: now.add(const Duration(minutes: 1))), now: now),
        isTrue,
      );
    });
  });
}
