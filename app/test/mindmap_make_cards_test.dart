import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/mindmap_page.dart';

/// F-34 整图生成闪卡：导图右上角 ✨ 把整张图里 ==挖空== 的节点批量做成卡。
void main() {
  Future<AppState> makeState() async {
    final state = AppState(inMemory: true);
    await state.init();
    await state.writeMindmap('t', '- 光合作用\n  - ==叶绿体==\n  - ==光照==\n');
    return state;
  }

  testWidgets('✨ 整图制卡：两个挖空节点生成两张卡并落盘', (tester) async {
    final state = await makeState();

    await tester.pumpWidget(
      MaterialApp(home: MindmapPage(state: state, name: 't')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.auto_awesome_outlined));
    await tester.pumpAndSettle();
    expect(find.text('整图生成闪卡'), findsOneWidget);

    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.text('已生成 2 张卡到卡组「默认」'), findsOneWidget);
    expect(state.cardIndex.cards.length, 2);
    expect(
      state.cardIndex.cards.every((c) => c.source == 'Mindmaps/t.md'),
      isTrue,
      reason: '卡片要记住来源导图，复习时才能跳回去',
    );
    final anchors = state.cardIndex.cards.map((c) => c.anchor ?? '').toList();
    expect(anchors.any((a) => a.contains('叶绿体')), isTrue);
    expect(anchors.any((a) => a.contains('光照')), isTrue);

    // 让 SnackBar 的 4 秒计时器走完，否则测试结束时会报 pending timer
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('✨ 整图制卡：没有挖空节点时给提示且不建卡', (tester) async {
    final state = AppState(inMemory: true);
    await state.init();
    await state.writeMindmap('t', '- 光合作用\n  - 叶绿体\n');

    await tester.pumpWidget(
      MaterialApp(home: MindmapPage(state: state, name: 't')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.auto_awesome_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(
      find.text('没找到挖空节点。在节点文字里用 ==文字== 标出要背的部分。'),
      findsOneWidget,
    );
    expect(state.cardIndex.cards, isEmpty);

    // 让 SnackBar 的 4 秒计时器走完，否则测试结束时会报 pending timer
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
