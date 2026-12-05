import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/changelog.dart';
import 'package:notecode_app/doc_version.dart';
import 'package:notecode_app/pages/changelog_page.dart';
import 'package:notecode_app/pages/project_docs_page.dart';

/// F-109：更新记录页顶部显示「PRD / 开发计划」的版本号，点开直接读那一版原文。
const _fakeDocs = {
  'assets/docs/PRD.md': '> 当前版本：v9.9　·　状态：正式\n\n## 1. 目标\n\n内容\n',
  'assets/docs/DEVELOPMENT_PLAN.md': '# NoteCode 开发计划（v9.8）\n\n## 1. 计划\n\n内容\n',
};

Future<String> _loader(String path) async => _fakeDocs[path] ?? '# 空\n';

Future<void> _pumpPage(WidgetTester tester, {DocLoader? loader}) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: ChangelogPage(loader: loader ?? _loader)));
  await tester.pumpAndSettle();
}

void main() {
  test('[F-109] 版本号从文档正文读：PRD 用「当前版本」，计划用一级标题', () {
    expect(prdVersionOf(_fakeDocs['assets/docs/PRD.md']!), 'v9.9');
    expect(planVersionOf(_fakeDocs['assets/docs/DEVELOPMENT_PLAN.md']!), 'v9.8');
    expect(docVersionOf('prd', '> 当前版本：v1.12'), 'v1.12');
    expect(docVersionOf('plan', '# NoteCode 开发计划（v1.12）'), 'v1.12');
    // 读不到就是 null，不瞎猜
    expect(prdVersionOf('没有版本号'), isNull);
    expect(planVersionOf('# 开发计划'), isNull);
  });

  testWidgets('[F-109] 顶部显示两份文档的版本号，位置在更新记录上面', (tester) async {
    await _pumpPage(tester);

    expect(find.byKey(const Key('changelog-doc-versions-title')), findsOneWidget);
    expect(find.text('PRD v9.9'), findsOneWidget);
    expect(find.text('开发计划 v9.8'), findsOneWidget);

    final chipY = tester
        .getTopLeft(find.byKey(const Key('doc-version-prd')))
        .dy;
    final firstEntryY = tester
        .getTopLeft(find.text('v${kChangelog.first.version}'))
        .dy;
    expect(chipY, lessThan(firstEntryY), reason: '版本条要在更新记录上面');
  });

  testWidgets('[F-109] 点版本条直接打开文档阅读页', (tester) async {
    await _pumpPage(tester);

    await tester.tap(find.byKey(const Key('doc-version-prd')));
    await tester.pumpAndSettle();

    expect(find.byType(ProjectDocViewerPage), findsOneWidget);
    expect(find.text('1. 目标'), findsOneWidget);
  });

  testWidgets('[F-109] 文档读不出来时版本显示「—」，公告照常能看到', (tester) async {
    await _pumpPage(tester, loader: (p) async => throw StateError('资源缺失'));

    expect(find.text('PRD —'), findsOneWidget);
    expect(find.text('开发计划 —'), findsOneWidget);
    // 公告照常在首屏
    expect(find.text('v${kChangelog.first.version}'), findsOneWidget);
    // 底部老入口（F-88）还在：滚到底才看得到（13 条公告 + 版本条，一屏放不下）
    await tester.scrollUntilVisible(
      find.byKey(const Key('doc-open-prd')),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('doc-open-prd')), findsOneWidget);
  });
}
