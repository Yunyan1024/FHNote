import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/database_page.dart';

void main() {
  testWidgets('多维表格：手动加列', (tester) async {
    final state = AppState(inMemory: true);
    await state.init();
    await state.createDatabase('读书清单');

    await tester.pumpWidget(
      MaterialApp(home: DatabasePage(state: state, dbName: '读书清单')),
    );
    await tester.pumpAndSettle();

    // 默认列
    expect(find.textContaining('名称'), findsOneWidget);
    expect(find.textContaining('状态'), findsOneWidget);

    // 点表头 + 加列
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('文本'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '备注');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.textContaining('备注'), findsOneWidget);
  });

  testWidgets('多维表格：加行 + 画廊视图', (tester) async {
    final state = AppState(inMemory: true);
    await state.init();
    await state.createDatabase('读书清单');

    await tester.pumpWidget(
      MaterialApp(home: DatabasePage(state: state, dbName: '读书清单')),
    );
    await tester.pumpAndSettle();

    // 加一行
    await tester.tap(find.text('＋ 新增行'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '金字塔原理');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.text('金字塔原理'), findsOneWidget);

    // 切画廊视图
    await tester.tap(find.byIcon(Icons.grid_view));
    await tester.pumpAndSettle();

    // 画廊卡片仍显示标题
    expect(find.text('金字塔原理'), findsOneWidget);
  });
}
