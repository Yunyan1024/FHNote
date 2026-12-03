import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/cards_page.dart';

void main() {
  testWidgets('新建卡组：点 + 输入名字后出现在列表', (tester) async {
    final state = AppState(inMemory: true);
    await state.init();

    await tester.pumpWidget(MaterialApp(home: CardsPage(state: state)));
    await tester.pumpAndSettle();

    expect(find.textContaining('还没有卡组'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '英语');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.text('英语'), findsOneWidget);
    expect(find.textContaining('新 0'), findsOneWidget);
  });

  testWidgets('新建卡组：取消不产生卡组', (tester) async {
    final state = AppState(inMemory: true);
    await state.init();

    await tester.pumpWidget(MaterialApp(home: CardsPage(state: state)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(find.textContaining('还没有卡组'), findsOneWidget);
  });
}
