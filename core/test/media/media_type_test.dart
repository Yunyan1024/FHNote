import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

void main() {
  group('mediaKindOf', () {
    test('常见图片扩展名识别为 image', () {
      for (final f in [
        'a.png',
        'b.JPG',
        'c.jpeg',
        'd.gif',
        'e.webp',
        'f.heic'
      ]) {
        expect(mediaKindOf(f), MediaKind.image, reason: f);
        expect(isImagePath(f), isTrue, reason: f);
      }
    });

    test('常见视频扩展名识别为 video', () {
      for (final f in ['a.mp4', 'b.MOV', 'c.webm', 'd.m4v', 'e.mkv']) {
        expect(mediaKindOf(f), MediaKind.video, reason: f);
        expect(isVideoPath(f), isTrue, reason: f);
      }
    });

    test('其他文件识别为 other', () {
      expect(mediaKindOf('a.md'), MediaKind.other);
      expect(mediaKindOf('a.pdf'), MediaKind.other);
      expect(mediaKindOf('noext'), MediaKind.other);
      expect(isMediaPath('a.pdf'), isFalse);
    });

    test('媒体路径判断', () {
      expect(isMediaPath('Attachments/x.png'), isTrue);
      expect(isMediaPath('Attachments/x.mp4'), isTrue);
      expect(isMediaPath('Attachments/x.txt'), isFalse);
    });
  });

  group('isLivePair', () {
    test('同目录同名 jpg + mp4 是 Live 配对', () {
      expect(
        isLivePair('Attachments/IMG_001.jpg', 'Attachments/IMG_001.mp4'),
        isTrue,
      );
      expect(
        isLivePair('Attachments/IMG_001.HEIC', 'Attachments/IMG_001.mov'),
        isTrue,
      );
    });

    test('名字不同不是配对', () {
      expect(
        isLivePair('Attachments/IMG_001.jpg', 'Attachments/IMG_002.mp4'),
        isFalse,
      );
    });

    test('目录不同不是配对', () {
      expect(
        isLivePair('Attachments/IMG_001.jpg', 'Other/IMG_001.mp4'),
        isFalse,
      );
    });

    test('图片对图片 / 视频对视频不是配对', () {
      expect(isLivePair('a.jpg', 'b.jpg'), isFalse);
      expect(isLivePair('a.mp4', 'b.mp4'), isFalse);
    });

    test('带重名序号的配对', () {
      expect(
        isLivePair('Attachments/IMG_001-1.jpg', 'Attachments/IMG_001-1.mp4'),
        isTrue,
      );
    });
  });
}
