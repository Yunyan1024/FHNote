import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/card_manager_page.dart';
import 'package:notecode_app/pages/cards_page.dart';
import 'package:notecode_app/pages/review_page.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

/// 闪卡页：右下角 ＋ + 二级菜单（添加卡片 / 新建卡组）+ 卡组列表。
void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: CardsPage(state: state)));
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('cards-fab')));
    await tester.pumpAndSettle();
  }

  testWidgets('右下角有 ＋，标题栏不再有 ＋', (tester) async {
    await pumpPage(tester);

    expect(find.byKey(const Key('cards-fab')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(Icons.add),
      ),
      findsNothing,
    );
  });

  testWidgets('点 ＋ 弹出二级菜单：只有添加卡片 / 新建卡组', (tester) async {
    await pumpPage(tester);
    await openMenu(tester);

    expect(find.byKey(const Key('menu-add-card')), findsOneWidget);
    expect(find.byKey(const Key('menu-new-deck')), findsOneWidget);
    expect(find.byKey(const Key('menu-manager')), findsNothing);
    expect(find.text('添加卡片'), findsOneWidget);
    expect(find.text('新建卡组'), findsOneWidget);
  });

  testWidgets('卡片管理器入口在右上角，点开进入管理器', (tester) async {
    await pumpPage(tester);

    final managerBtn = find.byKey(const Key('cards-manager'));
    expect(managerBtn, findsOneWidget);
    expect(
      find.descendant(of: find.byType(AppBar), matching: managerBtn),
      findsOneWidget,
    );

    await tester.tap(managerBtn);
    await tester.pumpAndSettle();

    expect(find.byType(CardManagerPage), findsOneWidget);
  });

  testWidgets('菜单里不再提供卡片管理器', (tester) async {
    await pumpPage(tester);
    await openMenu(tester);

    expect(find.text('卡片管理器'), findsNothing);
  });

  testWidgets('空状态提示点右下角 + 手动添加', (tester) async {
    await pumpPage(tester);

    expect(find.textContaining('还没有卡组'), findsOneWidget);
    expect(find.textContaining('点右下角 + 手动添加'), findsOneWidget);
  });

  testWidgets('新建卡组：菜单输入名字后出现在列表', (tester) async {
    await pumpPage(tester);
    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-new-deck')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '英语');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('deck-card-英语')), findsOneWidget);
    expect(find.textContaining('新 0'), findsOneWidget);
    expect(find.textContaining('还没有卡组'), findsNothing);
  });

  testWidgets('新建卡组：取消不产生卡组', (tester) async {
    await pumpPage(tester);
    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-new-deck')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(find.textContaining('还没有卡组'), findsOneWidget);
    expect(state.cardIndex.deckNames(), isEmpty);
  });

  testWidgets('卡组行显示统计，点击进入复习页', (tester) async {
    // 复习页需要手机比例的高窗口
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await state.createDeck('英语');
    state.cardService!.createCard(
      type: nc.CardType.cloze,
      deck: '英语',
      source: '手动添加',
      anchor: '==记忆点== 来了',
    );
    await pumpPage(tester);

    expect(find.text('新 1 · 学 0 · 复 0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('deck-card-英语')));
    await tester.pumpAndSettle();

    expect(find.byType(ReviewPage), findsOneWidget);
  });
}
