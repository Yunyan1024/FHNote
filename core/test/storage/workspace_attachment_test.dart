import 'dart:io';

import 'package:notecode_core/notecode_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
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

  group('ensureDirs', () {
    test('v1.4 只建根目录与 .notecode，不再预建业务目录', () async {
      expect(
        await Directory(p.join(tmp.path, '.notecode')).exists(),
        isTrue,
        reason: '.notecode 应存在',
      );
      for (final dir in [
        'Notes',
        'Databases',
        'Mindmaps',
        'Attachments',
      ]) {
        expect(
          await Directory(p.join(tmp.path, dir)).exists(),
          isFalse,
          reason: '$dir 不应预建',
        );
      }
    });

    test('重复调用不报错（幂等），附件目录仍按需创建', () async {
      await ws.ensureDirs();
      expect(await Directory(ws.metaDir).exists(), isTrue);
      expect(await Directory(ws.attachmentsRoot).exists(), isFalse);

      // 真正写附件时才建目录
      await ws.writeAttachment([1, 2, 3], 'a.png');
      expect(await Directory(ws.attachmentsRoot).exists(), isTrue);
    });
  });

  group('copyAttachment', () {
    test('复制进 Attachments 并返回相对路径', () async {
      final src = File(p.join(tmp.path, 'src.png'));
      await src.writeAsBytes([1, 2, 3]);

      final rel = await ws.copyAttachment(src);

      expect(rel, 'Attachments/src.png');
      final copied = File(p.join(tmp.path, rel));
      expect(await copied.exists(), isTrue);
      expect(await copied.readAsBytes(), [1, 2, 3]);
      // 原文件保留
      expect(await src.exists(), isTrue);
    });

    test('重名自动追加序号', () async {
      final src = File(p.join(tmp.path, 'a.png'));
      await src.writeAsBytes([1]);

      final first = await ws.copyAttachment(src);
      final second = await ws.copyAttachment(src);
      final third = await ws.copyAttachment(src);

      expect(first, 'Attachments/a.png');
      expect(second, 'Attachments/a-1.png');
      expect(third, 'Attachments/a-2.png');
      expect(await File(p.join(tmp.path, third)).exists(), isTrue);
    });

    test('可指定目标文件名', () async {
      final src = File(p.join(tmp.path, 'raw.bin'));
      await src.writeAsBytes([9]);
      final rel = await ws.copyAttachment(src, name: 'photo.jpg');
      expect(rel, 'Attachments/photo.jpg');
    });

    test('文件名里的路径分隔符被清洗', () async {
      final src = File(p.join(tmp.path, 'x.png'));
      await src.writeAsBytes([7]);
      final rel = await ws.copyAttachment(src, name: '../evil.png');
      expect(rel, 'Attachments/evil.png');
      expect(rel.contains('..'), isFalse);
    });

    test('自动创建附件目录（工作区尚未建目录时）', () async {
      final fresh = Workspace(p.join(tmp.path, 'fresh'));
      final src = File(p.join(tmp.path, 'n.png'));
      await src.writeAsBytes([5]);
      final rel = await fresh.copyAttachment(src);
      expect(await File(p.join(fresh.rootPath, rel)).exists(), isTrue);
    });
  });

  group('writeAttachment', () {
    test('写入字节并返回相对路径', () async {
      final rel = await ws.writeAttachment([4, 5, 6], 'b.png');
      expect(rel, 'Attachments/b.png');
      expect(await File(p.join(tmp.path, rel)).readAsBytes(), [4, 5, 6]);
    });
  });

  group('listAttachments', () {
    test('空目录返回空列表', () async {
      expect(await ws.listAttachments(), isEmpty);
    });

    test('只看文件，跳过隐藏文件，按名称排序', () async {
      await ws.writeAttachment([1], 'b.png');
      await ws.writeAttachment([1], 'a.png');
      await File(p.join(ws.attachmentsRoot, '.hidden')).writeAsString('x');

      final list = await ws.listAttachments();
      expect(list, ['Attachments/a.png', 'Attachments/b.png']);
    });

    test('附件目录不存在时返回空列表', () async {
      final fresh = Workspace(p.join(tmp.path, 'nope'));
      expect(await fresh.listAttachments(), isEmpty);
    });
  });

  group('attachmentExists / deleteAttachment', () {
    test('存在性判断与删除', () async {
      final rel = await ws.writeAttachment([1], 'c.png');
      expect(await ws.attachmentExists(rel), isTrue);
      expect(await ws.deleteAttachment(rel), isTrue);
      expect(await ws.attachmentExists(rel), isFalse);
      // 再删一次返回 false，不抛错
      expect(await ws.deleteAttachment(rel), isFalse);
    });
  });

  group('attachmentAbsPath', () {
    test('相对路径拼成绝对路径', () {
      expect(
        ws.attachmentAbsPath('Attachments/x.png'),
        p.join(tmp.path, 'Attachments/x.png'),
      );
    });

    test('已是绝对路径则原样返回', () {
      const abs = '/tmp/already/abs.png';
      expect(ws.attachmentAbsPath(abs), abs);
    });
  });
}
