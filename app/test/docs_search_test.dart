import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/docs_page.dart';
import 'package:notecode_app/pages/editor_page.dart';

/// F-103 / F-104 / F-105：首页搜索、类型筛选、最近打开。
void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: DocsPage(state: state)));
    await tester.pumpAndSettle();
  }

  testWidgets('[F-103] 搜标题：结果带标题与所在目录', (tester) async {
    await state.createNote('语文/静夜思.md', body: '床前明月光');
    await state.createNote('数学/勾股定理.md', body: 'a²+b²=c²');
    await pumpPage(tester);

    await tester.enterText(find.byKey(const Key('docs-search')), '静夜思');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('search-hit-语文/静夜思.md')), findsOneWidget);
    expect(find.text('语文'), findsOneWidget); // 路径提示
  });

  testWidgets('[F-103] 搜正文：显示命中片段', (tester) async {
    await state.createNote('笔记.md', body: '这里提到了勾股定理，很重要');
    await pumpPage(tester);

    await tester.enterText(find.byKey(const Key('docs-search')), '勾股定理');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('search-hit-笔记.md')), findsOneWidget);
    expect(find.textContaining('勾股定理'), findsWidgets);
  });

  testWidgets('[F-103] 搜不到时给一句提示，不是空白', (tester) async {
    await state.createNote('笔记.md', body: '无关内容');
    await pumpPage(tester);

    await tester.enterText(find.byKey(const Key('docs-search')), '不存在的词');
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('docs-search-empty')), findsOneWidget);
  });

  testWidgets('[F-103] 点搜索结果直接进编辑器', (tester) async {
    await state.createNote('目标.md', body: '关键词在这里');
    await pumpPage(tester);

    await tester.enterText(find.byKey(const Key('docs-search')), '关键词');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('search-hit-目标.md')));
    await tester.pumpAndSettle();

    expect(find.byType(EditorPage), findsOneWidget);
  });

  testWidgets('[F-104] 类型筛选：选「表格」后只显示表格条目', (tester) async {
    await state.createNote('普通笔记.md', body: 'x');
    await state.createDatabase('读书清单');
    await pumpPage(tester);

    expect(find.text('普通笔记.md'), findsOneWidget);
    await tester.tap(find.byKey(const Key('docs-filter-表格')));
    await tester.pumpAndSettle();

    expect(find.text('读书清单'), findsOneWidget);
    expect(find.text('普通笔记.md'), findsNothing);
  });

  testWidgets('[F-105] 最近打开显示在首页顶部，点了能进', (tester) async {
    await state.createNote('最近用过.md', body: 'x');
    await state.touchRecent('最近用过.md', time: 2000);
    await pumpPage(tester);

    expect(find.byKey(const Key('docs-recent-title')), findsOneWidget);
    await tester.tap(find.byKey(const Key('docs-recent-最近用过.md')));
    await tester.pumpAndSettle();

    expect(find.byType(EditorPage), findsOneWidget);
  });
}
