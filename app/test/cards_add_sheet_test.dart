import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/media_picker.dart';
import 'package:notecode_app/pages/cards_page.dart';
import 'package:notecode_app/pages/occlusion_page.dart';
import 'package:notecode_app/widgets/add_card_sheet.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

/// 假的相册选择器：不碰系统相册，直接返回一张图。
class _FakePicker implements MediaPicker {
  @override
  Future<PickedMedia?> pickImage() async =>
      const PickedMedia(path: '/tmp/picked.png', kind: nc.MediaKind.image);

  @override
  Future<PickedMedia?> pickVideo() async => null;
}

/// 添加卡片弹层：卡组 / 模板 / 标签 / 内容一屏 + 连续添加。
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

  /// 打开「添加卡片」弹层。
  Future<void> openSheet(WidgetTester tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const Key('cards-fab')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-add-card')));
    await tester.pumpAndSettle();
  }

  /// 弹层可能比屏幕高，点之前先滚到可见。
  Future<void> tapVisible(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> pickTemplate(WidgetTester tester, String nameKey) async {
    await tester.tap(find.byKey(Key('add-template-$nameKey')));
    await tester.pumpAndSettle();
  }

  testWidgets('弹层：卡组 / 模板 / 标签 / 内容同屏可见', (tester) async {
    await openSheet(tester);

    expect(find.byKey(const Key('add-sheet')), findsOneWidget);
    expect(find.text('添加卡片'), findsOneWidget);
    expect(find.text('保存到：默认'), findsOneWidget);
    expect(find.byKey(const Key('add-deck-默认')), findsOneWidget);
    expect(find.byKey(const Key('add-new-deck')), findsOneWidget);
    expect(find.byKey(const Key('add-template-cloze')), findsOneWidget);
    expect(find.byKey(const Key('add-template-basic')), findsOneWidget);
    expect(find.byKey(const Key('add-template-occlusion')), findsOneWidget);
    expect(find.byKey(const Key('add-cloze-input')), findsOneWidget);
    expect(find.byKey(const Key('add-tag-input')), findsOneWidget);
    expect(find.text('添加填空卡片'), findsOneWidget);
  });

  testWidgets('弹层：换模板后内容区和按钮文案跟着变', (tester) async {
    await openSheet(tester);

    await pickTemplate(tester, 'basic');
    expect(find.text('添加问答卡片'), findsOneWidget);
    expect(find.byKey(const Key('add-front-input')), findsOneWidget);
    expect(find.byKey(const Key('add-back-input')), findsOneWidget);
    expect(find.byKey(const Key('add-cloze-input')), findsNothing);

    await pickTemplate(tester, 'occlusion');
    expect(find.text('选一张图片开始框选'), findsNWidgets(2)); // 按钮 + 选图入口
    expect(find.byKey(const Key('add-occ-pick')), findsOneWidget);

    await pickTemplate(tester, 'cloze');
    expect(find.text('添加填空卡片'), findsOneWidget);
    expect(find.byKey(const Key('add-cloze-input')), findsOneWidget);
  });

  testWidgets('填空：没有 == 时提示且不建卡', (tester) async {
    await openSheet(tester);

    await tester.enterText(
      find.byKey(const Key('add-cloze-input')),
      '普通文字没有挖空',
    );
    await tapVisible(tester, const Key('add-submit'));

    expect(find.text('要用 ==双等号== 标出挖空的部分'), findsOneWidget);
    expect(state.cardIndex.cards, isEmpty);
    // 弹层没关，输入也还在，方便改
    expect(find.byKey(const Key('add-sheet')), findsOneWidget);
  });

  testWidgets('填空：带 == 建卡，弹层不关、内容清空', (tester) async {
    await openSheet(tester);

    await tester.enterText(
      find.byKey(const Key('add-cloze-input')),
      '==挖空== 后面的文字',
    );
    await tapVisible(tester, const Key('add-submit'));

    final cards = state.cardIndex.cards;
    expect(cards, hasLength(1));
    expect(cards.single.type, nc.CardType.cloze);
    expect(cards.single.anchor, '==挖空== 后面的文字');
    expect(cards.single.deck, '默认');
    expect(find.textContaining('已添加 1 张填空题到「默认」'), findsOneWidget);

    // 连续添加：弹层还在、输入框已清空
    expect(find.byKey(const Key('add-sheet')), findsOneWidget);
    final field =
        tester.widget<TextField>(find.byKey(const Key('add-cloze-input')));
    expect(field.controller!.text, isEmpty);

    // 「完成」退出
    await tester.tap(find.byKey(const Key('add-done')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('add-sheet')), findsNothing);
    // 回到列表，默认卡组已出现
    expect(find.byKey(const Key('deck-card-默认')), findsOneWidget);
  });

  testWidgets('填空：空内容提示先写点内容', (tester) async {
    await openSheet(tester);

    await tapVisible(tester, const Key('add-submit'));
    expect(find.text('先写点内容'), findsOneWidget);
    expect(state.cardIndex.cards, isEmpty);
  });

  testWidgets('问答：正反面写进锚点', (tester) async {
    await openSheet(tester);
    await pickTemplate(tester, 'basic');

    await tester.enterText(
      find.byKey(const Key('add-front-input')),
      '什么是闭包？',
    );
    await tester.enterText(
      find.byKey(const Key('add-back-input')),
      '函数与其词法环境',
    );
    await tapVisible(tester, const Key('add-submit'));

    final cards = state.cardIndex.cards;
    expect(cards, hasLength(1));
    expect(cards.single.type, nc.CardType.basic);
    final parts = nc.splitBasicAnchor(cards.single.anchor!);
    expect(parts.front, '什么是闭包？');
    expect(parts.back, '函数与其词法环境');
    expect(find.textContaining('已添加 1 张问答题'), findsOneWidget);
  });

  testWidgets('问答：正面或背面为空时提示', (tester) async {
    await openSheet(tester);
    await pickTemplate(tester, 'basic');

    await tapVisible(tester, const Key('add-submit'));
    expect(find.text('正面不能为空'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('add-front-input')), '只有正面');
    await tapVisible(tester, const Key('add-submit'));
    expect(find.text('背面不能为空'), findsOneWidget);
    expect(state.cardIndex.cards, isEmpty);
  });

  testWidgets('标签：添加后带进新卡', (tester) async {
    await openSheet(tester);

    await tester.enterText(find.byKey(const Key('add-tag-input')), '英语');
    await tapVisible(tester, const Key('add-tag-confirm'));
    expect(find.byKey(const Key('add-tag-chip-英语')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('add-cloze-input')),
      '==记忆点== 在这里',
    );
    await tapVisible(tester, const Key('add-submit'));

    expect(state.cardIndex.cards.single.tags, ['英语']);
  });

  testWidgets('遮挡：没有附件图片时仍能从相册选', (tester) async {
    await openSheet(tester);
    await pickTemplate(tester, 'occlusion');

    await tapVisible(tester, const Key('add-occ-pick'));

    // 相册入口始终在；没有已有图片时不显示「选已有图片」
    expect(find.byKey(const Key('add-pick-gallery')), findsOneWidget);
    expect(find.byKey(const Key('add-pick-existing')), findsNothing);
    expect(find.byKey(const Key('add-sheet')), findsOneWidget);
  });

  testWidgets('遮挡：选附件图片后关弹层进框选页', (tester) async {
    await state.writeAttachment([1, 2, 3], 'pic.png');
    await openSheet(tester);
    await pickTemplate(tester, 'occlusion');

    await tapVisible(tester, const Key('add-occ-pick'));
    expect(find.byKey(const Key('add-pick-gallery')), findsOneWidget);
    await tester.tap(find.byKey(const Key('add-pick-existing')));
    await tester.pumpAndSettle();
    expect(find.text('选一张图片'), findsOneWidget);

    await tester.tap(find.text('Attachments/pic.png'));
    await tester.pumpAndSettle();

    expect(find.byType(OcclusionPage), findsOneWidget);
    expect(find.byKey(const Key('add-sheet')), findsNothing);

    // 退出框选页回到闪卡页
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(OcclusionPage), findsNothing);
    expect(find.byKey(const Key('cards-fab')), findsOneWidget);
  });

  testWidgets('弹层里新建卡组：空名 / 重名提示，成功后自动选中', (tester) async {
    await openSheet(tester);

    Finder dialogInput() => find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );

    Future<void> newDeck(String name) async {
      await tapVisible(tester, const Key('add-new-deck'));
      if (name.isNotEmpty) {
        await tester.enterText(dialogInput(), name);
      }
      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
    }

    // 空名字
    await newDeck('');
    expect(find.text('卡组名称不能为空'), findsOneWidget);
    expect(state.cardIndex.deckNames(), isEmpty);

    // 成功：新卡组成为当前卡组
    await newDeck('英语');
    expect(find.byKey(const Key('add-deck-英语')), findsOneWidget);
    expect(find.text('保存到：英语'), findsOneWidget);
    expect(state.cardIndex.deckNames(), contains('英语'));

    // 重名
    await newDeck('英语');
    expect(find.text('卡组「英语」已存在'), findsOneWidget);

    // 再建一个也会自动选中
    await newDeck('编程');
    expect(find.text('保存到：编程'), findsOneWidget);
  });

  testWidgets('遮挡：从相册选图后写进附件并进框选页', (tester) async {
    AddCardResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                result = await showAddCardSheet(
                  ctx,
                  state: state,
                  picker: _FakePicker(),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add-template-occlusion')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-occ-pick')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('add-pick-gallery')), findsOneWidget);
    await tester.tap(find.byKey(const Key('add-pick-gallery')));
    await tester.pumpAndSettle();

    expect(result, isNotNull);
    expect(result!.imageUrl, 'Attachments/picked.png');
    expect(await state.listAttachments(), contains('Attachments/picked.png'));
    expect(find.byKey(const Key('add-sheet')), findsNothing);
  });
}
