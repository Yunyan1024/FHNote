import 'dart:io';
import 'dart:math';

import 'package:image/image.dart' as img;
import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

/// 造一张噪声图（PNG 压不动，方便验证「重新编码变小」）。
img.Image makeNoise(int w, int h) {
  final r = Random(7);
  final im = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      im.setPixelRgb(x, y, r.nextInt(256), r.nextInt(256), r.nextInt(256));
    }
  }
  return im;
}

void main() {
  group('scanAttachments（引用统计）', () {
    test('被引用的附件记下引用它的笔记', () {
      final stats = scanAttachments(
        attachments: ['Attachments/a.png', 'Attachments/b.mp4'],
        noteBodies: {
          'Notes/1.md': '看这张 ![](Attachments/a.png)',
          'Notes/2.md': '也用了 Attachments/a.png',
        },
        sizeOf: (rel) => rel.endsWith('a.png') ? 100 : 200,
      );

      expect(stats, hasLength(2));
      final a = stats.firstWhere((s) => s.rel == 'Attachments/a.png');
      expect(a.referencedBy, ['Notes/1.md', 'Notes/2.md']);
      expect(a.referenceCount, 2);
      expect(a.orphan, isFalse);
      expect(a.size, 100);

      final b = stats.firstWhere((s) => s.rel == 'Attachments/b.mp4');
      expect(b.orphan, isTrue);
      expect(b.referencedBy, isEmpty);
    });

    test('孤儿附件与总占用', () {
      final stats = scanAttachments(
        attachments: [
          'Attachments/a.png',
          'Attachments/b.png',
          'Attachments/c.mp4',
        ],
        noteBodies: {'Notes/1.md': '![](Attachments/a.png)'},
        sizeOf: (rel) => switch (rel) {
          'Attachments/a.png' => 1000,
          'Attachments/b.png' => 2000,
          _ => 3000,
        },
      );

      expect(orphanAttachments(stats).map((s) => s.rel), [
        'Attachments/b.png',
        'Attachments/c.mp4',
      ]);
      expect(totalAttachmentSize(stats), 6000);
    });

    test('结果按路径排序，空附件列表返回空', () {
      final stats = scanAttachments(
        attachments: ['Attachments/z.png', 'Attachments/a.png'],
        noteBodies: const {},
      );
      expect(stats.map((s) => s.rel), [
        'Attachments/a.png',
        'Attachments/z.png',
      ]);
      expect(scanAttachments(attachments: const [], noteBodies: const {}),
          isEmpty);
    });

    test('只差名字前缀的路径不会误判引用', () {
      final stats = scanAttachments(
        attachments: ['Attachments/a.png'],
        noteBodies: {'Notes/1.md': '![](Attachments/a-1.png)'},
      );
      expect(stats.single.orphan, isTrue);
    });

    test('name / size 缺省', () {
      final stats = scanAttachments(
        attachments: ['Attachments/sub/x.png'],
        noteBodies: const {},
      );
      expect(stats.single.name, 'x.png');
      expect(stats.single.size, 0);
    });
  });

  group('formatBytes', () {
    test('常见单位', () {
      expect(formatBytes(0), '0 B');
      expect(formatBytes(820), '820 B');
      expect(formatBytes(1024), '1.0 KB');
      expect(formatBytes(1024 * 1024), '1.0 MB');
      expect(formatBytes(1024 * 1024 * 1024), '1.00 GB');
    });
  });

  group('isCompressibleImage', () {
    test('图片扩展名可压缩，视频不可', () {
      expect(isCompressibleImage('Attachments/a.png'), isTrue);
      expect(isCompressibleImage('Attachments/a.JPG'), isTrue);
      expect(isCompressibleImage('Attachments/a.webp'), isTrue);
      expect(isCompressibleImage('Attachments/a.gif'), isFalse);
      expect(isCompressibleImage('Attachments/a.mp4'), isFalse);
      expect(isCompressibleImage('Attachments/a.md'), isFalse);
    });
  });

  group('compressImageBytes', () {
    test('重新编码后变小且能解码', () {
      final original = img.encodePng(makeNoise(200, 200));
      final out = compressImageBytes(original, quality: 60, maxSide: 100);
      expect(out, isNotNull);
      expect(out!.length, lessThan(original.length));

      final decoded = img.decodeImage(out)!;
      expect(decoded.width, lessThanOrEqualTo(100));
      expect(decoded.height, lessThanOrEqualTo(100));
    });

    test('压缩后不会更小则返回 null', () {
      // 1x1 的 PNG 才几十字节，重新编码成 JPEG 只会更大
      final tiny = img.encodePng(img.Image(width: 1, height: 1));
      expect(compressImageBytes(tiny, quality: 80), isNull);
    });

    test('坏数据 / 空数据 / 非法质量返回 null', () {
      expect(compressImageBytes(const []), isNull);
      expect(compressImageBytes(List.filled(64, 7)), isNull);
      final png = img.encodePng(makeNoise(40, 40));
      expect(compressImageBytes(png, quality: 0), isNull);
      expect(compressImageBytes(png, quality: 101), isNull);
    });
  });

  group('Workspace 附件管理', () {
    late Directory tmp;
    late Workspace ws;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('notecode_att_');
      ws = Workspace(tmp.path);
      await ws.ensureDirs();
    });

    tearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    test('扫描：引用笔记 + 孤儿 + 真实大小', () async {
      final png = img.encodePng(makeNoise(30, 30));
      await ws.writeAttachment(png, 'used.png');
      await ws.writeAttachment(png, 'orphan.png');
      await ws.createNote('Notes/a.md', body: '![](Attachments/used.png)');

      final stats = await ws.scanAttachments();
      expect(stats, hasLength(2));
      final used = stats.firstWhere((s) => s.rel == 'Attachments/used.png');
      expect(used.referencedBy, ['Notes/a.md']);
      expect(used.size, greaterThan(0));

      final orphan = stats.firstWhere((s) => s.rel == 'Attachments/orphan.png');
      expect(orphan.orphan, isTrue);

      expect(totalAttachmentSize(stats),
          greaterThanOrEqualTo(png.length * 2));
      expect(orphanAttachments(stats).single.rel, 'Attachments/orphan.png');
    });

    test('删除孤儿附件后不再出现', () async {
      await ws.writeAttachment([1, 2, 3], 'x.bin');
      expect(await ws.listAttachments(), ['Attachments/x.bin']);
      expect(await ws.deleteAttachment('Attachments/x.bin'), isTrue);
      expect(await ws.listAttachments(), isEmpty);
      expect(await ws.deleteAttachment('Attachments/x.bin'), isFalse);
    });

    test('压缩图片附件：文件真的变小', () async {
      final big = img.encodePng(makeNoise(160, 160));
      await ws.writeAttachment(big, 'big.png');
      final before = File(ws.attachmentAbsPath('Attachments/big.png'));
      final beforeSize = await before.length();

      final ok = await ws.compressAttachment(
        'Attachments/big.png',
        quality: 55,
        maxSide: 80,
      );
      expect(ok, isTrue);

      final afterSize = await before.length();
      expect(afterSize, lessThan(beforeSize));
      // 压缩后仍然是能解码的图片
      expect(img.decodeImage(await before.readAsBytes()), isNotNull);
    });

    test('压缩非图片 / 不存在的附件返回 false', () async {
      await ws.writeAttachment([1, 2, 3], 'a.bin');
      expect(await ws.compressAttachment('Attachments/a.bin'), isFalse);
      expect(await ws.compressAttachment('Attachments/nope.png'), isFalse);
    });
  });
}
