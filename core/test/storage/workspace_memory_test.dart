/// Web 版内存工作区（F-87）的行为测试。
///
/// 直接 import `workspace_memory.dart`：在 VM 上条件导出选的是 IO 实现，
/// 这里要单独守住浏览器那套（刷新后数据从 localStorage 读回来时会走它）。
library;

import 'package:notecode_core/notecode_core.dart' hide Workspace;
import 'package:notecode_core/src/storage/workspace_memory.dart';
import 'package:test/test.dart';

void main() {
  late Workspace ws;

  setUp(() async {
    ws = Workspace('/mem');
    await ws.ensureDirs();
  });

  test('[F-87] 网页版建笔记后能读回，并出现在文件树里', () async {
    await ws.createNote('学习.md', body: '# 标题\n正文');

    final note = await ws.readNote('学习.md');
    expect(note.body, contains('# 标题'));
    expect(note.body, contains('正文'));

    final tree = await ws.listTree();
    final names = tree.map((e) => e.name).toList();
    expect(names, contains('学习.md'));
    final entry = tree.firstWhere((e) => e.name == '学习.md');
    expect(entry.type, EntryType.note);
  });

  test('[F-87] 网页版文件夹里的笔记也进文件树，类型是 folder', () async {
    await ws.createNote('语文/古诗.md', body: '床前明月光');

    final tree = await ws.listTree();
    final folder = tree.firstWhere((e) => e.name == '语文');
    expect(folder.type, EntryType.folder);
    expect(folder.children.map((e) => e.name), contains('古诗.md'));
  });

  test('[F-87] 网页版重命名笔记保留 .md 且不覆盖同名文件', () async {
    await ws.createNote('a.md', body: 'A');
    await ws.createNote('b.md', body: 'B');

    final rel = await ws.renameEntry('a.md', 'c');
    expect(rel, 'c.md');
    expect((await ws.readNote('c.md')).body, 'A');
    expect(await ws.exists('a.md'), isFalse);
    // 已有同名时自动加序号，不覆盖 B
    final rel2 = await ws.renameEntry('c.md', 'b.md');
    expect(rel2, isNot('b.md'));
    expect((await ws.readNote('b.md')).body, 'B');
  });

  test('[F-87] 网页版复制笔记生成副本，原文件不动', () async {
    await ws.createNote('卡片.md', body: '原内容');
    final copy = await ws.copyEntry('卡片.md');

    expect(copy, contains('副本'));
    expect((await ws.readNote(copy)).body, '原内容');
    expect((await ws.readNote('卡片.md')).body, '原内容');
  });

  test('[F-87] 网页版删除文件夹会连子文件一起删掉', () async {
    await ws.createNote('单元一/第一课.md', body: 'x');
    await ws.createNote('单元一/第二课.md', body: 'y');

    await ws.delete('单元一');

    expect(await ws.exists('单元一/第一课.md'), isFalse);
    expect(await ws.exists('单元一'), isFalse);
  });

  test('[F-87] 网页版元数据 JSON 往返，缺文件时返回空 Map', () async {
    expect(await ws.readMetaJson('media.json'), isEmpty);

    await ws.writeMetaJson('media.json', {'widths': {'a.png': 0.5}});
    final back = await ws.readMetaJson('media.json');
    expect(back['widths'], {'a.png': 0.5});
  });

  test('[F-87] 网页版卡片索引与首页顺序能存能取', () async {
    final index = CardIndex(decks: ['默认卡组']);
    await ws.writeCardIndex(index);
    expect((await ws.readCardIndex()).decks, contains('默认卡组'));

    await ws.writeRootOrder(['b.md', 'a.md']);
    expect(await ws.readRootOrder(), ['b.md', 'a.md']);
  });

  test('[F-87] 网页版附件写入后能列出，重名自动加序号', () async {
    final rel = await ws.writeAttachment([1, 2, 3], '图.png');
    expect(rel, 'Attachments/图.png');

    final rel2 = await ws.writeAttachment([4], '图.png');
    expect(rel2, isNot(rel));
    expect(await ws.listAttachments(), containsAll([rel, rel2]));
    expect(await ws.attachmentExists(rel), isTrue);
  });

  test('[F-87] 网页版删除附件后列表里不再有它', () async {
    final rel = await ws.writeAttachment([9], 'a.png');
    expect(await ws.listAttachments(), contains(rel));

    expect(await ws.deleteAttachment(rel), isTrue);
    expect(await ws.listAttachments(), isNot(contains(rel)));
  });

  test('[F-87] 网页版迁移 Notes/ 是空操作，不会动已有数据', () async {
    await ws.createNote('笔记.md', body: '内容');
    final moved = await ws.migrateNotesToRoot();
    expect(moved, isEmpty);
    expect((await ws.readNote('笔记.md')).body, '内容');
  });

  test('[F-87] 网页版 ensureDirs 只建根目录与 .notecode', () async {
    final fresh = Workspace('/mem2');
    await fresh.ensureDirs();
    expect(fresh.dirs, containsAll(['', metaDirName]));
    expect(fresh.dirs, isNot(contains('Notes')));
    expect(fresh.dirs, isNot(contains('Databases')));
  });
}
