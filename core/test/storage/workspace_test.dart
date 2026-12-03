import 'dart:io';

import 'package:notecode_core/src/fsrs/card_index.dart';
import 'package:notecode_core/src/fsrs/fsrs.dart';
import 'package:notecode_core/src/models/note.dart';
import 'package:notecode_core/src/storage/workspace.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory tmpDir;
  late Workspace ws;

  setUp(() async {
    tmpDir = await Directory.systemTemp.createTemp('notecode_test_');
    ws = Workspace(tmpDir.path);
  });

  tearDown(() async {
    if (await tmpDir.exists()) {
      await tmpDir.delete(recursive: true);
    }
  });

  group('Workspace - 笔记读写', () {
    test('创建、读取、round-trip', () async {
      final note = await ws.createNote(
        'Notes/a.md',
        body: '# 标题\n\n正文',
      );
      expect(note.body, '# 标题\n\n正文');

      final read = await ws.readNote('Notes/a.md');
      expect(read.body, note.body);
      expect(read.path, 'Notes/a.md');
    });

    test('带属性写回后 round-trip', () async {
      final note = Note(
        path: 'Notes/b.md',
        properties: {'type': 'note', 'tags': ['x']},
        body: 'body',
      );
      await ws.writeNote(note);
      final read = await ws.readNote('Notes/b.md');
      expect(read.properties['type'], 'note');
      expect(read.properties['tags'], ['x']);
      expect(read.body, 'body');
    });

    test('写入不存在的子目录会自动创建', () async {
      await ws.writeNote(Note(path: 'Notes/学习/Flutter.md', body: 'hi'));
      expect(await ws.exists('Notes/学习/Flutter.md'), true);
    });

    test('exists 对不存在的路径返回 false', () async {
      expect(await ws.exists('nope.md'), false);
    });

    test('删除笔记', () async {
      await ws.createNote('Notes/del.md');
      expect(await ws.exists('Notes/del.md'), true);
      await ws.delete('Notes/del.md');
      expect(await ws.exists('Notes/del.md'), false);
    });
  });

  group('Workspace - 文件树', () {
    test('遍历目录，忽略 .notecode 与隐藏文件', () async {
      await ws.createNote('Notes/学习/Flutter.md');
      await ws.createNote('Notes/学习/FSRS.md');
      await ws.createNote('Notes/今日待办.md');
      // 元数据目录与隐藏文件应被忽略
      await ws.writeMetaJson('config.json', {'x': 1});
      File(p.join(tmpDir.path, '.hidden.md')).writeAsStringSync('x');

      final tree = await ws.listTree();
      final names = tree.map((e) => e.name).toList();
      expect(names.contains('Notes'), true);
      expect(names.contains('.notecode'), false);
      expect(names.contains('.hidden.md'), false);

      final notesDir = tree.firstWhere((e) => e.name == 'Notes');
      final childNames = notesDir.children.map((e) => e.name).toList();
      expect(childNames, containsAll(['学习', '今日待办.md']));

      final studyDir = notesDir.children.firstWhere((e) => e.name == '学习');
      expect(studyDir.children.length, 2);
    });

    test('文件夹排在文件前，名称排序', () async {
      await ws.createNote('b.md');
      await ws.createNote('a.md');
      await Directory(p.join(tmpDir.path, 'zFolder')).create();
      await Directory(p.join(tmpDir.path, 'aFolder')).create();

      final tree = await ws.listTree();
      expect(tree[0].name, 'aFolder');
      expect(tree[1].name, 'zFolder');
      expect(tree[2].name, 'a.md');
      expect(tree[3].name, 'b.md');
    });
  });

  group('Workspace - 元数据', () {
    test('config 默认值', () async {
      final cfg = await ws.readConfig();
      expect(cfg.name, 'NoteCode');
    });

    test('config 写入读取', () async {
      await ws.writeConfig(const WorkspaceConfig(name: 'MyVault'));
      final cfg = await ws.readConfig();
      expect(cfg.name, 'MyVault');
    });

    test('meta json 写入读取，空时返回空 map', () async {
      expect(await ws.readMetaJson('cards.json'), isEmpty);
      await ws.writeMetaJson('cards.json', {'cards': [1, 2]});
      final data = await ws.readMetaJson('cards.json');
      expect(data['cards'], [1, 2]);
    });
  });

  group('Workspace - 卡片索引持久化', () {
    test('无文件时返回空索引', () async {
      final idx = await ws.readCardIndex();
      expect(idx.cards, isEmpty);
      expect(idx.bindings, isEmpty);
    });

    test('写入读取 round-trip', () async {
      final idx = CardIndex();
      idx.addCard(CardInfo(
        id: 'a',
        type: CardType.basic,
        deck: '英语',
        source: 'Notes/a.md',
        state: CardState.review,
        stability: 10,
        difficulty: 5,
      ));
      idx.addCard(CardInfo(
        id: 'b',
        type: CardType.cloze,
        deck: '英语',
        source: 'Notes/b.md',
      ));
      idx.bind(BindingType.group, ['a', 'b'], name: '组1');

      await ws.writeCardIndex(idx);
      final restored = await ws.readCardIndex();
      expect(restored.cards.length, 2);
      expect(restored.cards[0].id, 'a');
      expect(restored.cards[0].state, CardState.review);
      expect(restored.bindings.length, 1);
      expect(restored.bindings[0].type, BindingType.group);
    });

    test('卡片索引写入 .notecode 目录，不影响文件树', () async {
      final idx = CardIndex();
      idx.addCard(CardInfo(id: 'a', type: CardType.basic, deck: 'd', source: 'x'));
      await ws.writeCardIndex(idx);
      final tree = await ws.listTree();
      expect(tree.any((e) => e.name == '.notecode'), false);
    });
  });
}
