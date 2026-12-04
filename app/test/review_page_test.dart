import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/review_page.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  nc.CardInfo addCard({
    String deck = '英语',
    String? anchor = '正面问题|||背面答案',
    nc.CardType type = nc.CardType.basic,
    nc.Occlusion? box,
    String? image,
  }) {
    return state.cardService!.createCard(
      type: type,
      deck: deck,
      source: 'Notes/a.md',
      anchor: anchor,
      occlusion: box,
      image: image,
    );
  }

  Future<void> pumpReview(
    WidgetTester tester, {
    String deck = '英语',
    double? imageAspect,
  }) async {
    // 用手机比例的高窗口（800 × 1400），否则三点菜单在 600 高的测试窗口里放不下
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: ReviewPage(state: state, deck: deck, imageAspect: imageAspect),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('review-menu')));
    await tester.pumpAndSettle();
  }

  ReviewInkPainter inkPainter(WidgetTester tester) =>
      tester.widget<CustomPaint>(find.byKey(const Key('review-ink'))).painter!
          as ReviewInkPainter;

  testWidgets('卡面：无背景框、四档常显、没有显示答案按钮、答案默认可见', (tester) async {
    addCard();
    await pumpReview(tester);

    // 没有「显示答案」按钮
    expect(find.text('显示答案'), findsNothing);
    // 四档常显
    expect(find.byKey(const Key('rating-again')), findsOneWidget);
    expect(find.byKey(const Key('rating-hard')), findsOneWidget);
    expect(find.byKey(const Key('rating-good')), findsOneWidget);
    expect(find.byKey(const Key('rating-easy')), findsOneWidget);
    expect(find.text('重来'), findsOneWidget);
    expect(find.text('简单'), findsOneWidget);
    // 答案直接显示
    expect(find.byKey(const Key('review-back')), findsOneWidget);
    expect(find.text('背面答案'), findsOneWidget);
    // 去背景：正面内容外面没有卡片 / DecoratedBox
    expect(find.byType(Card), findsNothing);
    expect(
      find.ancestor(
        of: find.byKey(const Key('review-front')),
        matching: find.byType(DecoratedBox),
      ),
      findsNothing,
    );
  });

  testWidgets('挖空卡正面遮住答案、背面给出原句', (tester) async {
    addCard(type: nc.CardType.cloze, anchor: '==闭包== 是函数和它的词法环境');
    await pumpReview(tester);

    expect(find.text('____ 是函数和它的词法环境'), findsOneWidget);
    expect(find.text('闭包 是函数和它的词法环境'), findsOneWidget);
  });

  testWidgets('点评分推进队列并在全部复习完后显示完成', (tester) async {
    final a = addCard(anchor: 'Q1|||A1');
    addCard(anchor: 'Q2|||A2');
    await pumpReview(tester);

    expect(find.text('Q1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rating-good')));
    await tester.pumpAndSettle();

    // 第一张记了复习（due 从 null 变成具体时间），队列走到第二张
    final reviewed = state.cardIndex.cardById(a.id)!;
    expect(reviewed.due, isNotNull);
    expect(reviewed.state, isNot(nc.CardState.newCard));
    expect(find.text('Q2'), findsOneWidget);

    await tester.tap(find.byKey(const Key('rating-easy')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('review-done')), findsOneWidget);
    expect(find.text('今日复习完成（共 2 张）'), findsOneWidget);
  });

  testWidgets('暂停的卡不进复习队列', (tester) async {
    final c = addCard();
    state.cardService!.setSuspended(c.id, true);
    await pumpReview(tester);

    expect(find.byKey(const Key('review-done')), findsOneWidget);
  });

  testWidgets('字号缩放：加减按钮改字号并夹在 50%–250%', (tester) async {
    addCard();
    await pumpReview(tester);

    expect(find.text('100%'), findsOneWidget);
    double frontSize() => tester
        .widget<Text>(find.byKey(const Key('front-text-0')))
        .style!
        .fontSize!;
    expect(frontSize(), closeTo(kReviewBaseFontSize, 0.01));

    await tester.tap(find.byKey(const Key('review-font-plus')));
    await tester.pumpAndSettle();
    expect(find.text('110%'), findsOneWidget);
    expect(frontSize(), closeTo(kReviewBaseFontSize * 1.1, 0.01));

    await tester.tap(find.byKey(const Key('review-font-minus')));
    await tester.tap(find.byKey(const Key('review-font-minus')));
    await tester.pumpAndSettle();
    expect(find.text('90%'), findsOneWidget);

    // 下限 / 上限
    for (var i = 0; i < 20; i++) {
      await tester.tap(find.byKey(const Key('review-font-minus')));
    }
    await tester.pumpAndSettle();
    expect(find.text('50%'), findsOneWidget);

    for (var i = 0; i < 40; i++) {
      await tester.tap(find.byKey(const Key('review-font-plus')));
    }
    await tester.pumpAndSettle();
    expect(find.text('250%'), findsOneWidget);
  });

  testWidgets('字号设置会存进 prefs', (tester) async {
    addCard();
    await pumpReview(tester);
    await tester.tap(find.byKey(const Key('review-font-plus')));
    await tester.pumpAndSettle();

    final prefs = await state.readPrefs();
    expect((prefs['reviewFontScale'] as num).toDouble(), closeTo(1.1, 0.001));
  });

  testWidgets('打开「显示下次复习时长」后四档带间隔', (tester) async {
    addCard();
    await pumpReview(tester);

    expect(find.byKey(const Key('rating-interval-good')), findsNothing);

    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-toggle-interval')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('rating-interval-again')), findsOneWidget);
    expect(find.byKey(const Key('rating-interval-good')), findsOneWidget);
    expect(find.byKey(const Key('rating-interval-easy')), findsOneWidget);

    final prefs = await state.readPrefs();
    expect(prefs['reviewShowNextInterval'], isTrue);
  });

  testWidgets('卡组面包屑开关：卡组路径用 › 连接', (tester) async {
    addCard(deck: '英语/语法');
    await pumpReview(tester, deck: '英语/语法');

    expect(find.byKey(const Key('deck-breadcrumb')), findsNothing);

    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-toggle-breadcrumb')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('deck-breadcrumb')), findsOneWidget);
    expect(find.text('英语 › 语法'), findsOneWidget);
  });

  testWidgets('三点菜单：暂停卡片后从队列移走', (tester) async {
    final c = addCard();
    await pumpReview(tester);

    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-card:suspend')));
    await tester.pumpAndSettle();

    expect(state.cardIndex.cardById(c.id)!.suspended, isTrue);
    expect(find.byKey(const Key('review-done')), findsOneWidget);
  });

  testWidgets('三点菜单：搁置卡片写 bury 时间', (tester) async {
    final c = addCard();
    await pumpReview(tester);

    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-card:bury')));
    await tester.pumpAndSettle();

    expect(state.cardIndex.cardById(c.id)!.buriedUntil, isNotNull);
    expect(find.byKey(const Key('review-done')), findsOneWidget);
  });

  testWidgets('三点菜单：移动卡组', (tester) async {
    final c = addCard();
    await state.createDeck('二组');
    await pumpReview(tester);

    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-card:moveDeck')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('move-deck-二组')));
    await tester.pumpAndSettle();

    expect(state.cardIndex.cardById(c.id)!.deck, '二组');
  });

  testWidgets('三点菜单：编辑内容与标签', (tester) async {
    final c = addCard();
    await pumpReview(tester);

    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-card:editContent')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '新正面|||新背面');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(state.cardIndex.cardById(c.id)!.anchor, '新正面|||新背面');
    expect(find.text('新正面'), findsOneWidget);

    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-card:editTags')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '英语,语法');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(state.cardIndex.cardById(c.id)!.tags, ['英语', '语法']);
  });

  testWidgets('三点菜单：删除笔记要先确认', (tester) async {
    final c = addCard();
    await pumpReview(tester);

    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-card:delete')));
    await tester.pumpAndSettle();
    expect(find.text('删除这张卡？'), findsOneWidget);

    await tester.tap(find.byKey(const Key('confirm-delete-card')));
    await tester.pumpAndSettle();

    expect(state.cardIndex.cardById(c.id), isNull);
    expect(find.byKey(const Key('review-done')), findsOneWidget);
  });

  testWidgets('图片遮挡卡：显示遮罩，点图片揭示', (tester) async {
    addCard(
      type: nc.CardType.occlusion,
      anchor: null,
      image: 'Attachments/pic.png',
      box: const nc.Occlusion(x: 0.2, y: 0.3, w: 0.4, h: 0.2),
    );
    await pumpReview(tester, imageAspect: 1.0);

    expect(find.byKey(const Key('occlusion-mask-0')), findsOneWidget);
    expect(find.text('点图片显示答案'), findsOneWidget);

    await tester.tap(find.byKey(const Key('occlusion-image')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('occlusion-mask-0')), findsNothing);
    expect(find.text('已显示遮挡区域'), findsOneWidget);
  });

  testWidgets('写字笔：拖动产生笔迹，翻卡后清空', (tester) async {
    addCard(anchor: 'Q1|||A1');
    addCard(anchor: 'Q2|||A2');
    await pumpReview(tester);

    // 默认顶栏就有写字笔
    await tester.tap(find.byKey(const Key('tool-pen')));
    await tester.pumpAndSettle();
    final area = tester.getRect(find.byKey(const Key('review-ink-input')));
    await tester.dragFrom(area.center, const Offset(40, 30));
    await tester.pumpAndSettle();

    expect(inkPainter(tester).strokes, isNotEmpty);

    await tester.tap(find.byKey(const Key('rating-good')));
    await tester.pumpAndSettle();

    expect(inkPainter(tester).strokes, isEmpty);
  });

  testWidgets('橡皮：擦过笔迹就删掉', (tester) async {
    addCard();
    await pumpReview(tester);

    await tester.tap(find.byKey(const Key('tool-pen')));
    await tester.pumpAndSettle();
    final area = tester.getRect(find.byKey(const Key('review-ink-input')));
    await tester.dragFrom(area.center, const Offset(40, 30));
    await tester.pumpAndSettle();
    expect(inkPainter(tester).strokes, isNotEmpty);

    // 从二级菜单切到橡皮
    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-tool-eraser')));
    await tester.pumpAndSettle();

    final area2 = tester.getRect(find.byKey(const Key('review-ink-input')));
    await tester.dragFrom(
      area2.center + const Offset(20, 15),
      const Offset(4, 4),
    );
    await tester.pumpAndSettle();

    expect(inkPainter(tester).strokes, isEmpty);
  });

  testWidgets('自定义工具栏：把写字笔挪到二级后顶栏消失、菜单里出现', (tester) async {
    addCard();
    await pumpReview(tester);

    expect(find.byKey(const Key('tool-pen')), findsOneWidget);

    await openMenu(tester);
    await tester.tap(find.byKey(const Key('menu-tools-layout')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('slot-pen')),
        matching: find.text('二级'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tool-pen')), findsNothing);

    await openMenu(tester);
    expect(find.byKey(const Key('menu-tool-pen')), findsOneWidget);
  });

  testWidgets('卡片内图片长按调宽度并写进 media.json', (tester) async {
    addCard(anchor: '看图![](Attachments/p.png)|||答案');
    await pumpReview(tester);

    final media = find.byKey(const Key('card-media-Attachments/p.png'));
    expect(media, findsOneWidget);

    await tester.longPress(media);
    await tester.pumpAndSettle();
    expect(find.text('宽度 50%'), findsOneWidget);

    await tester.tap(find.text('宽度 50%'));
    await tester.pumpAndSettle();

    final index = await state.readMediaIndex();
    expect(index.widthOf('Attachments/p.png'), closeTo(0.5, 0.001));
  });

  // ── v1.6：激光轨迹与笔宽（PRD 16） ──────────────
  Future<void> drawLaser(
    WidgetTester tester,
    Offset start, {
    int steps = 8,
    double dx = 6,
    double dy = 4,
  }) async {
    final g = await tester.startGesture(start);
    await tester.pump();
    for (var i = 0; i < steps; i++) {
      await g.moveBy(Offset(dx, dy));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pump();
  }

  testWidgets('[F-47] 激光笔：拖动留下轨迹，翻卡清空', (tester) async {
    addCard();
    addCard(anchor: '第二张|||答案二');
    await pumpReview(tester);
    await tester.tap(find.byKey(const Key('tool-laser')));
    await tester.pump();

    final area = tester.getRect(find.byKey(const Key('review-ink-input')));
    await drawLaser(tester, area.center);

    final painter = inkPainter(tester);
    expect(painter.laserTrails.length, 1);
    expect(painter.laserTrails.values.first.length, greaterThan(1));

    await tester.tap(find.byKey(const Key('rating-good')));
    await tester.pumpAndSettle();
    expect(inkPainter(tester).laserTrails, isEmpty);
  });

  testWidgets('[F-47] 激光笔：超过寿命后轨迹清空', (tester) async {
    addCard();
    addCard(anchor: '第二张|||答案二');
    await pumpReview(tester);
    await tester.tap(find.byKey(const Key('tool-laser')));
    await tester.pump();

    final area = tester.getRect(find.byKey(const Key('review-ink-input')));
    await drawLaser(tester, area.center);
    expect(inkPainter(tester).laserTrails, isNotEmpty);

    await tester.pump(const Duration(seconds: 3));
    expect(inkPainter(tester).laserTrails, isEmpty);
  });

  testWidgets('[F-47] 激光笔：两根手指各一条轨迹，互不连线', (tester) async {
    addCard();
    addCard(anchor: '第二张|||答案二');
    await pumpReview(tester);
    await tester.tap(find.byKey(const Key('tool-laser')));
    await tester.pump();

    final area = tester.getRect(find.byKey(const Key('review-ink-input')));
    final g1 = await tester.startGesture(area.center - const Offset(40, 0));
    final g2 = await tester.startGesture(area.center + const Offset(40, 0));
    await tester.pump();
    for (var i = 0; i < 5; i++) {
      await g1.moveBy(const Offset(4, 3));
      await g2.moveBy(const Offset(-4, 3));
      await tester.pump(const Duration(milliseconds: 16));
    }
    final painter = inkPainter(tester);
    expect(painter.laserTrails.length, 2);
    await g1.up();
    await g2.up();
    await tester.pump();
  });

  testWidgets('[F-47] 笔宽：菜单入口存在、滑杆改值后写入偏好', (tester) async {
    addCard();
    await pumpReview(tester);

    await openMenu(tester);
    expect(find.textContaining('写字笔粗细'), findsWidgets);
    expect(find.textContaining('激光笔粗细'), findsWidgets);

    await tester.tap(find.textContaining('写字笔粗细').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('width-sheet-title')), findsOneWidget);
    expect(find.text('写字笔粗细'), findsWidgets);

    await tester.drag(find.byKey(const Key('width-slider')), const Offset(80, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('width-done')));
    await tester.pumpAndSettle();

    final prefs = await state.readPrefs();
    expect((prefs['reviewPenWidth'] as num).toDouble(), greaterThan(2.5));
  });

  testWidgets('[F-47] 笔宽：重新打开复习页时读回偏好', (tester) async {
    addCard();
    final prefs = await state.readPrefs();
    prefs['reviewLaserWidth'] = 6.0;
    await state.writePrefs(prefs);

    await pumpReview(tester);
    final painter = inkPainter(tester);
    expect(painter.laserWidth, closeTo(6.0, 0.001));
  });
}
