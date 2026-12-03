import 'package:notecode_core/src/fsrs/card_index.dart';
import 'package:notecode_core/src/fsrs/card_service.dart';
import 'package:test/test.dart';

void main() {
  group('CardIndex - 空卡组登记', () {
    test('addDeck 建空卡组：deckNames 包含且统计全 0', () {
      final index = CardIndex();
      final ok = index.addDeck('英语');
      expect(ok, isTrue);
      expect(index.deckNames(), contains('英语'));
      final stats = index.deckStats('英语');
      expect(stats.newCount, 0);
      expect(stats.learningCount, 0);
      expect(stats.reviewCount, 0);
    });

    test('addDeck 重名返回 false', () {
      final index = CardIndex()..addDeck('英语');
      expect(index.addDeck('英语'), isFalse);
      expect(index.deckNames().where((d) => d == '英语').length, 1);
    });

    test('addDeck 空名返回 false', () {
      final index = CardIndex();
      expect(index.addDeck(''), isFalse);
      expect(index.addDeck('   '), isFalse);
      expect(index.deckNames(), isEmpty);
    });

    test('removeDeck 只删登记，不影响由卡片反推的卡组', () {
      final index = CardIndex();
      index.addDeck('空组');
      index.addCard(CardInfo(id: 'c1', type: CardType.basic, deck: '空组', source: 'x'));
      index.removeDeck('空组');
      // 组内仍有卡片，反推仍显示
      expect(index.deckNames(), contains('空组'));
    });

    test('deckNames 为登记表与卡片反推的并集', () {
      final index = CardIndex();
      index.addDeck('手动组');
      index.addCard(CardInfo(id: 'c1', type: CardType.basic, deck: '自动组', source: 'x'));
      final names = index.deckNames();
      expect(names, containsAll(['手动组', '自动组']));
    });

    test('toJson/fromJson 往返保留 decks', () {
      final index = CardIndex()..addDeck('英语');
      final restored = CardIndex.fromJson(index.toJson());
      expect(restored.deckNames(), contains('英语'));
      expect(restored.decks, contains('英语'));
    });

    test('旧数据（无 decks 字段）仍可解析', () {
      final index = CardIndex.fromJson(<String, dynamic>{
        'cards': <Map<String, dynamic>>[],
        'bindings': <Map<String, dynamic>>[],
      });
      expect(index.deckNames(), isEmpty);
      expect(index.decks, isEmpty);
    });
  });

  group('CardService - 新建卡组', () {
    test('addDeck 透传 index', () {
      final service = CardService(index: CardIndex());
      expect(service.addDeck('英语'), isTrue);
      expect(service.deckNames(), contains('英语'));
    });
  });
}
