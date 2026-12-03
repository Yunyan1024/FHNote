import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

void main() {
  group('LiveDetector（同名配对视频）', () {
    /// 用集合模拟文件系统。
    LiveDetector detectorWith(Set<String> files) =>
        LiveDetector(exists: (p) => files.contains(p));

    test('同目录同名 mp4 视为 Live 配对', () {
      final files = {'/tmp/pics/IMG_001.jpg', '/tmp/pics/IMG_001.mp4'};
      final d = detectorWith(files);
      expect(d.pairedVideoOf('/tmp/pics/IMG_001.jpg'), '/tmp/pics/IMG_001.mp4');
      expect(d.isLive('/tmp/pics/IMG_001.jpg'), isTrue);
    });

    test('mov / m4v 也能识别', () {
      final mov = {'/a/x.png', '/a/x.mov'};
      expect(
        detectorWith(mov).pairedVideoOf('/a/x.png'),
        '/a/x.mov',
      );
      final m4v = {'/a/y.heic', '/a/y.m4v'};
      expect(
        detectorWith(m4v).pairedVideoOf('/a/y.heic'),
        '/a/y.m4v',
      );
    });

    test('优先 mp4，其次 mov', () {
      final files = {'/a/p.jpg', '/a/p.mp4', '/a/p.mov'};
      expect(detectorWith(files).pairedVideoOf('/a/p.jpg'), '/a/p.mp4');
    });

    test('大写扩展名也能识别', () {
      final files = {'/a/p.jpg', '/a/p.MP4'};
      expect(detectorWith(files).pairedVideoOf('/a/p.jpg'), '/a/p.MP4');
    });

    test('没有配对视频时返回 null（普通图片不是 Live）', () {
      final files = {'/a/p.jpg', '/a/p.png'};
      final d = detectorWith(files);
      expect(d.pairedVideoOf('/a/p.jpg'), isNull);
      expect(d.isLive('/a/p.jpg'), isFalse);
    });

    test('不同目录的同名视频不算配对', () {
      final files = {'/a/p.jpg', '/b/p.mp4'};
      expect(detectorWith(files).pairedVideoOf('/a/p.jpg'), isNull);
    });

    test('名字只差后缀的视频不算配对', () {
      final files = {'/a/p.jpg', '/a/p2.mp4', '/a/pp.mp4'};
      expect(detectorWith(files).pairedVideoOf('/a/p.jpg'), isNull);
    });

    test('相对路径（无目录）识别', () {
      final files = {'p.jpg', 'p.mp4'};
      expect(detectorWith(files).pairedVideoOf('p.jpg'), 'p.mp4');
    });

    test('非图片路径不会去找配对视频', () {
      final files = {'/a/v.mp4', '/a/v.mov'};
      expect(detectorWith(files).pairedVideoOf('/a/v.mp4'), isNull);
    });

    test('便捷函数 findLivePairVideo', () {
      final files = {'Attachments/a.jpg', 'Attachments/a.mp4'};
      expect(
        findLivePairVideo('Attachments/a.jpg', exists: files.contains),
        'Attachments/a.mp4',
      );
      expect(
        findLivePairVideo('Attachments/b.jpg', exists: files.contains),
        isNull,
      );
    });

    test('isLivePair 与 detector 结论一致', () {
      const image = 'Attachments/p.jpg';
      const video = 'Attachments/p.mp4';
      expect(isLivePair(image, video), isTrue);
      expect(
        LiveDetector(exists: (p) => p == video).pairedVideoOf(image),
        video,
      );
    });
  });
}
