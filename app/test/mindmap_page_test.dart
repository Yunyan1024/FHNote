import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/mindmap_page.dart';

void main() {
  Future<AppState> makeState() async {
    final state = AppState(inMemory: true);
    await state.init();
    return state;
  }

  testWidgets('导图：画布渲染气泡 + 点选出工具栏', (tester) async {
    final state = await makeState();
    await state.createMindmap('t');

    await tester.pumpWidget(
      MaterialApp(home: MindmapPage(state: state, name: 't')),
    );
    await tester.pumpAndSettle();

    expect(find.text('中心主题'), findsOneWidget);
    expect(find.text('分支 1'), findsOneWidget);

    await tester.tap(find.text('中心主题'));
    await tester.pump();
    // 工具栏按钮是 IconButton（tooltip 不渲染为文本），按图标断言
    expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
  });

  testWidgets('导图：画布⇄大纲切换且数据互通', (tester) async {
    final state = await makeState();
    await state.createMindmap('t');

    await tester.pumpWidget(
      MaterialApp(home: MindmapPage(state: state, name: 't')),
    );
    await tester.pumpAndSettle();

    // 切到大纲
    await tester.tap(find.byIcon(Icons.list));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byIcon(Icons.hub_outlined), findsOneWidget);

    // 切回画布
    await tester.tap(find.byIcon(Icons.hub_outlined));
    await tester.pumpAndSettle();
    expect(find.text('中心主题'), findsOneWidget);
  });

  testWidgets('导图：加粗后正文与侧车同步持久化', (tester) async {
    final state = await makeState();
    await state.createMindmap('t');

    await tester.pumpWidget(
      MaterialApp(home: MindmapPage(state: state, name: 't')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('中心主题'));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.format_bold));
    await tester.pumpAndSettle();

    final sidecar = await state.readMindmapSidecar('t');
    expect(sidecar, isNotNull);
    expect((sidecar!['nodes'] as List), isNotEmpty);

    final note = await state.readMindmap('t');
    expect(note.body, contains('**中心主题**'));
  });

  // ── 临时诊断（用完删）：拖气泡时模型与屏幕到底变没变 ──
  testWidgets('诊断：拖气泡时模型与屏幕的变化', (tester) async {
    final state = await makeState();
    await state.createMindmap('t');
    await tester.pumpWidget(
      MaterialApp(home: MindmapPage(state: state, name: 't')),
    );
    await tester.pumpAndSettle();

    final before = tester.getTopLeft(find.text('中心主题'));
    final side0 = await state.readMindmapSidecar('t');
    // ignore: avoid_print
    print('DIAG-1 before=$before sidecar0=$side0');

    final g = await tester.startGesture(tester.getCenter(find.text('中心主题')));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(10, 7));
      await tester.pump();
    }
    await g.up();
    await tester.pumpAndSettle();

    final after = tester.getTopLeft(find.text('中心主题'));
    final side1 = await state.readMindmapSidecar('t');
    // ignore: avoid_print
    print('DIAG-2 after=$after sidecar1=$side1');

    await tester.drag(find.text('中心主题'), const Offset(40, 30));
    await tester.pumpAndSettle();
    final after2 = tester.getTopLeft(find.text('中心主题'));
    final side2 = await state.readMindmapSidecar('t');
    // ignore: avoid_print
    print('DIAG-3 after2=$after2 sidecar2=$side2');
    expect(find.text('中心主题'), findsOneWidget);
  });

}
