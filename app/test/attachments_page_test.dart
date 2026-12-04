import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/attachments_page.dart';
import 'package:notecode_app/pages/settings_page.dart';

void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: AttachmentsPage(state: state)));
    await tester.pumpAndSettle();
  }

  testWidgets('没有附件时显示空状态', (tester) async {
    await pumpPage(tester);

    expect(find.textContaining('还没有附件'), findsOneWidget);
    expect(find.byKey(const Key('att-total')), findsOneWidget);
    expect(find.text('0 B'), findsOneWidget);
    // 没有可清理的附件时按钮置灰
    final clean = tester.widget<OutlinedButton>(
      find.byKey(const Key('att-clean')),
    );
    expect(clean.onPressed, isNull);
  });

  testWidgets('显示附件数、占用、无引用数与每个附件的大小/引用', (tester) async {
    await state.writeAttachment(List.filled(2048, 1), 'used.png');
    await state.writeAttachment(List.filled(1024, 2), 'orphan.png');
    await state.createNote('Notes/a.md', body: '![](Attachments/used.png)');
    await pumpPage(tester);

    // 附件数 = 2
    expect(tester.widget<Text>(find.byKey(const Key('att-total'))).data, '2');
    // 2048 + 1024 = 3072 B → 3.0 KB
    expect(find.byKey(const Key('att-size')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('att-size'))).data,
      '3.0 KB',
    );
    expect(tester.widget<Text>(find.byKey(const Key('att-orphans'))).data, '1');

    expect(
      find.byKey(const Key('att-name-Attachments/used.png')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('att-meta-Attachments/used.png')))
          .data,
      '2.0 KB · 被 1 篇笔记引用',
    );
    expect(
      tester
          .widget<Text>(
            find.byKey(const Key('att-meta-Attachments/orphan.png')),
          )
          .data,
      '1.0 KB · 无引用',
    );
  });

  testWidgets('查引用能看到引用它的笔记', (tester) async {
    await state.writeAttachment([1, 2, 3], 'a.png');
    await state.createNote('Notes/学习.md', body: '正文 ![](Attachments/a.png)');
    await pumpPage(tester);

    await tester.tap(find.byKey(const Key('att-refs-Attachments/a.png')));
    await tester.pumpAndSettle();

    expect(find.text('被这些笔记引用：'), findsOneWidget);
    expect(find.text('· Notes/学习.md'), findsOneWidget);
  });

  testWidgets('清理无引用附件只删孤儿', (tester) async {
    await state.writeAttachment([1], 'used.png');
    await state.writeAttachment([2], 'orphan.png');
    await state.createNote('Notes/a.md', body: '![](Attachments/used.png)');
    await pumpPage(tester);

    await tester.tap(find.byKey(const Key('att-clean')));
    await tester.pumpAndSettle();
    expect(find.text('清理 1 个无引用附件？'), findsOneWidget);

    await tester.tap(find.byKey(const Key('confirm-clean')));
    await tester.pumpAndSettle();

    final left = await state.listAttachments();
    expect(left, ['Attachments/used.png']);
    expect(
      find.byKey(const Key('att-name-Attachments/orphan.png')),
      findsNothing,
    );
  });

  testWidgets('删除单个附件要先确认', (tester) async {
    await state.writeAttachment([1, 2, 3], 'a.png');
    await pumpPage(tester);

    await tester.tap(find.byKey(const Key('att-delete-Attachments/a.png')));
    await tester.pumpAndSettle();
    expect(find.text('删除 a.png？'), findsOneWidget);

    await tester.tap(find.byKey(const Key('confirm-delete-attachment')));
    await tester.pumpAndSettle();

    expect(await state.listAttachments(), isEmpty);
    expect(find.textContaining('还没有附件'), findsOneWidget);
  });

  testWidgets('视频显示「压缩（第二版）」并提示暂缓', (tester) async {
    await state.writeAttachment([1, 2, 3], 'v.mp4');
    await pumpPage(tester);

    expect(find.text('压缩（第二版）'), findsOneWidget);
    await tester.tap(find.byKey(const Key('att-compress-Attachments/v.mp4')));
    await tester.pumpAndSettle();
    expect(find.textContaining('第二版'), findsWidgets);
  });

  testWidgets('设置页能进附件管理', (tester) async {
    await tester.pumpWidget(MaterialApp(home: SettingsPage(state: state)));
    await tester.pumpAndSettle();

    expect(find.text('附件管理'), findsOneWidget);
    await tester.tap(find.text('附件管理'));
    await tester.pumpAndSettle();

    expect(find.byType(AttachmentsPage), findsOneWidget);
  });
}
