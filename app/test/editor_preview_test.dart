import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/widgets/editor_preview.dart';
import 'package:notecode_app/widgets/media_block.dart';

/// 1×1 透明 PNG（真实字节，保证 Image.file 能解码，不走兜底）。
final Uint8List _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  late Directory tmp;
  late AppState state;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('notecode_preview_');
    state = AppState(rootOverride: tmp.path);
    await state.init();
    final att = Directory('${tmp.path}/Attachments');
    await att.create(recursive: true);
    await File('${att.path}/a.png').writeAsBytes(_onePixelPng);
    await File('${att.path}/v.mp4').writeAsBytes([0, 1, 2]);
  });

  tearDown(() async {
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  Future<void> pumpPreview(
    WidgetTester tester,
    String markdown, {
    Map<String, double> widths = const {},
    bool showResizeHandle = true,
    void Function(String url)? onOpenVideo,
    void Function(String url, Offset globalPosition)? onMediaLongPress,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EditorPreview(
            state: state,
            markdown: markdown,
            mediaWidths: widths,
            showResizeHandle: showResizeHandle,
            onOpenVideo: onOpenVideo,
            onMediaLongPress: onMediaLongPress,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('空正文显示提示', (tester) async {
    await pumpPreview(tester, '');
    expect(find.textContaining('还是空的'), findsOneWidget);
  });

  testWidgets('标题 / 段落 / 列表 / 待办 / 引用 / 代码 / 分割线', (tester) async {
    await pumpPreview(
      tester,
      '# 大标题\n\n'
      '一段正文\n\n'
      '- 列表项\n\n'
      '- [x] 已完成\n\n'
      '> 引用内容\n\n'
      '```dart\nvoid main() {}\n```\n\n'
      '---\n',
    );

    expect(find.text('大标题'), findsOneWidget);
    expect(find.text('一段正文'), findsOneWidget);
    expect(find.textContaining('列表项'), findsOneWidget);
    expect(find.textContaining('已完成'), findsOneWidget);
    expect(find.textContaining('引用内容'), findsOneWidget);
    expect(find.textContaining('void main()'), findsOneWidget);
    expect(find.byType(Divider), findsOneWidget);

    // 每类块都有稳定的 key，方便后续定位
    expect(find.byKey(const Key('md-heading-0')), findsOneWidget);
    expect(find.byKey(const Key('md-code-5')), findsOneWidget);
    expect(find.byKey(const Key('md-hr-6')), findsOneWidget);

    // 已勾选的待办显示实心勾选框
    expect(find.byIcon(Icons.check_box), findsOneWidget);
  });

  testWidgets('图片块渲染成 Image，宽度来自侧车映射', (tester) async {
    await pumpPreview(
      tester,
      '![](Attachments/a.png)',
      widths: {'Attachments/a.png': 0.5},
    );

    expect(
      find.byKey(const Key('media-image-Attachments/a.png')),
      findsOneWidget,
    );

    final block = tester.widget<MediaBlock>(find.byType(MediaBlock));
    expect(block.widthFactor, 0.5);

    // 宽度实际生效：占预览宽度的一半
    final previewWidth = tester.getSize(find.byType(EditorPreview)).width;
    final imgWidth = tester
        .getSize(find.byKey(const Key('media-image-Attachments/a.png')))
        .width;
    expect(imgWidth, closeTo((previewWidth - 32) / 2, 2));

    final img = tester.widget<Image>(
      find.byKey(const Key('media-image-Attachments/a.png')),
    );
    expect((img.image as FileImage).file.path, '${tmp.path}/Attachments/a.png');
  });

  testWidgets('没有侧车宽度时铺满（1.0）', (tester) async {
    await pumpPreview(tester, '![](Attachments/a.png)');
    final block = tester.widget<MediaBlock>(find.byType(MediaBlock));
    expect(block.widthFactor, 1.0);
  });

  testWidgets('视频块渲染封面 + 文件名，点击回调 url', (tester) async {
    String? opened;
    await pumpPreview(
      tester,
      '![](Attachments/v.mp4)',
      onOpenVideo: (url) => opened = url,
    );

    expect(
      find.byKey(const Key('media-video-Attachments/v.mp4')),
      findsOneWidget,
    );
    expect(find.text('v.mp4'), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);

    await tester.tap(find.byKey(const Key('media-video-Attachments/v.mp4')));
    await tester.pumpAndSettle();
    expect(opened, 'Attachments/v.mp4');
  });

  testWidgets('长按媒体块回调 url 与坐标', (tester) async {
    String? pressed;
    Offset? pressedAt;
    await pumpPreview(
      tester,
      '![](Attachments/a.png)',
      onMediaLongPress: (url, pos) {
        pressed = url;
        pressedAt = pos;
      },
    );

    await tester.longPress(
      find.byKey(const Key('media-image-Attachments/a.png')),
    );
    await tester.pumpAndSettle();
    expect(pressed, 'Attachments/a.png');
    expect(pressedAt, isNotNull);
  });

  testWidgets('行内图片与文字混排', (tester) async {
    await pumpPreview(tester, '开头 ![](Attachments/a.png) 结尾');

    expect(find.textContaining('开头'), findsOneWidget);
    expect(find.textContaining('结尾'), findsOneWidget);
    expect(
      find.byKey(const Key('media-image-Attachments/a.png')),
      findsOneWidget,
    );
  });

  testWidgets('图片文件缺失时不崩溃（保留图片块）', (tester) async {
    await pumpPreview(tester, '![](Attachments/missing.png)');
    expect(
      find.byKey(const Key('media-image-Attachments/missing.png')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('媒体块默认显示缩放角标，可关闭', (tester) async {
    await pumpPreview(tester, '![](Attachments/a.png)');
    expect(find.byType(MediaBlock), findsOneWidget);
    expect(find.byIcon(Icons.drag_handle), findsOneWidget);
  });

  testWidgets('showResizeHandle=false 时不显示角标', (tester) async {
    await pumpPreview(
      tester,
      '![](Attachments/a.png)',
      showResizeHandle: false,
    );
    expect(find.byType(MediaBlock), findsOneWidget);
    expect(find.byIcon(Icons.drag_handle), findsNothing);
  });
}
