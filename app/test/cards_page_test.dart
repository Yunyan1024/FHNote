import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/cards_page.dart';

void main() {
  testWidgets('新建卡组：点 + 输入名字后出现在列表', (tester) async {
    late AppState state;
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('notecode_deck_test');
      state = AppState(rootOverride: dir.path);
      await state.init();
    });

    await tester.pumpWidget(MaterialApp(home: CardsPage(state: state)));
    await tester.pumpAndSettle();

    // 初始为空状态
    expect(find.textContaining('还没有卡组'), findsOneWidget);

    // 点「新建卡组」按钮
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();

    // 输入卡组名并确定
    await tester.enterText(find.byType(TextField), '英语');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    // createDeck 内含文件持久化（真实 IO），用 runAsync 等它完成
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    // 卡组出现在列表，且计数为 0
    expect(find.text('英语'), findsOneWidget);
    expect(find.textContaining('新 0'), findsOneWidget);
  });

  testWidgets('新建卡组：取消不产生卡组', (tester) async {
    late AppState state;
    await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('notecode_deck_test2');
      state = AppState(rootOverride: dir.path);
      await state.init();
    });

    await tester.pumpWidget(MaterialApp(home: CardsPage(state: state)));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(find.textContaining('还没有卡组'), findsOneWidget);
  });
}
