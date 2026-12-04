import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/editor_page.dart';

/// F-12 高亮制卡：编辑器右上角 ✨ 把正文里的 ==文字== 一键做成填空卡。
///
/// 这条守的是**UI 入口到建卡的整条链路**（弹卡组框 → 建卡 → 落盘 → 提示），
/// 光有 core 的候选提取单测挡不住「按钮接错/忘了 persist」这类回归。
void main() {
  Future<AppState> makeState() async {
    final state = AppState(inMemory: true);
    await state.init();
    return state;
  }

  testWidgets('✨ 一键制卡：每个 ==高亮== 生成一张卡并落盘', (tester) async {
    final state = await makeState();
    await state.createNote(
      'Notes/t.md',
      body: '光合作用和呼吸作用的区别：==光合作用== 储存能量，==呼吸作用== 释放能量。',
    );

    await tester.pumpWidget(
      MaterialApp(home: EditorPage(state: state, notePath: 'Notes/t.md')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.auto_awesome_outlined));
    await tester.pumpAndSettle();
    expect(find.text('把高亮做成闪卡'), findsOneWidget);
    expect(find.text('确定'), findsOneWidget);

    // 用默认卡组「默认」
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.text('已生成 2 张卡到卡组「默认」'), findsOneWidget);
    expect(state.cardIndex.cards.length, 2);
    expect(
      state.cardIndex.cards.every((c) => c.deck == '默认'),
      isTrue,
      reason: '卡要落在选的卡组里',
    );
    expect(
      state.cardIndex.cards.map((c) => c.anchor ?? '').toList(),
      containsAll(<String>['==光合作用==', '==呼吸作用==']),
      reason: '锚点必须是原文里的高亮片段，否则复习时找不到出处',
    );

    // 让 SnackBar 的 4 秒计时器走完，否则测试结束时会报 pending timer
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('✨ 一键制卡：没有高亮时给提示且不建空卡', (tester) async {
    final state = await makeState();
    await state.createNote('Notes/t.md', body: '这段文字没有高亮。');

    await tester.pumpWidget(
      MaterialApp(home: EditorPage(state: state, notePath: 'Notes/t.md')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.auto_awesome_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(
      find.text('没找到高亮。用 ==文字== 把要背的内容包起来，再点制卡。'),
      findsOneWidget,
    );
    expect(state.cardIndex.cards, isEmpty);

    // 让 SnackBar 的 4 秒计时器走完，否则测试结束时会报 pending timer
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
