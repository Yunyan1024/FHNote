import 'package:notecode_core/src/fsrs/card_index.dart';
import 'package:notecode_core/src/fsrs/fsrs.dart';
import 'package:test/test.dart';

void main() {
  CardInfo card(String id, {String deck = '英语', CardState state = CardState.newCard}) {
    return CardInfo(
      id: id,
      type: CardType.basic,
      deck: deck,
      source: 'Notes/$id.md',
      state: state,
    );
  }

  group('CardInfo - 序列化', () {
    test('toJson / fromJson round-trip', () {
      final c = CardInfo(
        id: 'abc',
        type: CardType.cloze,
        deck: '英语',
        source: 'Notes/单词.md',
        anchor: '3',
        state: CardState.review,
        stability: 12.5,
        difficulty: 4.2,
        due: DateTime(2026, 1, 15, 10, 30),
        reps: 5,
        lapses: 2,
        tags: ['生活'],
      );
      final r = CardInfo.fromJson(c.toJson());
      expect(r.id, 'abc');
      expect(r.type, CardType.cloze);
      expect(r.deck, '英语');
      expect(r.source, 'Notes/单词.md');
      expect(r.anchor, '3');
      expect(r.state, CardState.review);
      expect(r.stability, 12.5);
      expect(r.difficulty, 4.2);
      expect(r.due, DateTime(2026, 1, 15, 10, 30));
      expect(r.reps, 5);
      expect(r.lapses, 2);
      expect(r.tags, ['生活']);
    });

    test('syncFromFsrs 同步状态', () {
      final info = card('x');
      final fsrs = FsrsCard(id: 'x', state: CardState.review, stability: 20, difficulty: 3);
      info.syncFromFsrs(fsrs);
      expect(info.state, CardState.review);
      expect(info.stability, 20);
      expect(info.difficulty, 3);
    });
  });

  group('CardIndex - 基础管理', () {
    test('addCard 与 cardById', () {
      final idx = CardIndex();
      idx.addCard(card('a'));
      idx.addCard(card('b'));
      expect(idx.cards.length, 2);
      expect(idx.cardById('a'), isNotNull);
      expect(idx.cardById('nope'), isNull);
    });

    test('deckNames 去重排序', () {
      final idx = CardIndex();
      idx.addCard(card('a', deck: '英语'));
      idx.addCard(card('b', deck: '读书'));
      idx.addCard(card('c', deck: '英语'));
      // 按 Unicode 码点排序：英(U+82F1) < 读(U+8BFB)
      expect(idx.deckNames(), ['英语', '读书']);
    });

    test('deckStats 统计三种状态', () {
      final idx = CardIndex();
      idx.addCard(card('n1', state: CardState.newCard));
      idx.addCard(card('l1', state: CardState.learning));
      idx.addCard(card('r1', state: CardState.review));
      idx.addCard(card('r2', state: CardState.review));
      idx.addCard(card('other', deck: '读书', state: CardState.newCard));

      final stats = idx.deckStats('英语');
      expect(stats.newCount, 1);
      expect(stats.learningCount, 1);
      expect(stats.reviewCount, 2);
    });

    test('removeCard 同时清理绑定引用', () {
      final idx = CardIndex();
      idx.addCard(card('a'));
      idx.addCard(card('b'));
      idx.addCard(card('c'));
      idx.bind(BindingType.group, ['a', 'b']);
      idx.removeCard('a');
      expect(idx.cardById('a'), isNull);
      // 绑定只剩 1 张卡，应被清理
      expect(idx.bindings, isEmpty);
    });
  });

  group('CardIndex - 序列化', () {
    test('encode / decode round-trip', () {
      final idx = CardIndex();
      idx.addCard(CardInfo(
        id: 'a',
        type: CardType.basic,
        deck: '英语',
        source: 'Notes/a.md',
        state: CardState.review,
        stability: 8,
        difficulty: 5,
      ));
      idx.addCard(CardInfo(
        id: 'b',
        type: CardType.cloze,
        deck: '英语',
        source: 'Notes/b.md',
      ));
      idx.bind(BindingType.group, ['a', 'b'], name: '组1');

      final restored = CardIndex.decode(idx.encode());
      expect(restored.cards.length, 2);
      expect(restored.bindings.length, 1);
      expect(restored.bindings[0].type, BindingType.group);
      expect(restored.bindings[0].name, '组1');
    });
  });

  group('CardIndex - 绑定', () {
    test('bind 少于 2 张卡抛错', () {
      final idx = CardIndex();
      idx.addCard(card('a'));
      expect(() => idx.bind(BindingType.group, ['a']), throwsArgumentError);
    });

    test('bind 不存在的卡抛错', () {
      final idx = CardIndex();
      idx.addCard(card('a'));
      expect(() => idx.bind(BindingType.group, ['a', 'ghost']),
          throwsArgumentError);
    });

    test('三种绑定类型', () {
      final idx = CardIndex();
      idx.addCard(card('a'));
      idx.addCard(card('b'));
      idx.addCard(card('c'));
      idx.bind(BindingType.group, ['a', 'b']);
      idx.bind(BindingType.link, ['b', 'c']);
      idx.bind(BindingType.merge, ['a', 'b', 'c']);
      expect(idx.bindings.length, 3);
      expect(idx.bindings[0].type, BindingType.group);
      expect(idx.bindings[1].type, BindingType.link);
      expect(idx.bindings[2].type, BindingType.merge);
    });

    test('relatedCardIds 按类型查找关联卡', () {
      final idx = CardIndex();
      idx.addCard(card('a'));
      idx.addCard(card('b'));
      idx.addCard(card('c'));
      idx.bind(BindingType.group, ['a', 'b']);
      idx.bind(BindingType.link, ['b', 'c']);

      final groupRelated = idx.relatedCardIds('a', BindingType.group);
      expect(groupRelated, ['b']);

      final linkRelated = idx.relatedCardIds('b', BindingType.link);
      expect(linkRelated, ['c']);

      // a 没有 link 绑定
      expect(idx.relatedCardIds('a', BindingType.link), isEmpty);
    });

    test('bindingsOf 返回卡参与的所有绑定', () {
      final idx = CardIndex();
      idx.addCard(card('a'));
      idx.addCard(card('b'));
      idx.addCard(card('c'));
      idx.bind(BindingType.group, ['a', 'b']);
      idx.bind(BindingType.merge, ['a', 'c']);
      final bs = idx.bindingsOf('a');
      expect(bs.length, 2);
    });

    test('unbindCard 解绑', () {
      final idx = CardIndex();
      idx.addCard(card('a'));
      idx.addCard(card('b'));
      idx.addCard(card('c'));
      idx.bind(BindingType.group, ['a', 'b']);
      idx.bind(BindingType.merge, ['a', 'c']);
      idx.unbindCard('a');
      expect(idx.bindings, isEmpty);
    });
  });
}
