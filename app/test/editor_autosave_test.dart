import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/editor_page.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

/// F-107 自动保存 / F-108 顶栏保存状态。
///
/// 规则：停手 600ms 写盘；返回、切后台、页面销毁都兜底写一次；
/// 顶栏常显 未保存 / 保存中… / 已保存 / 保存失败（失败可点重试）。
void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  /// 从一个列表页 push 进编辑器（这样「返回」是真正的 pop，跟真机一致）。
  Future<void> open(
    WidgetTester tester,
    String path, {
    AppState? owner,
  }) async {
    final s = owner ?? state;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute<void>(
                    builder: (_) => EditorPage(state: s, notePath: path),
                  ),
                ),
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
  }

  testWidgets('[F-107] 停止输入后自动落盘，不用点保存按钮', (tester) async {
    await state.createNote('a.md', body: '原文');
    await open(tester, 'a.md');

    await tester.enterText(find.byType(TextField), '自动保存的内容');
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();

    expect((await state.readNote('a.md')).body, '自动保存的内容');
  });

  testWidgets('[F-107] 没等到 600ms 就返回，也会先把改动写掉', (tester) async {
    await state.createNote('b.md', body: '原文');
    await open(tester, 'b.md');

    await tester.enterText(find.byType(TextField), '马上返回');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();

    expect((await state.readNote('b.md')).body, '马上返回');
  });

  testWidgets('[F-108] 顶栏：输入后「未保存」，自动保存后「已保存」', (tester) async {
    await state.createNote('c.md', body: '原文');
    await open(tester, 'c.md');

    expect(find.text('已保存'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '改动');
    await tester.pump();
    expect(find.text('未保存'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.text('已保存'), findsOneWidget);
    expect(find.text('未保存'), findsNothing);
  });

  testWidgets('[F-108] 写盘失败时显示「保存失败」，点状态条重试成功后变「已保存」', (tester) async {
    final flaky = _FlakyState();
    await flaky.init();
    await flaky.createNote('d.md', body: '原文');
    await open(tester, 'd.md', owner: flaky);

    flaky.failNext = true;
    await tester.enterText(find.byType(TextField), '会失败的一次');
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.text('保存失败'), findsOneWidget);

    await tester.tap(find.byKey(const Key('editor-save-status')));
    await tester.pumpAndSettle();

    expect(find.text('已保存'), findsOneWidget);
    expect((await flaky.readNote('d.md')).body, '会失败的一次');
  });
}

/// 第一次写盘故意失败，用来验证「保存失败 → 点一下重试」。
class _FlakyState extends AppState {
  _FlakyState() : super(inMemory: true);

  bool failNext = false;

  @override
  Future<void> writeNote(nc.Note note) async {
    if (failNext) {
      failNext = false;
      throw StateError('模拟写盘失败');
    }
    await super.writeNote(note);
  }
}
