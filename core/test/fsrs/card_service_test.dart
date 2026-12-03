import 'package:notecode_core/src/fsrs/card_index.dart';
import 'package:notecode_core/src/fsrs/card_service.dart';
import 'package:notecode_core/src/fsrs/fsrs.dart';
import 'package:test/test.dart';

void main() {
  group('CardService - 制卡', () {
    test('createCard 生成卡并加入索引', () {
      final service = CardService(index: CardIndex());
      final card = service.createCard(
        type: CardType.basic,
        deck: '英语',
        source: 'Notes/a.md',
        id: 'fixed-1',
      );
      expect(card.id, 'fixed-1');
      expect(card.deck, '英语');
      expect(service.index.cardById('fixed-1'), isNotNull);
    });

    test('createCardsFromCandidates 批量制卡', () {
      final service = CardService(index: CardIndex());
      final cards = service.createCardsFromCandidates(
        source: 'Notes/todo.md',
        deck: '默认',
        candidates: [('笔记选段制卡', 'cloze'), ('最优参数', 'cloze')],
      );
      expect(cards.length, 2);
      expect(cards[0].type, CardType.cloze);
      expect(service.index.cards.length, 2);
    });
  });

  group('CardService - 复习', () {
    test('复习新卡后状态更新', () {
      final service = CardService(index: CardIndex());
      final card = service.createCard(
        type: CardType.basic,
        deck: '英语',
        source: 'x',
        id: 'c1',
      );
      final log = service.review('c1', Rating.good);
      expect(log.state, CardState.review);
      expect(card.state, CardState.review);
      expect(card.reps, 1);
    });

    test('复习不存在的卡抛错', () {
      final service = CardService(index: CardIndex());
      expect(() => service.review('ghost', Rating.good), throwsArgumentError);
    });

    test('连续复习后稳定性增长、间隔变大', () {
      final service = CardService(index: CardIndex());
      final card = service.createCard(
        type: CardType.basic,
        deck: '英语',
        source: 'x',
        id: 'c1',
      );
      final log1 = service.review('c1', Rating.good);
      final s1 = log1.card.scheduledDays;
      final log2 = service.review(
        'c1',
        Rating.easy,
        now: DateTime.now().add(Duration(days: log1.card.scheduledDays.round())),
      );
      expect(log2.card.scheduledDays, greaterThan(s1));
    });
  });

  group('CardService - 卡组与绑定', () {
    test('deckNames 与 deckStats', () {
      final service = CardService(index: CardIndex());
      service.createCard(type: CardType.basic, deck: '英语', source: 'x');
      service.createCard(type: CardType.basic, deck: '英语', source: 'y');
      service.createCard(type: CardType.basic, deck: '读书', source: 'z');
      expect(service.deckNames(), containsAll(['英语', '读书']));
      expect(service.deckStats('英语').newCount, 2);
      expect(service.deckStats('读书').newCount, 1);
    });

    test('bind 与 relatedCards', () {
      final service = CardService(index: CardIndex());
      service.createCard(type: CardType.basic, deck: 'd', source: 'a', id: 'a');
      service.createCard(type: CardType.basic, deck: 'd', source: 'b', id: 'b');
      service.createCard(type: CardType.basic, deck: 'd', source: 'c', id: 'c');
      service.bind(BindingType.group, ['a', 'b']);
      expect(service.relatedCards('a', BindingType.group), ['b']);
      expect(service.relatedCards('c', BindingType.group), isEmpty);
    });

    test('deleteCard 移除卡', () {
      final service = CardService(index: CardIndex());
      service.createCard(type: CardType.basic, deck: 'd', source: 'a', id: 'a');
      service.deleteCard('a');
      expect(service.index.cardById('a'), isNull);
    });
  });
}
