import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/database_page.dart';
import 'package:notecode_app/pages/docs_page.dart';
import 'package:notecode_app/pages/editor_page.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

/// 弹窗里的输入框：文档页自带搜索框，按类型找会同时匹配到两个。
final _docsPromptField = find.descendant(
  of: find.byType(AlertDialog),
  matching: find.byType(TextField),
);

/// 文档页 v1.4：根目录平铺、空白首页、长按排序、⋮ 二级菜单。
void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: DocsPage(state: state)));
    await tester.pumpAndSettle();
  }

  Future<List<String>> treePaths() async {
    final tree = await state.listTree();
    return tree.map((e) => e.relativePath).toList();
  }

  group('首页形态', () {
    testWidgets('新工作区首页空白，不再显示四个默认文件夹', (tester) async {
      await pumpPage(tester);

      expect(find.byKey(const Key('docs-empty')), findsOneWidget);
      for (final folder in ['Notes', 'Databases', 'Mindmaps', 'Attachments']) {
        expect(find.text(folder), findsNothing, reason: '$folder 不应出现');
      }
    });

    testWidgets('[F-99] 空首页有「新建笔记」按钮，点了直接建并进编辑器', (tester) async {
      await pumpPage(tester);

      final cta = find.byKey(const Key('docs-empty-create'));
      expect(cta, findsOneWidget);
      await tester.tap(cta);
      await tester.pumpAndSettle();

      await tester.enterText(_docsPromptField, '第一条');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(find.byType(EditorPage), findsOneWidget);
      expect(await treePaths(), contains('第一条.md'));
    });

    testWidgets('根目录的笔记直接平铺显示，没有 Notes 父目录', (tester) async {
      await state.createNote('一.md', body: 'x');
      await state.createNote('二.md', body: 'y');
      await pumpPage(tester);

      expect(find.text('一.md'), findsOneWidget);
      expect(find.text('二.md'), findsOneWidget);
      expect(find.text('Notes'), findsNothing);
    });

    testWidgets('点 ＋ 新建的笔记落在根目录，直接进编辑器', (tester) async {
      await pumpPage(tester);

      await tester.tap(find.byKey(const Key('docs-fab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('docs-new-note')));
      await tester.pumpAndSettle();

      await tester.enterText(_docsPromptField, '新笔记');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(find.byType(EditorPage), findsOneWidget);
      expect(await treePaths(), contains('新笔记.md'));
      expect(await treePaths(), isNot(contains('Notes/新笔记.md')));
    });

    testWidgets('新建重名笔记自动加序号，不覆盖已有', (tester) async {
      await state.createNote('同名.md', body: '旧');
      await pumpPage(tester);

      await tester.tap(find.byKey(const Key('docs-fab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('docs-new-note')));
      await tester.pumpAndSettle();
      await tester.enterText(_docsPromptField, '同名');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(await treePaths(), contains('同名 (2).md'));
      expect((await state.readNote('同名.md')).body, '旧');
    });
  });

  group('⋮ 二级菜单', () {
    Future<void> openEntryMenu(WidgetTester tester, String rel) async {
      await tester.tap(find.byKey(Key('entry-more-$rel')));
      await tester.pumpAndSettle();
    }

    testWidgets('点 ⋮ 出现 打开/重命名/复制/删除', (tester) async {
      await state.createNote('a.md', body: 'x');
      await pumpPage(tester);
      await openEntryMenu(tester, 'a.md');

      expect(find.byKey(const Key('entry-open')), findsOneWidget);
      expect(find.byKey(const Key('entry-rename')), findsOneWidget);
      expect(find.byKey(const Key('entry-copy')), findsOneWidget);
      expect(find.byKey(const Key('entry-delete')), findsOneWidget);
    });

    testWidgets('重命名：输入新名字后列表与磁盘路径都变', (tester) async {
      await state.createNote('a.md', body: 'x');
      await pumpPage(tester);
      await openEntryMenu(tester, 'a.md');

      await tester.tap(find.byKey(const Key('entry-rename')));
      await tester.pumpAndSettle();
      await tester.enterText(_docsPromptField, '新名字');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(find.text('新名字.md'), findsOneWidget);
      expect(await treePaths(), contains('新名字.md'));
      expect(await treePaths(), isNot(contains('a.md')));
    });

    testWidgets('复制：生成「(副本)」，原文件保留', (tester) async {
      await state.createNote('a.md', body: '正文');
      await pumpPage(tester);
      await openEntryMenu(tester, 'a.md');

      await tester.tap(find.byKey(const Key('entry-copy')));
      await tester.pumpAndSettle();

      expect(find.text('a (副本).md'), findsOneWidget);
      expect((await state.readNote('a (副本).md')).body, '正文');
      expect((await state.readNote('a.md')).body, '正文');
    });

    testWidgets('删除：二次确认后条目消失', (tester) async {
      await state.createNote('a.md', body: 'x');
      await pumpPage(tester);
      await openEntryMenu(tester, 'a.md');

      await tester.tap(find.byKey(const Key('entry-delete')));
      await tester.pumpAndSettle();
      expect(find.textContaining('确定删除'), findsOneWidget);

      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(find.text('a.md'), findsNothing);
      expect(await treePaths(), isNot(contains('a.md')));
    });

    testWidgets('取消删除时条目保留', (tester) async {
      await state.createNote('a.md', body: 'x');
      await pumpPage(tester);
      await openEntryMenu(tester, 'a.md');

      await tester.tap(find.byKey(const Key('entry-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      expect(find.text('a.md'), findsOneWidget);
      expect(await treePaths(), contains('a.md'));
    });
  });

  group('排序', () {
    testWidgets('保存的顺序决定首页展示顺序', (tester) async {
      await state.createNote('a.md', body: 'x');
      await state.createNote('b.md', body: 'y');
      await state.writeRootOrder(['b.md', 'a.md']);

      await pumpPage(tester);

      final bY = tester.getTopLeft(find.text('b.md')).dy;
      final aY = tester.getTopLeft(find.text('a.md')).dy;
      expect(bY, lessThan(aY));
    });

    testWidgets('排序模式下直接拖动，顺序写入 order.json（F-97 替换长按拖动）', (
      tester,
    ) async {
      await state.createNote('a.md', body: 'x');
      await state.createNote('b.md', body: 'y');
      // 固定初始顺序：a 在上，往下拖才有得换
      await state.touchRecent('a.md', time: 3000);
      await state.touchRecent('b.md', time: 1000);
      await pumpPage(tester);

      // 进排序模式：不用长按，进来就能拖
      await tester.tap(find.byKey(const Key('docs-sort')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('docs-sort-done')), findsOneWidget);

      final handle = find.byKey(const ValueKey('sort-a.md'));
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await tester.pump(const Duration(milliseconds: 80));
      for (var i = 0; i < 8; i++) {
        await gesture.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();

      final order = await state.readRootOrder();
      expect(order.first, 'b.md');
      expect(order, contains('a.md'));
      expect(await state.readSortMode(), 'manual');
    });
  });

  group('目录扁平化', () {
    test('Attachments 不展示，表格/导图目录拆成单行', () {
      final tree = [
        nc.WorkspaceEntry(
            name: '笔记.md', type: nc.EntryType.note, relativePath: '笔记.md'),
        nc.WorkspaceEntry(
          name: 'Attachments',
          type: nc.EntryType.folder,
          relativePath: 'Attachments',
          children: [
            nc.WorkspaceEntry(
                name: 'p.png',
                type: nc.EntryType.file,
                relativePath: 'Attachments/p.png'),
          ],
        ),
        nc.WorkspaceEntry(
          name: 'Databases',
          type: nc.EntryType.folder,
          relativePath: 'Databases',
          children: [
            nc.WorkspaceEntry(
                name: '书单.md',
                type: nc.EntryType.note,
                relativePath: 'Databases/书单.md'),
          ],
        ),
        nc.WorkspaceEntry(
          name: 'Mindmaps',
          type: nc.EntryType.folder,
          relativePath: 'Mindmaps',
          children: [
            nc.WorkspaceEntry(
                name: '思路.md',
                type: nc.EntryType.note,
                relativePath: 'Mindmaps/思路.md'),
          ],
        ),
        nc.WorkspaceEntry(
            name: '学习',
            type: nc.EntryType.folder,
            relativePath: '学习',
            children: []),
      ];

      final home = homeEntriesFromTree(tree);
      expect(home.map((e) => e.relativePath).toList(), [
        '笔记.md',
        'Databases/书单.md',
        'Mindmaps/思路.md',
        '学习',
      ]);
      expect(home[1].type, nc.EntryType.database);
      expect(home[2].type, nc.EntryType.mindmap);
    });

    test('表格/导图不支持重命名和复制', () {
      expect(supportsRenameAndCopy(nc.EntryType.note), isTrue);
      expect(supportsRenameAndCopy(nc.EntryType.folder), isTrue);
      expect(supportsRenameAndCopy(nc.EntryType.database), isFalse);
      expect(supportsRenameAndCopy(nc.EntryType.mindmap), isFalse);
    });

    test('旧 Notes/ 里的笔记在 init 时搬到根目录', () async {
      final tmp = await Directory.systemTemp.createTemp('notecode_docs_');
      addTearDown(() async {
        if (await tmp.exists()) await tmp.delete(recursive: true);
      });
      await Directory('${tmp.path}/Notes').create(recursive: true);
      await File('${tmp.path}/Notes/旧笔记.md').writeAsString('# 正文');

      final real = AppState(rootOverride: tmp.path);
      await real.init();
      final paths = (await real.listTree()).map((e) => e.relativePath);
      expect(paths, contains('旧笔记.md'));
      expect(await Directory('${tmp.path}/Notes').exists(), isFalse);
    });

    testWidgets('内存工作区：表格/导图单行显示，四个目录不出现', (tester) async {
      await state.createNote('笔记.md', body: 'x');
      await state.createNote('Databases/书单.md', body: '# x');
      await state.createNote('Mindmaps/思路.md', body: '# y');
      await state.createNote('Attachments/p.png', body: '');
      await pumpPage(tester);

      expect(find.text('书单'), findsOneWidget);
      expect(find.text('思路'), findsOneWidget);
      expect(find.text('笔记.md'), findsOneWidget);
      expect(find.text('Databases'), findsNothing);
      expect(find.text('Mindmaps'), findsNothing);
      expect(find.text('Attachments'), findsNothing);
    });

    testWidgets('表格条目的 ⋮ 菜单不提供重命名/复制', (tester) async {
      await state.createNote('Databases/书单.md', body: '# x');
      await pumpPage(tester);

      await tester.tap(find.byKey(const Key('entry-more-Databases/书单.md')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('entry-open')), findsOneWidget);
      expect(find.byKey(const Key('entry-rename')), findsNothing);
      expect(find.byKey(const Key('entry-copy')), findsNothing);
      expect(find.byKey(const Key('entry-delete')), findsOneWidget);
    });

    test('[F-106] Databases 下的文件夹（真机布局）也拆成一行', () {
      final tree = [
        nc.WorkspaceEntry(
          name: 'Databases',
          type: nc.EntryType.folder,
          relativePath: 'Databases',
          children: [
            nc.WorkspaceEntry(
              name: '读书清单',
              type: nc.EntryType.folder,
              relativePath: 'Databases/读书清单',
              children: [
                nc.WorkspaceEntry(
                  name: '_schema.md',
                  type: nc.EntryType.note,
                  relativePath: 'Databases/读书清单/_schema.md',
                ),
              ],
            ),
          ],
        ),
      ];

      final home = homeEntriesFromTree(tree);
      expect(home.length, 1);
      expect(home.single.relativePath, 'Databases/读书清单');
      expect(home.single.type, nc.EntryType.database);
    });

    testWidgets('[F-106] 真机布局的表格首页可见，点了进表格页', (tester) async {
      await state.createDatabase('读书清单');
      await pumpPage(tester);

      expect(find.text('读书清单'), findsOneWidget);
      await tester.tap(find.byKey(const Key('entry-Databases/读书清单')));
      await tester.pumpAndSettle();

      expect(find.byType(DatabasePage), findsOneWidget);
    });
  });
}
