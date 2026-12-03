import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/editor_page.dart';

void main() {
  Future<AppState> makeState() async {
    final state = AppState(inMemory: true);
    await state.init();
    return state;
  }

  testWidgets('工具栏：小标题插入 + 撤销', (tester) async {
    final state = await makeState();
    await state.createNote('Notes/t.md', body: 'hello');

    await tester.pumpWidget(
      MaterialApp(home: EditorPage(state: state, notePath: 'Notes/t.md')),
    );
    await tester.pumpAndSettle();

    final tf = tester.widget<TextField>(find.byType(TextField));
    expect(tf.controller!.text, 'hello');

    await tester.tap(find.byIcon(Icons.title));
    await tester.pump();
    expect(tf.controller!.text, '## hello');

    await tester.tap(find.byIcon(Icons.undo));
    await tester.pump();
    expect(tf.controller!.text, 'hello');
  });

  testWidgets('工具栏：加粗包裹选区', (tester) async {
    final state = await makeState();
    await state.createNote('Notes/t.md', body: 'abc');

    await tester.pumpWidget(
      MaterialApp(home: EditorPage(state: state, notePath: 'Notes/t.md')),
    );
    await tester.pumpAndSettle();

    final tf = tester.widget<TextField>(find.byType(TextField));
    tf.controller!.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
    await tester.pump();

    await tester.tap(find.byIcon(Icons.format_bold));
    await tester.pump();
    expect(tf.controller!.text, '**abc**');
  });

  testWidgets('工具栏设置：隐藏加粗按钮', (tester) async {
    final state = await makeState();
    await state.createNote('Notes/t.md', body: '');

    await tester.pumpWidget(
      MaterialApp(home: EditorPage(state: state, notePath: 'Notes/t.md')),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.format_bold), findsOneWidget);

    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();
    expect(find.text('自定义工具栏'), findsOneWidget);

    await tester.tap(find.text('加粗'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).last, const Offset(0, 600));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.format_bold), findsNothing);
  });
}
