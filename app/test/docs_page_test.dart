import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/docs_page.dart';
import 'package:notecode_app/pages/editor_page.dart';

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

      await tester.enterText(find.byType(TextField), '新笔记');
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
      await tester.enterText(find.byType(TextField), '同名');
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
      await tester.enterText(find.byType(TextField), '新名字');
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

    testWidgets('长按拖动后顺序写入 order.json', (tester) async {
      await state.createNote('a.md', body: 'x');
      await state.createNote('b.md', body: 'y');
      await pumpPage(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('a.md')),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.moveBy(const Offset(0, 120));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      await tester.pumpAndSettle();

      final order = await state.readRootOrder();
      expect(order.first, 'b.md');
      expect(order, contains('a.md'));
    });
  });

  group('真实工作区（rootOverride）', () {
    late Directory tmp;

    setUp(() async {
      tmp = await Directory.systemTemp.createTemp('notecode_docs_');
    });

    tearDown(() async {
      if (await tmp.exists()) await tmp.delete(recursive: true);
    });

    testWidgets('旧 Notes/ 里的笔记自动搬到根目录，目录消失', (tester) async {
      // 真实文件 IO 必须在 runAsync 里做：testWidgets 的 FakeAsync 里等不到真实 IO。
      final real = await tester.runAsync(() async {
        await Directory('${tmp.path}/Notes').create(recursive: true);
        await File('${tmp.path}/Notes/旧笔记.md').writeAsString('# 正文');
        final s = AppState(rootOverride: tmp.path);
        await s.init();
        return s;
      }) as AppState;
      await tester.pumpWidget(MaterialApp(home: DocsPage(state: real)));
      await tester.pumpAndSettle();

      expect(find.text('旧笔记.md'), findsOneWidget);
      expect(find.text('Notes'), findsNothing);
    });

    testWidgets('表格/导图目录不显示为文件夹，内容单行显示', (tester) async {
      final real = await tester.runAsync(() async {
        await Directory('${tmp.path}/Databases').create(recursive: true);
        await File('${tmp.path}/Databases/书单.md').writeAsString('# x');
        await Directory('${tmp.path}/Mindmaps').create(recursive: true);
        await File('${tmp.path}/Mindmaps/思路.md').writeAsString('# y');
        await Directory('${tmp.path}/Attachments').create(recursive: true);
        await File('${tmp.path}/Attachments/p.png').writeAsBytes([1]);
        final s = AppState(rootOverride: tmp.path);
        await s.init();
        return s;
      }) as AppState;
      await tester.pumpWidget(MaterialApp(home: DocsPage(state: real)));
      await tester.pumpAndSettle();

      expect(find.text('书单'), findsOneWidget);
      expect(find.text('思路'), findsOneWidget);
      expect(find.text('Databases'), findsNothing);
      expect(find.text('Mindmaps'), findsNothing);
      expect(find.text('Attachments'), findsNothing);
    });

    testWidgets('表格条目的 ⋮ 菜单不提供重命名/复制', (tester) async {
      final real = await tester.runAsync(() async {
        await Directory('${tmp.path}/Databases').create(recursive: true);
        await File('${tmp.path}/Databases/书单.md').writeAsString('# x');
        final s = AppState(rootOverride: tmp.path);
        await s.init();
        return s;
      }) as AppState;
      await tester.pumpWidget(MaterialApp(home: DocsPage(state: real)));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('entry-more-Databases/书单.md')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('entry-open')), findsOneWidget);
      expect(find.byKey(const Key('entry-rename')), findsNothing);
      expect(find.byKey(const Key('entry-copy')), findsNothing);
      expect(find.byKey(const Key('entry-delete')), findsOneWidget);
    });
  });
}
