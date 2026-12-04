import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/card_manager_page.dart';
import 'package:notecode_app/pages/editor_page.dart';
import 'package:notecode_app/pages/occlusion_page.dart';
import 'package:notecode_app/widgets/card_detail_sheet.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

/// 卡片管理器：搜索 / 筛选 / 排序 / 详情 / 单张操作 / 多选批量。
void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  nc.CardInfo addCard({
    nc.CardType type = nc.CardType.cloze,
    String deck = '英语',
    String? anchor = '==挖空== 内容',
    String source = 'Notes/英语.md',
    nc.CardState cardState = nc.CardState.newCard,
    DateTime? due,
    int reps = 0,
    List<String> tags = const <String>[],
    bool suspended = false,
    DateTime? buriedUntil,
    String? image,
  }) {
    final card = state.cardService!.createCard(
      type: type,
      deck: deck,
      source: source,
      anchor: anchor,
      image: image,
    );
    card.state = cardState;
    card.due = due;
    card.reps = reps;
    card.tags = List<String>.of(tags);
    card.suspended = suspended;
    card.buriedUntil = buriedUntil;
    return card;
  }

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(home: CardManagerPage(state: state)),
    );
    await tester.pumpAndSettle();
  }

  Finder row(String id) => find.byKey(Key('card-row-$id'));

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  /// 打开某张卡的详情弹层。
  Future<void> openDetail(WidgetTester tester, String id) async {
    await tester.tap(row(id));
    await tester.pumpAndSettle();
    expect(find.byType(CardDetailSheet), findsOneWidget);
  }

  String summaryText(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('cm-summary'))).data!;

  testWidgets('初始列出全部卡片并显示统计', (tester) async {
    addCard(anchor: 'A ==挖空== 一');
    addCard(anchor: 'B ==挖空== 二', cardState: nc.CardState.review);
    addCard(
      type: nc.CardType.basic,
      anchor: '问题|||答案',
      cardState: nc.CardState.learning,
    );
    await pump(tester);

    expect(find.byType(InkWell), findsWidgets);
    expect(summaryText(tester), '共 3 张 · 新 1 · 学 1 · 复 1');
    expect(find.byKey(const Key('cm-search')), findsOneWidget);
  });

  testWidgets('搜索：命中内容后只留一张，统计行变筛选口径', (tester) async {
    final a = addCard(anchor: 'Ubiquitous 的意思是 ==无处不在的==');
    addCard(anchor: '什么是闭包？|||函数', type: nc.CardType.basic);
    await pump(tester);

    await tester.enterText(find.byKey(const Key('cm-search')), '无处不在');
    await tester.pumpAndSettle();

    expect(row(a.id), findsOneWidget);
    expect(summaryText(tester), '筛选出 1 张（全部 2 张）');
  });

  testWidgets('搜索：清空后恢复全部', (tester) async {
    addCard(anchor: 'A ==挖空==');
    addCard(anchor: 'B ==挖空==');
    await pump(tester);

    await tester.enterText(find.byKey(const Key('cm-search')), 'A');
    await tester.pumpAndSettle();
    expect(summaryText(tester), contains('筛选出 1 张'));

    await tapKey(tester, 'cm-search-clear');
    expect(summaryText(tester), '共 2 张 · 新 2 · 学 0 · 复 0');
  });

  testWidgets('空结果：给提示并能一键清除筛选', (tester) async {
    addCard(anchor: 'A ==挖空==');
    await pump(tester);

    await tester.enterText(find.byKey(const Key('cm-search')), '不存在的词');
    await tester.pumpAndSettle();
    expect(find.text('没有符合条件的卡片'), findsOneWidget);

    await tapKey(tester, 'cm-clear-filter');
    expect(find.text('没有符合条件的卡片'), findsNothing);
    expect(summaryText(tester), '共 1 张 · 新 1 · 学 0 · 复 0');
  });

  testWidgets('筛选：按卡组', (tester) async {
    final en = addCard(deck: '英语', anchor: 'EN ==挖空==');
    final dev = addCard(deck: '编程', anchor: 'DEV ==挖空==');
    await pump(tester);

    await tapKey(tester, 'cm-filter-deck');
    await tapKey(tester, 'deck-pick-编程');

    expect(row(dev.id), findsOneWidget);
    expect(row(en.id), findsNothing);
    expect(find.text('卡组：编程'), findsOneWidget);
  });

  testWidgets('筛选：按模板', (tester) async {
    final cloze = addCard(anchor: '==挖空== 卡');
    final basic = addCard(
      type: nc.CardType.basic,
      anchor: '问题|||答案',
    );
    await pump(tester);

    await tapKey(tester, 'cm-filter-type');
    await tapKey(tester, 'cm-pick-问答题');

    expect(row(basic.id), findsOneWidget);
    expect(row(cloze.id), findsNothing);
    expect(find.text('模板：问答题'), findsOneWidget);
  });

  testWidgets('筛选：只看暂停', (tester) async {
    final normal = addCard(anchor: '正常 ==挖空==');
    final paused = addCard(anchor: '暂停 ==挖空==', suspended: true);
    await pump(tester);

    await tapKey(tester, 'cm-filter-state');
    await tapKey(tester, 'cm-pick-暂停');

    expect(row(paused.id), findsOneWidget);
    expect(row(normal.id), findsNothing);
    expect(find.text('暂停'), findsWidgets);
  });

  testWidgets('筛选：只看搁置（明天的搁置才算）', (tester) async {
    final normal = addCard(anchor: '正常 ==挖空==');
    final buried = addCard(
      anchor: '搁置 ==挖空==',
      buriedUntil: DateTime.now().add(const Duration(days: 1)),
    );
    await pump(tester);

    await tapKey(tester, 'cm-filter-state');
    await tapKey(tester, 'cm-pick-搁置');

    expect(row(buried.id), findsOneWidget);
    expect(row(normal.id), findsNothing);
  });

  testWidgets('排序：按复习次数，次数多的在前', (tester) async {
    final many = addCard(anchor: '复习多次 ==挖空==', reps: 9);
    final few = addCard(anchor: '复习少 ==挖空==', reps: 1);
    await pump(tester);

    await tapKey(tester, 'cm-filter-sort');
    await tapKey(tester, 'cm-pick-复习次数');

    final manyY = tester.getTopLeft(row(many.id)).dy;
    final fewY = tester.getTopLeft(row(few.id)).dy;
    expect(manyY, lessThan(fewY));
    expect(find.text('排序：复习次数'), findsOneWidget);
  });

  testWidgets('详情：填空卡显示内容与统计', (tester) async {
    final c = addCard(
      anchor: 'Flutter 的 ==Provider== 模式',
      cardState: nc.CardState.review,
      reps: 4,
      tags: const ['Flutter'],
      due: DateTime.now().add(const Duration(days: 3)),
    );
    await pump(tester);
    await openDetail(tester, c.id);

    expect(find.text('填空题 · 英语'), findsOneWidget);
    expect(find.text('挖空内容'), findsOneWidget);
    expect(find.textContaining('#Flutter'), findsWidgets);
    expect(find.textContaining('复习 4 次'), findsOneWidget);
    expect(find.byKey(const Key('detail-edit')), findsOneWidget);
    expect(find.byKey(const Key('detail-delete')), findsOneWidget);
  });

  testWidgets('详情：问答卡正反面分开显示', (tester) async {
    final c = addCard(
      type: nc.CardType.basic,
      anchor: '什么是闭包？|||函数与词法环境',
    );
    await pump(tester);
    await openDetail(tester, c.id);

    expect(find.text('正面'), findsOneWidget);
    expect(find.text('背面'), findsOneWidget);
    // 列表行预览也可能显示正面，所以限定在详情弹层里找
    expect(
      find.descendant(
        of: find.byType(CardDetailSheet),
        matching: find.text('什么是闭包？'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(CardDetailSheet),
        matching: find.text('函数与词法环境'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('详情：遮挡卡显示图片名', (tester) async {
    final c = addCard(
      type: nc.CardType.occlusion,
      anchor: null,
      image: 'Attachments/arch.png',
    );
    await pump(tester);
    await openDetail(tester, c.id);

    expect(find.text('arch.png'), findsOneWidget);
    expect(find.text('遮挡区 1 个'), findsOneWidget);
  });

  testWidgets('编辑内容：保存后卡片锚点更新', (tester) async {
    final c = addCard(anchor: '==旧的== 挖空');
    await pump(tester);
    await openDetail(tester, c.id);

    await tapKey(tester, 'detail-edit');
    expect(find.text('编辑内容'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('edit-content-input')),
      '==新的== 挖空',
    );
    await tapKey(tester, 'edit-save');

    expect(state.cardIndex.cardById(c.id)!.anchor, '==新的== 挖空');
    expect(find.textContaining('已保存'), findsOneWidget);
  });

  testWidgets('编辑内容：缺 == 时拦下并保留对话框', (tester) async {
    final c = addCard(anchor: '==旧的== 挖空');
    await pump(tester);
    await openDetail(tester, c.id);

    await tapKey(tester, 'detail-edit');
    await tester.enterText(
      find.byKey(const Key('edit-content-input')),
      '没有挖空的句子',
    );
    await tapKey(tester, 'edit-save');

    expect(find.text('要用 ==双等号== 标出挖空的部分'), findsOneWidget);
    expect(find.text('编辑内容'), findsOneWidget);
    expect(state.cardIndex.cardById(c.id)!.anchor, '==旧的== 挖空');
  });

  testWidgets('遮挡卡：编辑内容是「重新框选」，进框选页', (tester) async {
    final c = addCard(
      type: nc.CardType.occlusion,
      anchor: null,
      image: 'Attachments/arch.png',
    );
    await pump(tester);
    await openDetail(tester, c.id);

    expect(find.text('重新框选'), findsOneWidget);
    await tapKey(tester, 'detail-edit');

    expect(find.byType(OcclusionPage), findsOneWidget);
    expect(state.cardIndex.cardById(c.id), isNotNull);
  });

  testWidgets('编辑内容：问答卡改正反面', (tester) async {
    final c = addCard(type: nc.CardType.basic, anchor: '旧正面|||旧背面');
    await pump(tester);
    await openDetail(tester, c.id);

    await tapKey(tester, 'detail-edit');
    await tester.enterText(find.byKey(const Key('edit-front')), '新正面');
    await tester.enterText(find.byKey(const Key('edit-back')), '新背面');
    await tapKey(tester, 'edit-save');

    final parts = nc.splitBasicAnchor(state.cardIndex.cardById(c.id)!.anchor!);
    expect(parts.front, '新正面');
    expect(parts.back, '新背面');
  });

  testWidgets('改卡组：详情里移到别的卡组', (tester) async {
    final c = addCard(deck: '英语');
    addCard(deck: '编程', anchor: '==编程== 卡');
    await pump(tester);
    await openDetail(tester, c.id);

    await tapKey(tester, 'detail-move');
    await tapKey(tester, 'deck-pick-编程');

    expect(state.cardIndex.cardById(c.id)!.deck, '编程');
    expect(find.textContaining('已移动到「编程」'), findsOneWidget);
  });

  testWidgets('改标签：逗号分隔写入', (tester) async {
    final c = addCard(tags: const ['旧']);
    await pump(tester);
    await openDetail(tester, c.id);

    await tapKey(tester, 'detail-tags');
    await tester.enterText(
      find.byKey(const Key('edit-tags-input')),
      '英语, 雅思',
    );
    await tapKey(tester, 'edit-tags-save');

    expect(state.cardIndex.cardById(c.id)!.tags, ['英语', '雅思']);
  });

  testWidgets('暂停与恢复：状态与徽标', (tester) async {
    final c = addCard();
    await pump(tester);
    await openDetail(tester, c.id);

    await tapKey(tester, 'detail-suspend');
    expect(state.cardIndex.cardById(c.id)!.suspended, isTrue);
    expect(find.text('暂停'), findsOneWidget);

    await openDetail(tester, c.id);
    await tapKey(tester, 'detail-suspend');
    expect(state.cardIndex.cardById(c.id)!.suspended, isFalse);
    expect(find.text('暂停'), findsNothing);
  });

  testWidgets('搁置与取消搁置：写 bury 时间', (tester) async {
    final c = addCard();
    await pump(tester);
    await openDetail(tester, c.id);

    await tapKey(tester, 'detail-bury');
    expect(state.cardIndex.cardById(c.id)!.buriedUntil, isNotNull);
    expect(find.text('搁置'), findsOneWidget);

    await openDetail(tester, c.id);
    await tapKey(tester, 'detail-bury');
    expect(state.cardIndex.cardById(c.id)!.buriedUntil, isNull);
  });

  testWidgets('删除：取消不删、确认后删掉', (tester) async {
    final c = addCard();
    await pump(tester);
    await openDetail(tester, c.id);

    await tapKey(tester, 'detail-delete');
    expect(find.text('删除这张卡片？'), findsOneWidget);
    await tapKey(tester, 'confirm-delete-cards');
    expect(state.cardIndex.cards, isEmpty);
    expect(find.textContaining('还没有卡片'), findsOneWidget);
  });

  testWidgets('删除：取消后卡片还在', (tester) async {
    final c = addCard();
    await pump(tester);
    await openDetail(tester, c.id);

    await tapKey(tester, 'detail-delete');
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(state.cardIndex.cards, hasLength(1));
    expect(row(c.id), findsOneWidget);
  });

  testWidgets('多选：批量暂停', (tester) async {
    final a = addCard(anchor: 'A ==挖空==');
    final b = addCard(anchor: 'B ==挖空==');
    final c = addCard(anchor: 'C ==挖空==');
    await pump(tester);

    await tapKey(tester, 'cm-select-btn');
    expect(find.byKey(const Key('cm-selbar')), findsOneWidget);

    await tester.tap(row(a.id));
    await tester.tap(row(b.id));
    await tester.pumpAndSettle();
    expect(find.text('2 张已选'), findsOneWidget);

    await tapKey(tester, 'cm-batch-suspend');
    expect(state.cardIndex.cardById(a.id)!.suspended, isTrue);
    expect(state.cardIndex.cardById(b.id)!.suspended, isTrue);
    expect(state.cardIndex.cardById(c.id)!.suspended, isFalse);
    expect(find.byKey(const Key('cm-selbar')), findsNothing);
  });

  testWidgets('多选：批量改卡组', (tester) async {
    final a = addCard(deck: '英语', anchor: 'A ==挖空==');
    final b = addCard(deck: '英语', anchor: 'B ==挖空==');
    addCard(deck: '编程', anchor: 'C ==挖空==');
    await pump(tester);

    await tapKey(tester, 'cm-select-btn');
    await tester.tap(row(a.id));
    await tester.tap(row(b.id));
    await tester.pumpAndSettle();
    await tapKey(tester, 'cm-batch-move');
    await tapKey(tester, 'deck-pick-编程');

    expect(state.cardIndex.cardById(a.id)!.deck, '编程');
    expect(state.cardIndex.cardById(b.id)!.deck, '编程');
  });

  testWidgets('多选：批量删除要确认并显示张数', (tester) async {
    final a = addCard(anchor: 'A ==挖空==');
    final b = addCard(anchor: 'B ==挖空==');
    await pump(tester);

    await tapKey(tester, 'cm-select-btn');
    await tester.tap(row(a.id));
    await tester.tap(row(b.id));
    await tester.pumpAndSettle();
    await tapKey(tester, 'cm-batch-delete');

    expect(find.text('删除 2 张卡片？'), findsOneWidget);
    await tapKey(tester, 'confirm-delete-cards');
    expect(state.cardIndex.cards, isEmpty);
  });

  testWidgets('打开来源笔记：存在则进编辑器', (tester) async {
    await state.createNote('Notes/英语.md', body: '# 英语\n\n==挖空== 来自这篇');
    final c = addCard(source: 'Notes/英语.md');
    await pump(tester);
    await openDetail(tester, c.id);

    await tapKey(tester, 'detail-source');
    expect(find.byType(EditorPage), findsOneWidget);
  });

  testWidgets('打开来源笔记：不存在则提示', (tester) async {
    final c = addCard(source: 'Notes/没有这篇.md');
    await pump(tester);
    await openDetail(tester, c.id);

    await tapKey(tester, 'detail-source');
    expect(find.text('来源笔记不存在'), findsOneWidget);
    expect(find.byType(EditorPage), findsNothing);
  });
}
