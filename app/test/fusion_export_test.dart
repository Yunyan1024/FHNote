import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/settings_page.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

/// F-100 融合导出：数据能按约定（schema 1 + app 标识）整包带出去。
void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  test('[F-100] 导出的 JSON 带 schema 与 app 标识，笔记和元数据都在', () async {
    await state.createNote('根目录笔记.md', body: '# 标题');
    await state.createNote('文件夹/里面.md', body: '正文');
    await state.createDeck('默认卡组');

    final text = await state.buildFusionExport(
      now: DateTime(2026, 12, 5, 8, 6),
    );
    final pack = nc.parseFusionExportJson(text);

    expect(pack.schema, 1);
    expect(pack.app, 'notecode');
    expect(pack.exportedAt, '2026-12-05 08:06');
    expect(
      pack.notes.map((n) => n.path).toList(),
      containsAll(['根目录笔记.md', '文件夹/里面.md']),
    );
    expect(pack.notes.any((n) => n.content.contains('正文')), isTrue);
    // 卡片索引这类元数据原样带出，导入端不需要理解
    expect(pack.meta.keys, contains('cards.json'));
  });

  test('[F-100] 导出的设置段带主题与排序方式（合并后能沿用）', () async {
    await state.setTheme(ThemeMode.dark);
    final pack = nc.parseFusionExportJson(await state.buildFusionExport());
    expect(pack.settings['theme'], 'dark');
    expect(pack.settings['sortMode'], 'auto');
  });

  testWidgets('[F-100] 设置页有「导出数据」入口，测试环境给不落盘提示', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(home: SettingsPage(state: state)));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('导出数据'),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('导出数据'));
    await tester.pumpAndSettle();

    // 内存模式不落盘：给明确提示，不装作成功
    expect(find.textContaining('不能导出文件'), findsOneWidget);
  });

  test('[F-100] 空工作区也能导出（不崩、notes 为空）', () async {
    final pack = nc.parseFusionExportJson(await state.buildFusionExport());
    expect(pack.notes, isEmpty);
    expect(pack.schema, 1);
  });
}
