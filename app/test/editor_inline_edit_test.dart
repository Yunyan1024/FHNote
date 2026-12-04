import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/editor_page.dart';

/// 预览模式 v1.4：点一段 → 原地变输入框 → 完成 → 按 Markdown 重新渲染。
void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  Future<void> openPreview(WidgetTester tester, String path) async {
    await tester.pumpWidget(
      MaterialApp(home: EditorPage(state: state, notePath: path)),
    );
    await tester.pumpAndSettle();
    // 右上角「预览」按钮
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pumpAndSettle();
  }

  testWidgets('预览里点段落出现输入框，改完写回正文', (tester) async {
    await state.createNote('a.md', body: '第一段\n\n第二段');
    await openPreview(tester, 'a.md');

    expect(find.byKey(const Key('md-paragraph-0')), findsOneWidget);
    await tester.tap(find.byKey(const Key('md-paragraph-0')));
    await tester.pumpAndSettle();

    final field = find.byKey(const Key('preview-edit-field'));
    expect(field, findsOneWidget);

    await tester.enterText(field, '改写后的第一段');
    await tester.tap(find.byKey(const Key('preview-edit-done')));
    await tester.pumpAndSettle();

    // 输入框消失，恢复渲染
    expect(find.byKey(const Key('preview-edit-field')), findsNothing);
    expect(find.text('改写后的第一段'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    final body = (await state.readNote('a.md')).body;
    expect(body, contains('改写后的第一段'));
    expect(body, contains('第二段'));
  });

  // v0.7.2 把「不点保存就不落盘」换成了自动保存（用户已确认）：
  // 预览里改完停手 600ms 就会写盘，这条断言跟着改成新行为。
  testWidgets('[F-107] 预览编辑改完停手后会自动落盘（替换「不点保存就不落盘」）', (
    tester,
  ) async {
    await state.createNote('b.md', body: '原文');
    await openPreview(tester, 'b.md');

    await tester.tap(find.byKey(const Key('md-paragraph-0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('preview-edit-field')), '自动保存的改动');
    await tester.tap(find.byKey(const Key('preview-edit-done')));
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect((await state.readNote('b.md')).body, '自动保存的改动');
  });

  testWidgets('切回编辑模式时提交未完成的就地编辑', (tester) async {
    await state.createNote('c.md', body: '原段落');
    await openPreview(tester, 'c.md');

    await tester.tap(find.byKey(const Key('md-paragraph-0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('preview-edit-field')), '切换前改的');

    // 不点「完成」，直接切回源码编辑
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      contains('切换前改的'),
    );
  });

  testWidgets('标题块也能就地改，改完仍是标题', (tester) async {
    await state.createNote('d.md', body: '# 原标题\n\n正文');
    await openPreview(tester, 'd.md');

    await tester.tap(find.byKey(const Key('md-heading-0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('preview-edit-field')), '# 新标题');
    await tester.tap(find.byKey(const Key('preview-edit-done')));
    await tester.pumpAndSettle();

    expect(find.text('新标题'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();
    expect((await state.readNote('d.md')).body, contains('# 新标题'));
  });
}
