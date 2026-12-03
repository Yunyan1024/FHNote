import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/cards_page.dart';
import 'package:notecode_app/pages/occlusion_page.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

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

  Future<void> selectTemplate(WidgetTester tester, String name) async {
    await tester.tap(find.byKey(const Key('panel-template')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
  }

  testWidgets('折叠面板：一次只展开一个', (tester) async {
    await pumpPage(tester);

    expect(find.byKey(const Key('tag-input')), findsNothing);

    await tester.tap(find.byKey(const Key('panel-template')));
    await tester.pumpAndSettle();
    expect(find.text('图片遮挡'), findsOneWidget);

    // 打开标签面板，模板面板自动收起
    await tester.tap(find.byKey(const Key('panel-tags')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tag-input')), findsOneWidget);
    expect(find.text('图片遮挡'), findsNothing);

    // 再点一次收起
    await tester.tap(find.byKey(const Key('panel-tags')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tag-input')), findsNothing);
  });

  testWidgets('选模板后按钮文案跟着变', (tester) async {
    await pumpPage(tester);
    expect(find.text('添加填空卡片'), findsOneWidget);

    await selectTemplate(tester, '问答题');
    expect(find.text('添加问答卡片'), findsOneWidget);

    await selectTemplate(tester, '图片遮挡');
    expect(find.text('添加遮挡卡片'), findsOneWidget);
  });

  testWidgets('添加填空题：没有 == 时给提示', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.byKey(const Key('add-card-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '普通文字没有挖空');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.textContaining('双等号'), findsOneWidget);
    expect(state.cardIndex.cards, isEmpty);
  });

  testWidgets('添加填空题：带 == 时建卡', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.byKey(const Key('add-card-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '==挖空== 后面的文字');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    final cards = state.cardIndex.cards;
    expect(cards, hasLength(1));
    expect(cards.single.type, nc.CardType.cloze);
    expect(cards.single.anchor, '==挖空== 后面的文字');
  });

  testWidgets('添加问答题：正反面写进锚点', (tester) async {
    await pumpPage(tester);
    await selectTemplate(tester, '问答题');

    await tester.tap(find.byKey(const Key('add-card-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '什么是闭包？');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '函数与其词法环境');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    final cards = state.cardIndex.cards;
    expect(cards, hasLength(1));
    expect(cards.single.type, nc.CardType.basic);
    final parts = nc.splitBasicAnchor(cards.single.anchor!);
    expect(parts.front, '什么是闭包？');
    expect(parts.back, '函数与其词法环境');
  });

  testWidgets('标签：添加后带进新卡', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.byKey(const Key('panel-tags')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('tag-input')), '英语');
    await tester.tap(find.byKey(const Key('tag-add')));
    await tester.pumpAndSettle();
    // 标签同时出现在折叠面板副标题和标签 Chip 上，所以按 Chip 精确定位
    expect(find.widgetWithText(Chip, '英语'), findsOneWidget);
    expect(find.text('英语'), findsNWidgets(2));

    await selectTemplate(tester, '问答题');
    await tester.tap(find.byKey(const Key('add-card-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '正面');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '背面');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(state.cardIndex.cards.single.tags, ['英语']);
  });

  testWidgets('图片遮挡：没有附件图片时给提示', (tester) async {
    await pumpPage(tester);
    await selectTemplate(tester, '图片遮挡');

    await tester.tap(find.byKey(const Key('add-card-button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('先去笔记里插入一张图片'), findsOneWidget);
  });

  testWidgets('图片遮挡：选附件图片进入框选页', (tester) async {
    await state.writeAttachment([1, 2, 3], 'pic.png');
    await pumpPage(tester);
    await selectTemplate(tester, '图片遮挡');

    await tester.tap(find.byKey(const Key('add-card-button')));
    await tester.pumpAndSettle();

    expect(find.text('选一张图片'), findsOneWidget);
    await tester.tap(find.text('Attachments/pic.png'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(OcclusionPage), findsOneWidget);

    // 退出（避免页面里的加载动画一直转）
    await tester.pageBack();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(OcclusionPage), findsNothing);
  });

  testWidgets('牌组面板：选中后副标题显示已选', (tester) async {
    await state.createDeck('英语');
    await pumpPage(tester);

    await tester.tap(find.byKey(const Key('panel-deck')));
    await tester.pumpAndSettle();

    // 展开后列表里能看到卡组（面板项 + 下方卡组卡片）
    expect(find.text('英语'), findsNWidgets(2));

    await tester.tap(find.text('英语').first);
    await tester.pumpAndSettle();
    // 收起后副标题带「已选：」
    expect(find.text('已选：英语'), findsOneWidget);
  });
}
