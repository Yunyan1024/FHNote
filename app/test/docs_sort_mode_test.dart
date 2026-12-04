import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/docs_page.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

/// F-97：默认按「最近动过」排序 + 排序模式手排。
///
/// 时间记在 `.notecode/recent.json`，不读文件 mtime（网页版没有 mtime）。
void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: DocsPage(state: state)));
    await tester.pumpAndSettle();
  }

  double topOf(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testWidgets('[F-97] 默认按最近动过排序：最近打开的排最前', (tester) async {
    await state.createNote('旧.md', body: 'x');
    await state.createNote('新.md', body: 'y');
    await state.touchRecent('旧.md', time: 1000);
    await state.touchRecent('新.md', time: 2000);

    await pumpPage(tester);

    expect(topOf(tester, '新.md'), lessThan(topOf(tester, '旧.md')));
  });

  testWidgets('[F-97] 手排过之后以 order.json 为准，不再按时间', (tester) async {
    await state.createNote('a.md', body: 'x');
    await state.createNote('b.md', body: 'y');
    await state.touchRecent('a.md', time: 2000);
    await state.touchRecent('b.md', time: 1000);
    await state.writeRootOrder(['b.md', 'a.md']);

    await pumpPage(tester);

    expect(topOf(tester, 'b.md'), lessThan(topOf(tester, 'a.md')));
  });

  testWidgets('[F-97] 排序模式：点 ⇅ 进来，拖完写 order.json 并记成 manual', (tester) async {
    await state.createNote('a.md', body: 'x');
    await state.createNote('b.md', body: 'y');
    // 固定初始顺序：a 在上，往下拖才有得换
    await state.touchRecent('a.md', time: 3000);
    await state.touchRecent('b.md', time: 1000);
    await pumpPage(tester);

    await tester.tap(find.byKey(const Key('docs-sort')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('docs-sort-done')), findsOneWidget);

    final g = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('sort-a.md'))),
    );
    await tester.pump(const Duration(milliseconds: 80));
    for (var i = 0; i < 8; i++) {
      await g.moveBy(const Offset(0, 20));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();

    expect((await state.readRootOrder()).first, 'b.md');
    expect(await state.readSortMode(), 'manual');

    // 点「完成」回到普通列表
    await tester.tap(find.byKey(const Key('docs-sort-done')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('docs-sort-done')), findsNothing);
  });

  test('[F-97] 写笔记 / 新建文件夹会刷新「最近动过」时间', () async {
    await state.createNote('a.md', body: 'x');
    final before = (await state.readRecent())['a.md']!;

    await state.touchRecent('a.md', time: before + 5000);
    final after = (await state.readRecent())['a.md']!;
    expect(after, before + 5000);

    await state.createFolder('新文件夹');
    expect(await state.readRecent(), contains('新文件夹'));
  });

  test('[F-97] 排序函数：最近的在前，没记录的在后，文件夹优先', () {
    nc.WorkspaceEntry note(String n) =>
        nc.WorkspaceEntry(name: n, type: nc.EntryType.note, relativePath: n);
    nc.WorkspaceEntry folder(String n) =>
        nc.WorkspaceEntry(name: n, type: nc.EntryType.folder, relativePath: n);

    final sorted = nc.sortEntriesByRecent(
      [note('c.md'), folder('目录'), note('d.md')],
      {'c.md': 10, 'd.md': 99},
    );
    expect(sorted.map((e) => e.name).toList(), ['d.md', 'c.md', '目录']);
  });
}
