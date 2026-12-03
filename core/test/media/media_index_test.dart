import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

void main() {
  group('MediaIndex 宽度', () {
    test('未设置时返回 fallback（默认 1.0）', () {
      final idx = MediaIndex();
      expect(idx.widthOf('Attachments/a.png'), 1.0);
      expect(idx.widthOf('Attachments/a.png', fallback: 0.5), 0.5);
    });

    test('设置后可读回，并自动夹到 0.1–1.0', () {
      final idx = MediaIndex();
      idx.setWidth('a.png', 0.5);
      expect(idx.widthOf('a.png'), 0.5);

      idx.setWidth('b.png', 0.02);
      expect(idx.widthOf('b.png'), 0.1);

      idx.setWidth('c.png', 5);
      expect(idx.widthOf('c.png'), 1.0);
    });

    test('NaN 兜底为 1.0', () {
      final idx = MediaIndex();
      idx.setWidth('a.png', double.nan);
      expect(idx.widthOf('a.png'), 1.0);
    });
  });

  group('Live 配对', () {
    test('记录与读取', () {
      final idx = MediaIndex();
      expect(idx.liveVideoOf('Attachments/a.jpg'), isNull);
      idx.setLiveVideo('Attachments/a.jpg', 'Attachments/a.mp4');
      expect(idx.liveVideoOf('Attachments/a.jpg'), 'Attachments/a.mp4');
    });
  });

  group('remove / contains', () {
    test('删除后不再命中', () {
      final idx = MediaIndex();
      idx.setWidth('a.png', 0.25);
      idx.setLiveVideo('b.jpg', 'b.mp4');
      expect(idx.contains('a.png'), isTrue);

      idx.remove('a.png');
      expect(idx.contains('a.png'), isFalse);
      expect(idx.widthOf('a.png'), 1.0);

      idx.remove('b.jpg');
      expect(idx.liveVideoOf('b.jpg'), isNull);
    });

    test('删除不存在的 key 不报错', () {
      expect(() => MediaIndex().remove('nope'), returnsNormally);
    });
  });

  group('序列化', () {
    test('encode / decode 往返', () {
      final idx = MediaIndex();
      idx.setWidth('Attachments/a.png', 0.5);
      idx.setWidth('Attachments/b.mp4', 0.25);
      idx.setLiveVideo('Attachments/c.jpg', 'Attachments/c.mp4');

      final back = MediaIndex.decode(idx.encode());

      expect(back.widthOf('Attachments/a.png'), 0.5);
      expect(back.widthOf('Attachments/b.mp4'), 0.25);
      expect(back.liveVideoOf('Attachments/c.jpg'), 'Attachments/c.mp4');
    });

    test('空文本 / 坏 JSON 返回空索引', () {
      expect(MediaIndex.decode('').widths, isEmpty);
      expect(MediaIndex.decode('not json').widths, isEmpty);
      expect(MediaIndex.decode('[1,2,3]').widths, isEmpty);
    });

    test('缺字段 / 类型不对也容忍', () {
      final idx = MediaIndex.fromJson({
        'widths': {'a.png': '0.4', 'bad': 'xx'},
        'liveVideos': {'c.jpg': 123},
      });
      expect(idx.widthOf('a.png'), 0.4);
      expect(idx.widths.containsKey('bad'), isFalse);
      expect(idx.liveVideoOf('c.jpg'), isNull);
    });

    test('越界值从 JSON 读入时也被夹紧', () {
      final idx = MediaIndex.fromJson({
        'widths': {'a.png': 9, 'b.png': -3},
      });
      expect(idx.widthOf('a.png'), 1.0);
      expect(idx.widthOf('b.png'), 0.1);
    });

    test('toJson 结构符合约定', () {
      final idx = MediaIndex();
      idx.setWidth('a.png', 0.5);
      final json = idx.toJson();
      expect(json.keys, containsAll(['widths', 'liveVideos']));
      expect((json['widths'] as Map)['a.png'], 0.5);
    });
  });
}
