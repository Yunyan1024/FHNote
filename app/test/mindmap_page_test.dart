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
}
