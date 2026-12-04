import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/pages/changelog_page.dart';
import 'package:notecode_app/pages/project_docs_page.dart';

/// F-88 项目文档：更新记录页底部能进去看 PRD 与开发计划。
///
/// 守的四件事：
///   1. 入口在「更新记录」页底部，两份文档都能点
///   2. 文档真的渲染成标题/正文（不是把 Markdown 源码原样丢出来）
///   3. 表格渲染成单元格文字（PRD 一半内容是表格，退化成竖线就没法看）
///   4. 打包进 App 的副本和仓库根的那份一致（防止改了 PRD 忘了同步）

const _fakeDoc = '''
# 产品需求文档

> 当前版本：v1.8

## 1. 目标

让文档页能正常用。

| 能力 | 状态 |
|---|---|
| 搜索 | 待做 |
| 排序 | 待做 |

```dart
final x = 1;
```

## 2. 验收

- 能打开
- 能滚动
''';

Future<String> _fakeLoader(String assetPath) async => _fakeDoc;

Future<void> _openDocs(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(home: ChangelogPage(loader: _fakeLoader)),
  );
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.byKey(const Key('doc-open-prd')),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    // 长文档 + 底部入口：默认 800×600 会把入口挤到屏幕外
    // （见 HANDOFF 第 5 节第 10 条）
  });

  testWidgets('[F-88] 更新记录页底部有项目文档入口，PRD 与开发计划都在', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _openDocs(tester);

    expect(find.text('项目文档'), findsOneWidget);
    expect(find.byKey(const Key('doc-open-prd')), findsOneWidget);
    expect(find.byKey(const Key('doc-open-plan')), findsOneWidget);
    expect(find.text('PRD 需求文档'), findsOneWidget);
    expect(find.text('开发计划'), findsOneWidget);
  });

  testWidgets('[F-88] 点 PRD 进入阅读页，标题与章节渲染成文字', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _openDocs(tester);
    await tester.tap(find.byKey(const Key('doc-open-prd')));
    await tester.pumpAndSettle();

    // 顶栏标题 + 文档内的一级标题、二级标题都在
    expect(find.text('PRD 需求文档'), findsOneWidget);
    expect(find.text('产品需求文档'), findsOneWidget);
    expect(find.text('1. 目标'), findsOneWidget);

    // 不是原样输出源码：Markdown 标记不该出现在界面上
    expect(find.textContaining('# 产品需求文档'), findsNothing);
    expect(find.textContaining('## 1. 目标'), findsNothing);
  });

  testWidgets('[F-88] 表格渲染成单元格文字，不出现原始竖线', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _openDocs(tester);
    await tester.tap(find.byKey(const Key('doc-open-prd')));
    await tester.pumpAndSettle();

    expect(find.text('能力'), findsOneWidget);
    expect(find.text('搜索'), findsOneWidget);
    expect(find.text('待做'), findsNWidgets(2));
    expect(find.textContaining('|---'), findsNothing);
  });

  testWidgets('[F-88] 目录按钮能打开，点条目跳转不报错', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await _openDocs(tester);
    await tester.tap(find.byKey(const Key('doc-open-prd')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('doc-toc')));
    await tester.pumpAndSettle();
    expect(find.text('目录'), findsOneWidget);
    expect(find.text('2. 验收'), findsWidgets);

    // 点第一个二级标题（目录按文档块下标做 key：0=H1，2=第一个 H2）
    await tester.tap(find.byKey(const Key('toc-2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('doc-toc')), findsOneWidget);
  });

  testWidgets('[F-88] 文档读不出来时给错误提示，不是白屏', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: ProjectDocViewerPage(
          doc: kProjectDocs.first,
          loader: (p) async => throw StateError('资源缺失'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('打不开这份文档'), findsOneWidget);
  });

  test('[F-88] 打包进 App 的文档副本与仓库根一致（改了 PRD 要记得同步）', () {
    for (final doc in kProjectDocs) {
      final name = doc.assetPath.split('/').last;
      final copy = File(doc.assetPath);
      final origin = File('../$name');
      expect(copy.existsSync(), isTrue, reason: '缺 ${doc.assetPath}');
      expect(origin.existsSync(), isTrue, reason: '缺仓库根 $name');
      expect(
        copy.readAsStringSync(),
        origin.readAsStringSync(),
        reason: '${doc.assetPath} 与 $name 不一致：跑 node tool/sync_docs.mjs',
      );
    }
  });
}
