import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/editor_page.dart';

void main() {
  Future<AppState> makeState(String tag) async {
    final dir = await Directory.systemTemp.createTemp(tag);
    final state = AppState(rootOverride: dir.path);
    await state.init();
    return state;
  }

  testWidgets('工具栏：小标题插入 + 撤销', (tester) async {
    late AppState state;
    await tester.runAsync(() async {
      state = await makeState('editor_tb_test');
      await state.createNote('Notes/t.md', body: 'hello');
    });

    await tester.pumpWidget(
      MaterialApp(home: EditorPage(state: state, notePath: 'Notes/t.md')),
    );
    // 等 initState 的 _load（真实 IO）完成
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    final tf = tester.widget<TextField>(find.byType(TextField));
    expect(tf.controller!.text, 'hello');

    // 小标题：行首插 ##
    await tester.tap(find.byIcon(Icons.title));
    await tester.pump();
    expect(tf.controller!.text, '## hello');

    // 撤销
    await tester.tap(find.byIcon(Icons.undo));
    await tester.pump();
    expect(tf.controller!.text, 'hello');
  });

  testWidgets('工具栏：加粗包裹选区', (tester) async {
    late AppState state;
    await tester.runAsync(() async {
      state = await makeState('editor_tb_test2');
      await state.createNote('Notes/t.md', body: 'abc');
    });

    await tester.pumpWidget(
      MaterialApp(home: EditorPage(state: state, notePath: 'Notes/t.md')),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    // 选中全部文字
    final editable = find.byType(TextField);
    final tf = tester.widget<TextField>(editable);
    tf.controller!.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
    await tester.pump();

    await tester.tap(find.byIcon(Icons.format_bold));
    await tester.pump();
    expect(tf.controller!.text, '**abc**');
  });

  testWidgets('工具栏设置：隐藏加粗按钮', (tester) async {
    late AppState state;
    await tester.runAsync(() async {
      state = await makeState('editor_tb_test3');
      await state.createNote('Notes/t.md', body: '');
    });

    await tester.pumpWidget(
      MaterialApp(home: EditorPage(state: state, notePath: 'Notes/t.md')),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.format_bold), findsOneWidget);

    // 打开设置面板
    await tester.tap(find.byIcon(Icons.settings));
    await tester.pumpAndSettle();
    expect(find.text('自定义工具栏'), findsOneWidget);

    // 关闭「加粗」开关
    await tester.tap(find.text('加粗'));
    await tester.pumpAndSettle();

    // 拖拽关闭面板
    await tester.drag(find.byType(ListView).last, const Offset(0, 600));
    await tester.pumpAndSettle();

    // 加粗按钮已隐藏
    expect(find.byIcon(Icons.format_bold), findsNothing);
  });
}
