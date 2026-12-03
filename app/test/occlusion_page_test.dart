import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/occlusion_page.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute(
                    builder: (_) => OcclusionPage(
                      state: state,
                      imageUrl: 'Attachments/pic.png',
                      source: 'Notes/a.md',
                      aspectOverride: 1.0,
                    ),
                  ),
                ),
                child: const Text('打开遮挡页'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开遮挡页'));
    await tester.pumpAndSettle();
  }

  Future<void> dragBox(WidgetTester tester, Rect from, Rect to) async {
    final rect = tester.getRect(find.byKey(const Key('occlusion-canvas')));
    final start = Offset(
      rect.left + rect.width * from.left,
      rect.top + rect.height * from.top,
    );
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(Offset(rect.width * (to.left - from.left), 0));
    await tester.pump();
    await gesture.moveBy(Offset(0, rect.height * (to.top - from.top)));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('页面显示图片与提示', (tester) async {
    await pumpPage(tester);
    expect(find.text('图片遮挡'), findsOneWidget);
    expect(find.textContaining('拖动框选'), findsOneWidget);
    expect(find.text('先框选区域'), findsOneWidget);
  });

  testWidgets('没有框选时点生成会提示', (tester) async {
    await pumpPage(tester);
    await tester.tap(find.byKey(const Key('occlusion-generate')));
    await tester.pumpAndSettle();
    expect(find.textContaining('先在图片上拖出'), findsOneWidget);
  });

  testWidgets('框选一个区域 → 生成一张遮挡卡（坐标归一化）', (tester) async {
    await pumpPage(tester);

    await dragBox(
      tester,
      const Rect.fromLTWH(0.2, 0.2, 0, 0),
      const Rect.fromLTWH(0.6, 0.6, 0, 0),
    );

    expect(find.textContaining('已框选 1 处'), findsOneWidget);
    expect(find.text('生成 1 张遮挡卡'), findsOneWidget);

    await tester.tap(find.text('生成 1 张遮挡卡'));
    await tester.pumpAndSettle();
    // 卡组对话框
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    final cards = state.cardIndex.cards
        .where((c) => c.type == nc.CardType.occlusion)
        .toList();
    expect(cards, hasLength(1));
    final box = cards.single.occlusion!;
    expect(box.x, closeTo(0.2, 0.03));
    expect(box.y, closeTo(0.2, 0.03));
    expect(box.w, closeTo(0.4, 0.03));
    expect(box.h, closeTo(0.4, 0.03));
    expect(cards.single.image, 'Attachments/pic.png');
    expect(cards.single.deck, '默认');
    expect(cards.single.source, 'Notes/a.md');
  });

  testWidgets('多个框 → 多张卡', (tester) async {
    await pumpPage(tester);
    await dragBox(
      tester,
      const Rect.fromLTWH(0.1, 0.1, 0, 0),
      const Rect.fromLTWH(0.3, 0.3, 0, 0),
    );
    await dragBox(
      tester,
      const Rect.fromLTWH(0.5, 0.5, 0, 0),
      const Rect.fromLTWH(0.8, 0.8, 0, 0),
    );

    expect(find.text('生成 2 张遮挡卡'), findsOneWidget);
  });

  testWidgets('撤销与清空', (tester) async {
    await pumpPage(tester);
    await dragBox(
      tester,
      const Rect.fromLTWH(0.1, 0.1, 0, 0),
      const Rect.fromLTWH(0.3, 0.3, 0, 0),
    );
    await dragBox(
      tester,
      const Rect.fromLTWH(0.5, 0.5, 0, 0),
      const Rect.fromLTWH(0.8, 0.8, 0, 0),
    );
    expect(find.text('生成 2 张遮挡卡'), findsOneWidget);

    await tester.tap(find.byKey(const Key('occlusion-undo')));
    await tester.pumpAndSettle();
    expect(find.text('生成 1 张遮挡卡'), findsOneWidget);

    await tester.tap(find.byKey(const Key('occlusion-clear')));
    await tester.pumpAndSettle();
    expect(find.text('先框选区域'), findsOneWidget);
  });

  testWidgets('太小的框被忽略', (tester) async {
    await pumpPage(tester);
    final rect = tester.getRect(find.byKey(const Key('occlusion-canvas')));
    final gesture = await tester.startGesture(
      Offset(rect.left + 20, rect.top + 20),
    );
    await gesture.moveBy(const Offset(3, 3));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.text('先框选区域'), findsOneWidget);
  });
}
