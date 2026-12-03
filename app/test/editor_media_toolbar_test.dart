import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/media_picker.dart';
import 'package:notecode_app/pages/editor_page.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

class _NoopPicker implements MediaPicker {
  @override
  Future<PickedMedia?> pickImage() async => null;

  @override
  Future<PickedMedia?> pickVideo() async => null;
}

void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  Future<void> pumpEditor(WidgetTester tester, String body) async {
    await state.createNote('Notes/t.md', body: body);
    await tester.pumpWidget(
      MaterialApp(
        home: EditorPage(
          state: state,
          notePath: 'Notes/t.md',
          mediaPicker: _NoopPicker(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // 切到预览
    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pumpAndSettle();
  }

  /// 读当前正文（若在预览态先切回编辑）。
  Future<String> bodyText(WidgetTester tester) async {
    if (find.byIcon(Icons.edit_outlined).evaluate().isNotEmpty) {
      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();
    }
    return tester.widget<TextField>(find.byType(TextField)).controller!.text;
  }

  Future<void> longPressMedia(WidgetTester tester, String url) async {
    await tester.longPress(find.byKey(Key('media-image-$url')));
    await tester.pumpAndSettle();
  }

  testWidgets('长按图片弹出媒体工具栏（复制/删除/移动/宽度）', (tester) async {
    await pumpEditor(tester, '![](Attachments/a.png)');

    await longPressMedia(tester, 'Attachments/a.png');

    expect(find.text('复制'), findsOneWidget);
    expect(find.text('删除'), findsOneWidget);
    expect(find.text('移动到其他文档'), findsOneWidget);
    expect(find.text('在当前文档移动位置'), findsOneWidget);
    expect(find.textContaining('宽度比例'), findsOneWidget);
    // 图片没有「播放」
    expect(find.text('播放'), findsNothing);
  });

  testWidgets('长按视频弹出菜单且带播放项', (tester) async {
    await pumpEditor(tester, '![](Attachments/v.mp4)');

    await tester.longPress(
      find.byKey(const Key('media-video-Attachments/v.mp4')),
    );
    await tester.pumpAndSettle();

    expect(find.text('播放'), findsOneWidget);
  });

  testWidgets('复制：正文多一份媒体', (tester) async {
    await pumpEditor(tester, '![](Attachments/a.png)');

    await longPressMedia(tester, 'Attachments/a.png');
    await tester.tap(find.text('复制'));
    await tester.pumpAndSettle();

    final body = await bodyText(tester);
    expect(nc.findMediaLines(body, 'Attachments/a.png'), hasLength(2));
  });

  testWidgets('删除：正文移除该媒体', (tester) async {
    await pumpEditor(tester, '前文\n\n![](Attachments/a.png)\n\n后文');

    await longPressMedia(tester, 'Attachments/a.png');
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();

    final body = await bodyText(tester);
    expect(nc.findMediaLines(body, 'Attachments/a.png'), isEmpty);
    expect(body, contains('前文'));
    expect(body, contains('后文'));
  });

  testWidgets('宽度比例：选 50% 后写入侧车并生效', (tester) async {
    await pumpEditor(tester, '![](Attachments/a.png)');

    await longPressMedia(tester, 'Attachments/a.png');
    await tester.tap(find.textContaining('宽度比例'));
    await tester.pumpAndSettle();

    expect(find.text('50%'), findsOneWidget);
    await tester.tap(find.text('50%'));
    await tester.pumpAndSettle();

    final index = await state.readMediaIndex();
    expect(index.widthOf('Attachments/a.png'), 0.5);
  });

  testWidgets('移动到其他文档：当前移除、目标追加', (tester) async {
    await state.createNote('Notes/other.md', body: '目标文档');
    await pumpEditor(tester, '![](Attachments/a.png)');

    await longPressMedia(tester, 'Attachments/a.png');
    await tester.tap(find.text('移动到其他文档'));
    await tester.pumpAndSettle();

    expect(find.text('Notes/other.md'), findsOneWidget);
    await tester.tap(find.text('Notes/other.md'));
    await tester.pumpAndSettle();

    final body = await bodyText(tester);
    expect(nc.findMediaLines(body, 'Attachments/a.png'), isEmpty);

    final target = await state.readNote('Notes/other.md');
    expect(nc.findMediaLines(target.body, 'Attachments/a.png'), hasLength(1));
  });

  testWidgets('在当前文档移动位置：进入排序模式，可拖动重排', (tester) async {
    await pumpEditor(
      tester,
      '![](Attachments/a.png)\n\n中间段落\n\n![](Attachments/b.png)',
    );

    await longPressMedia(tester, 'Attachments/a.png');
    await tester.tap(find.text('在当前文档移动位置'));
    await tester.pumpAndSettle();

    expect(find.byType(ReorderableListView), findsOneWidget);
    expect(find.byIcon(Icons.drag_indicator), findsNWidgets(3));

    // 把第一块往下拖（分多步移动，模拟真实拖动）
    final gesture = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.drag_indicator).first),
    );
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await gesture.moveBy(const Offset(0, 90));
      await tester.pump(const Duration(milliseconds: 120));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();

    final body = await bodyText(tester);
    final aIdx = body.indexOf('![](Attachments/a.png)');
    final midIdx = body.indexOf('中间段落');
    expect(aIdx, greaterThan(midIdx), reason: '图片应被拖到段落之后，实际：$body');
  });
}
