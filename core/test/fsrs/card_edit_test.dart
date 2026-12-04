import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

void main() {
  late CardIndex index;
  late CardService service;

  setUp(() {
    index = CardIndex();
    service = CardService(index: index);
  });

  CardInfo newCard({String deck = '默认'}) => service.createCard(
        type: CardType.basic,
        deck: deck,
        source: 'Notes/a.md',
        anchor: '正面|||背面',
      );

  group('复习队列可用性', () {
    test('普通卡可复习', () {
      final c = newCard();
      expect(service.isDue(c), isTrue);
      expect(service.isSuspended(c.id), isFalse);
    });

    test('暂停后不进队列，恢复后回来', () {
      final c = newCard();
      expect(service.setSuspended(c.id, true), isTrue);
      expect(c.suspended, isTrue);
      expect(service.isSuspended(c.id), isTrue);
      expect(service.isDue(c), isFalse);

      expect(service.setSuspended(c.id, false), isTrue);
      expect(service.isDue(c), isTrue);
    });

    test('搁置到明天：今天不进队列，明天回来', () {
      final c = newCard();
      expect(service.buryCard(c.id), isTrue);
      expect(c.buriedUntil, isNotNull);
      expect(service.isDue(c), isFalse);

      // 明天（用伪造时间验证）
      final tomorrow = DateTime.now().add(const Duration(days: 2));
      expect(service.isDue(c, now: tomorrow), isTrue);

      expect(service.unburyCard(c.id), isTrue);
      expect(c.buriedUntil, isNull);
      expect(service.isDue(c), isTrue);
    });

    test('卡片不存在时返回 false', () {
      expect(service.setSuspended('nope', true), isFalse);
      expect(service.buryCard('nope'), isFalse);
      expect(service.unburyCard('nope'), isFalse);
      expect(service.moveToDeck('nope', 'x'), isFalse);
      expect(service.updateAnchor('nope', 'x'), isFalse);
      expect(service.updateTags('nope', const ['x']), isFalse);
      expect(service.previewIntervals('nope'), isEmpty);
    });
  });

  group('卡片编辑', () {
    test('移动卡组', () {
      final c = newCard(deck: '默认');
      expect(service.moveToDeck(c.id, '英语'), isTrue);
      expect(index.cardById(c.id)!.deck, '英语');
      expect(index.deckNames(), contains('英语'));
    });

    test('空卡组名不生效', () {
      final c = newCard();
      expect(service.moveToDeck(c.id, '   '), isFalse);
      expect(c.deck, '默认');
    });

    test('改内容（锚点）', () {
      final c = newCard();
      expect(service.updateAnchor(c.id, '新正面|||新背面'), isTrue);
      expect(c.anchor, '新正面|||新背面');
    });

    test('改标签', () {
      final c = newCard();
      expect(service.updateTags(c.id, const ['英语', '语法']), isTrue);
      expect(c.tags, ['英语', '语法']);
      // 传进去的列表是拷贝，外部再改不影响卡片
      final mine = ['A'];
      service.updateTags(c.id, mine);
      mine.add('B');
      expect(c.tags, ['A']);
    });

    test('编辑与暂停状态能落盘再读回', () {
      final c = newCard();
      service.moveToDeck(c.id, '英语');
      service.updateTags(c.id, const ['标签']);
      service.setSuspended(c.id, true);
      service.buryCard(c.id);

      final restored = CardIndex.decode(index.encode());
      final back = restored.cardById(c.id)!;
      expect(back.deck, '英语');
      expect(back.tags, ['标签']);
      expect(back.suspended, isTrue);
      expect(back.buriedUntil, isNotNull);
    });

    test('旧数据（没有 suspended/buriedUntil）读回来是默认值', () {
      final json = {
        'cards': [
          {
            'id': 'c1',
            'type': 'basic',
            'deck': '默认',
            'source': 'Notes/a.md',
            'anchor': 'Q|||A',
            'state': 'newCard',
            'stability': 0,
            'difficulty': 0,
            'reps': 0,
            'lapses': 0,
          }
        ],
        'bindings': <dynamic>[],
        'decks': ['默认'],
      };
      final back = CardIndex.fromJson(json);
      final card = back.cardById('c1')!;
      expect(card.suspended, isFalse);
      expect(card.buriedUntil, isNull);
      expect(card.anchor, 'Q|||A');
    });
  });

  group('下次间隔预览', () {
    test('四档都有值，且 简单 > 重来', () {
      final c = newCard();
      final preview = service.previewIntervals(c.id);
      expect(preview.keys, containsAll(Rating.values));
      final again = preview[Rating.again]!;
      final easy = preview[Rating.easy]!;
      expect(easy, greaterThan(again));
      for (final v in preview.values) {
        expect(v.isNegative, isFalse);
      }
    });

    test('复习过的卡：间隔随评分变长（重来 < 良好 < 简单）', () {
      final c = newCard();
      // 先毕业成复习卡，间隔才有天级差异
      service.review(c.id, Rating.easy);
      service.review(c.id, Rating.easy);

      final preview = service.previewIntervals(c.id);
      expect(preview[Rating.again]!, lessThan(preview[Rating.good]!));
      expect(preview[Rating.good]!, lessThan(preview[Rating.easy]!));
    });

    test('预览不改卡片状态', () {
      final c = newCard();
      final before = c.state;
      final due = c.due;
      final reps = c.reps;
      service.previewIntervals(c.id);
      expect(c.state, before);
      expect(c.due, due);
      expect(c.reps, reps);
    });
  });
}
