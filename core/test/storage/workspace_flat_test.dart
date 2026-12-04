import 'dart:io';

import 'package:notecode_core/notecode_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  late Workspace ws;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('notecode_flat_');
    ws = Workspace(tmp.path);
    await ws.ensureDirs();
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  group('renameEntry', () {
    test('文件重命名保留扩展名', () async {
      await ws.createNote('a.md', body: 'x');
      final rel = await ws.renameEntry('a.md', '学习笔记');

      expect(rel, '学习笔记.md');
      expect(await File(p.join(tmp.path, '学习笔记.md')).exists(), isTrue);
      expect(await File(p.join(tmp.path, 'a.md')).exists(), isFalse);
    });

    test('用户输入带扩展名时不重复追加', () async {
      await ws.createNote('a.md', body: 'x');
      final rel = await ws.renameEntry('a.md', 'b.md');
      expect(rel, 'b.md');
    });

    test('重名自动加序号，不覆盖已有文件', () async {
      await ws.createNote('a.md', body: 'A');
      await ws.createNote('b.md', body: 'B');

      final rel = await ws.renameEntry('a.md', 'b');

      expect(rel, 'b (2).md');
      expect((await ws.readNote('b.md')).body, 'B');
      expect((await ws.readNote('b (2).md')).body, 'A');
    });

    test('文件夹重命名保留内部文件', () async {
      await ws.createNote('旧目录/a.md', body: 'x');
      final rel = await ws.renameEntry('旧目录', '新目录');

      expect(rel, '新目录');
      expect(await File(p.join(tmp.path, '新目录/a.md')).exists(), isTrue);
    });

    test('不存在时抛错', () async {
      expect(() => ws.renameEntry('nope.md', 'x'), throwsStateError);
    });

    test('空名字抛错', () async {
      await ws.createNote('a.md');
      expect(() => ws.renameEntry('a.md', '   '), throwsArgumentError);
    });
  });

  group('copyEntry', () {
    test('文件复制为「(副本)」且原文件保留', () async {
      await ws.createNote('a.md', body: '正文');
      final rel = await ws.copyEntry('a.md');

      expect(rel, 'a (副本).md');
      expect((await ws.readNote(rel)).body, '正文');
      expect(await ws.exists('a.md'), isTrue);
    });

    test('连续复制追加序号', () async {
      await ws.createNote('a.md', body: 'x');
      final first = await ws.copyEntry('a.md');
      final second = await ws.copyEntry('a.md');

      expect(first, 'a (副本).md');
      expect(second, 'a (副本 2).md');
      expect(await ws.exists(first), isTrue);
      expect(await ws.exists(second), isTrue);
    });

    test('文件夹递归复制', () async {
      await ws.createNote('项目/一.md', body: '1');
      await ws.createNote('项目/子/二.md', body: '2');

      final rel = await ws.copyEntry('项目');

      expect(rel, '项目 (副本)');
      expect(await ws.exists('项目 (副本)/一.md'), isTrue);
      expect(await ws.exists('项目 (副本)/子/二.md'), isTrue);
      expect((await ws.readNote('项目 (副本)/子/二.md')).body, '2');
    });
  });

  group('migrateNotesToRoot', () {
    test('把 Notes/ 里的文件与文件夹搬到根目录并删除空目录', () async {
      await ws.createNote('Notes/a.md', body: 'A');
      await ws.createNote('Notes/目录/b.md', body: 'B');

      final moved = await ws.migrateNotesToRoot();

      expect(moved.toSet(), {'a.md', '目录'});
      expect(await ws.exists('a.md'), isTrue);
      expect(await ws.exists('目录/b.md'), isTrue);
      expect(await Directory(p.join(tmp.path, 'Notes')).exists(), isFalse);
    });

    test('重名时加序号，不覆盖根目录已有文件', () async {
      await ws.createNote('a.md', body: '根目录');
      await ws.createNote('Notes/a.md', body: '旧笔记');

      final moved = await ws.migrateNotesToRoot();

      expect(moved, ['a (2).md']);
      expect((await ws.readNote('a.md')).body, '根目录');
      expect((await ws.readNote('a (2).md')).body, '旧笔记');
    });

    test('没有 Notes/ 时返回空列表', () async {
      expect(await ws.migrateNotesToRoot(), isEmpty);
    });

    test('Notes/ 为空时直接删除', () async {
      await Directory(p.join(tmp.path, 'Notes')).create(recursive: true);
      final moved = await ws.migrateNotesToRoot();
      expect(moved, isEmpty);
      expect(await Directory(p.join(tmp.path, 'Notes')).exists(), isFalse);
    });
  });

  group('首页顺序', () {
    test('写入后读回一致', () async {
      await ws.writeRootOrder(['b.md', 'a.md']);
      expect(await ws.readRootOrder(), ['b.md', 'a.md']);
    });

    test('没有 order.json 时返回空', () async {
      expect(await ws.readRootOrder(), isEmpty);
    });

    test('order.json 内容损坏时降级为空，不抛错', () async {
      await File(p.join(tmp.path, '.notecode/order.json'))
          .writeAsString('{ not json');
      expect(await ws.readRootOrder(), isEmpty);
    });

    test('applyRootOrder：记录的按顺序排前，未记录的排在后面', () async {
      const entries = [
        WorkspaceEntry(
            name: 'a.md', type: EntryType.note, relativePath: 'a.md'),
        WorkspaceEntry(
            name: 'b.md', type: EntryType.note, relativePath: 'b.md'),
        WorkspaceEntry(
            name: 'c.md', type: EntryType.note, relativePath: 'c.md'),
        WorkspaceEntry(
            name: 'z 文件夹', type: EntryType.folder, relativePath: 'z 文件夹'),
      ];

      final sorted = ws.applyRootOrder(entries, ['c.md', 'a.md']);

      expect(
        sorted.map((e) => e.relativePath).toList(),
        ['c.md', 'a.md', 'z 文件夹', 'b.md'],
      );
    });
  });

  test('internalDirNames 覆盖旧版四个目录', () {
    expect(
      internalDirNames,
      containsAll(['Notes', 'Databases', 'Mindmaps', 'Attachments']),
    );
    expect(isInternalDirName('Notes'), isTrue);
    expect(isInternalDirName('我的笔记'), isFalse);
  });
}
