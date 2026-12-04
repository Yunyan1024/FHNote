import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/docs_page.dart';
import 'package:notecode_app/pages/editor_page.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

/// 弹窗里的输入框：文档页自带搜索框，按类型找会同时匹配到两个。
final _docsPromptField = find.descendant(
  of: find.byType(AlertDialog),
  matching: find.byType(TextField),
);

/// F-95 / F-98 / F-96：文件夹进子页面、子条目 ⋮ 菜单、新建落在当前文件夹。
///
/// 这三条是「文档页无法正常使用」的核心：以前文件夹只能展开一层，
/// 里面的笔记既打不开也改不了。
void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    // 子页面 + 面包屑需要一点高度，用高窗口避免列表被裁
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: DocsPage(state: state)));
    await tester.pumpAndSettle();
  }

  Future<List<String>> treePaths() async {
    final tree = await state.listTree();
    final out = <String>[];
    void walk(List<nc.WorkspaceEntry> entries) {
      for (final e in entries) {
        out.add(e.relativePath);
        walk(e.children);
      }
    }

    walk(tree);
    return out;
  }

  Future<void> enterFolder(WidgetTester tester, String name) async {
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  group('F-95 文件夹进子页面', () {
    testWidgets('[F-95] 点文件夹进入子页面：顶栏可返回、面包屑在、子条目出现', (tester) async {
      await state.createFolder('语文');
      await state.createNote('语文/静夜思.md', body: '床前明月光');
      await pumpPage(tester);

      await enterFolder(tester, '语文');

      expect(find.byKey(const Key('docs-up')), findsOneWidget);
      expect(find.byKey(const Key('crumb-')), findsOneWidget);
      expect(find.text('静夜思.md'), findsOneWidget);
    });

    testWidgets('[F-95] 两层文件夹也能进（旧版只能展开一层）', (tester) async {
      await state.createFolder('语文');
      await state.createFolder('语文/古诗');
      await state.createNote('语文/古诗/静夜思.md', body: 'x');
      await pumpPage(tester);

      await enterFolder(tester, '语文');
      await enterFolder(tester, '古诗');

      expect(find.text('静夜思.md'), findsOneWidget);
      // 目录名去掉 .md 才是笔记标题，能点开说明真的进到了这一层
      await tester.tap(find.text('静夜思.md'));
      await tester.pumpAndSettle();
      expect(find.byType(EditorPage), findsOneWidget);
    });

    testWidgets('[F-95] 面包屑点根目录回首页', (tester) async {
      await state.createFolder('语文');
      await state.createNote('语文/静夜思.md', body: 'x');
      await pumpPage(tester);
      await enterFolder(tester, '语文');

      await tester.tap(find.byKey(const Key('crumb-')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('docs-up')), findsNothing);
      expect(find.text('语文'), findsOneWidget); // 回到首页能看到这个文件夹
    });

    testWidgets('[F-95] 顶栏返回键回到上一层', (tester) async {
      await state.createFolder('语文');
      await state.createFolder('语文/古诗');
      await pumpPage(tester);
      await enterFolder(tester, '语文');
      await enterFolder(tester, '古诗');

      await tester.tap(find.byKey(const Key('docs-up')));
      await tester.pumpAndSettle();

      // 回到「语文」这一层：古诗 还在列表里
      expect(find.text('古诗'), findsOneWidget);
    });
  });

  group('F-98 子条目 ⋮ 菜单', () {
    testWidgets('[F-98] 文件夹里的笔记也能重命名', (tester) async {
      await state.createFolder('语文');
      await state.createNote('语文/静夜思.md', body: 'x');
      await pumpPage(tester);
      await enterFolder(tester, '语文');

      await tester.tap(find.byKey(const Key('entry-more-语文/静夜思.md')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('entry-rename')), findsOneWidget);

      await tester.tap(find.byKey(const Key('entry-rename')));
      await tester.pumpAndSettle();
      await tester.enterText(_docsPromptField, '望庐山瀑布');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(await treePaths(), contains('语文/望庐山瀑布.md'));
      expect(find.text('望庐山瀑布.md'), findsOneWidget);
    });

    testWidgets('[F-98] 文件夹里的笔记也能删除', (tester) async {
      await state.createFolder('语文');
      await state.createNote('语文/静夜思.md', body: 'x');
      await pumpPage(tester);
      await enterFolder(tester, '语文');

      await tester.tap(find.byKey(const Key('entry-more-语文/静夜思.md')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('entry-delete')));
      await tester.pumpAndSettle();
      expect(find.textContaining('确定删除'), findsOneWidget);
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(await treePaths(), isNot(contains('语文/静夜思.md')));
    });
  });

  group('F-96 新建落在当前文件夹', () {
    testWidgets('[F-96] 子文件夹里新建的笔记落在这个文件夹', (tester) async {
      await state.createFolder('语文');
      await pumpPage(tester);
      await enterFolder(tester, '语文');

      await tester.tap(find.byKey(const Key('docs-fab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('docs-new-note')));
      await tester.pumpAndSettle();
      await tester.enterText(_docsPromptField, '静夜思');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(find.byType(EditorPage), findsOneWidget);
      expect(await treePaths(), contains('语文/静夜思.md'));
      expect(await treePaths(), isNot(contains('静夜思.md')));
    });

    testWidgets('[F-96] 新建菜单顶部写清「建在哪」', (tester) async {
      await state.createFolder('语文');
      await pumpPage(tester);
      await enterFolder(tester, '语文');

      await tester.tap(find.byKey(const Key('docs-fab')));
      await tester.pumpAndSettle();

      final where = tester.widget<Text>(
        find.byKey(const Key('docs-create-where')),
      );
      expect(where.data, contains('语文'));
    });

    testWidgets('[F-96] 子文件夹里新建的文件夹也在当前层', (tester) async {
      await state.createFolder('语文');
      await pumpPage(tester);
      await enterFolder(tester, '语文');

      await tester.tap(find.byKey(const Key('docs-fab')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('docs-new-folder')));
      await tester.pumpAndSettle();
      await tester.enterText(_docsPromptField, '古诗');
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();

      expect(await treePaths(), contains('语文/古诗'));
      expect(find.text('古诗'), findsOneWidget);
    });
  });
}
