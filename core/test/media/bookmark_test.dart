import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

void main() {
  group('VideoBookmark', () {
    test('序列化往返', () {
      const b = VideoBookmark(time: Duration(seconds: 83), name: '重点');
      final back = VideoBookmark.fromJson(b.toJson());
      expect(back.time, const Duration(seconds: 83));
      expect(back.name, '重点');
    });

    test('缺字段 / 负数容错', () {
      final b = VideoBookmark.fromJson({'timeMs': -5});
      expect(b.time, Duration.zero);
      expect(b.name, '');
    });

    test('时间文本', () {
      expect(const VideoBookmark(time: Duration.zero, name: '').label, '0:00');
      expect(
        const VideoBookmark(time: Duration(seconds: 83), name: '').label,
        '1:23',
      );
      expect(
        const VideoBookmark(time: Duration(minutes: 12, seconds: 5), name: '')
            .label,
        '12:05',
      );
    });
  });

  group('BookmarkIndex', () {
    test('add 后按时间排序', () {
      final idx = BookmarkIndex();
      idx.add('v.mp4', const VideoBookmark(time: Duration(seconds: 30), name: 'b'));
      idx.add('v.mp4', const VideoBookmark(time: Duration(seconds: 10), name: 'a'));
      final list = idx.forUrl('v.mp4');
      expect(list.map((b) => b.time.inSeconds), [10, 30]);
    });

    test('同一时间点只保留一个', () {
      final idx = BookmarkIndex();
      idx.add('v.mp4', const VideoBookmark(time: Duration(seconds: 10), name: 'a'));
      idx.add('v.mp4', const VideoBookmark(time: Duration(seconds: 10), name: 'b'));
      expect(idx.forUrl('v.mp4'), hasLength(1));
      expect(idx.forUrl('v.mp4').single.name, 'b');
    });

    test('rename / removeAt', () {
      final idx = BookmarkIndex();
      idx.add('v.mp4', const VideoBookmark(time: Duration(seconds: 10), name: 'a'));
      idx.add('v.mp4', const VideoBookmark(time: Duration(seconds: 20), name: 'b'));

      idx.rename('v.mp4', 0, '新名字');
      expect(idx.forUrl('v.mp4').first.name, '新名字');

      idx.removeAt('v.mp4', 0);
      expect(idx.forUrl('v.mp4'), hasLength(1));
      expect(idx.forUrl('v.mp4').single.name, 'b');

      // 越界不报错
      idx.removeAt('v.mp4', 99);
      idx.rename('v.mp4', 99, 'x');
      expect(idx.forUrl('v.mp4'), hasLength(1));
    });

    test('不同视频互不影响', () {
      final idx = BookmarkIndex();
      idx.add('a.mp4', const VideoBookmark(time: Duration(seconds: 1), name: 'a'));
      idx.add('b.mp4', const VideoBookmark(time: Duration(seconds: 2), name: 'b'));
      expect(idx.forUrl('a.mp4'), hasLength(1));
      expect(idx.forUrl('b.mp4'), hasLength(1));
      idx.removeUrl('a.mp4');
      expect(idx.forUrl('a.mp4'), isEmpty);
      expect(idx.forUrl('b.mp4'), hasLength(1));
    });

    test('setForUrl 空列表会删掉该视频', () {
      final idx = BookmarkIndex();
      idx.add('a.mp4', const VideoBookmark(time: Duration(seconds: 1), name: 'a'));
      idx.setForUrl('a.mp4', []);
      expect(idx.forUrl('a.mp4'), isEmpty);
      expect(idx.byUrl.containsKey('a.mp4'), isFalse);
    });

    test('encode / decode 往返', () {
      final idx = BookmarkIndex();
      idx.add('a.mp4', const VideoBookmark(time: Duration(seconds: 12), name: '开头'));
      idx.add('a.mp4', const VideoBookmark(time: Duration(seconds: 60), name: '结尾'));

      final back = BookmarkIndex.decode(idx.encode());
      final list = back.forUrl('a.mp4');
      expect(list, hasLength(2));
      expect(list.first.label, '0:12');
      expect(list.last.name, '结尾');
    });

    test('坏数据 / 空文本容错', () {
      expect(BookmarkIndex.decode('').byUrl, isEmpty);
      expect(BookmarkIndex.decode('not json').byUrl, isEmpty);
      expect(BookmarkIndex.decode('[]').byUrl, isEmpty);
      final idx = BookmarkIndex.fromJson({
        'a.mp4': [
          {'timeMs': 1000, 'name': 'x'},
          {'timeMs': 1000, 'name': 'dup'},
          {'bad': true},
          'not-a-map',
        ],
        'b.mp4': 'wrong-type',
      });
      expect(idx.forUrl('a.mp4'), hasLength(2)); // 1 正常 + 1 缺字段，重复时间被去掉
      expect(idx.forUrl('b.mp4'), isEmpty);
    });
  });
}
