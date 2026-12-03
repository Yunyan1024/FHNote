import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

void main() {
  group('Occlusion', () {
    test('序列化往返', () {
      const o = Occlusion(x: 0.1, y: 0.2, w: 0.3, h: 0.4);
      final back = Occlusion.fromJson(o.toJson());
      expect(back, o);
    });

    test('越界坐标被夹紧', () {
      final o = Occlusion.fromJson({'x': 0.9, 'y': -0.5, 'w': 0.5, 'h': 2});
      expect(o.x, 0.9);
      expect(o.y, 0.0);
      expect(o.w, closeTo(0.1, 1e-9)); // 0.9 + 0.5 超界 → 收到 0.1
      expect(o.h, 1.0);
    });

    test('缺字段按 0 处理', () {
      final o = Occlusion.fromJson({});
      expect(o.x, 0);
      expect(o.y, 0);
      expect(o.w, 0);
      expect(o.h, 0);
    });
  });

  group('CardInfo 遮挡字段', () {
    test('带遮挡与图片的卡可以往返', () {
      final card = CardInfo(
        id: 'c1',
        type: CardType.occlusion,
        deck: '默认',
        source: 'Notes/a.md',
        image: 'Attachments/pic.png',
        occlusion: const Occlusion(x: 0.1, y: 0.2, w: 0.3, h: 0.2),
      );
      final back = CardInfo.fromJson(card.toJson());
      expect(back.type, CardType.occlusion);
      expect(back.image, 'Attachments/pic.png');
      expect(back.occlusion, const Occlusion(x: 0.1, y: 0.2, w: 0.3, h: 0.2));
    });

    test('旧数据（没有 occlusion / image 字段）仍能解析', () {
      final old = {
        'id': 'c2',
        'type': 'cloze',
        'deck': '默认',
        'source': 'Notes/a.md',
        'state': 'new',
        'stability': 0,
        'difficulty': 0,
        'reps': 0,
        'lapses': 0,
      };
      final card = CardInfo.fromJson(old);
      expect(card.occlusion, isNull);
      expect(card.image, isNull);
      expect(card.toJson().containsKey('occlusion'), isFalse);
    });

    test('occlusion 字段类型不对时忽略', () {
      final card = CardInfo.fromJson({
        'id': 'c3',
        'type': 'basic',
        'occlusion': 'not-a-map',
      });
      expect(card.occlusion, isNull);
    });

    test('cardTypeFromString 识别 occlusion', () {
      expect(cardTypeFromString('occlusion'), CardType.occlusion);
      expect(cardTypeToString(CardType.occlusion), 'occlusion');
    });
  });

  group('CardService.createCard 遮挡参数', () {
    test('建卡时写入遮挡框与图片', () {
      final index = CardIndex();
      final service = CardService(index: index);
      final card = service.createCard(
        type: CardType.occlusion,
        deck: '默认',
        source: 'Notes/a.md',
        image: 'Attachments/pic.png',
        occlusion: const Occlusion(x: 0.2, y: 0.3, w: 0.1, h: 0.1),
      );

      expect(index.cards, hasLength(1));
      expect(index.deckStats('默认').newCount, 1);
      expect(card.occlusion!.x, 0.2);
      expect(card.image, 'Attachments/pic.png');

      // 编码后再解码仍然保留
      final decoded = CardIndex.decode(index.encode());
      final back = decoded.cards.single;
      expect(back.occlusion, card.occlusion);
      expect(back.image, 'Attachments/pic.png');
    });
  });
}
