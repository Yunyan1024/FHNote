import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/widgets/media_block.dart';

void main() {
  Widget harness({
    double factor = 0.5,
    ValueChanged<double>? onWidthChanged,
    VoidCallback? onWidthChangeEnd,
    VoidCallback? onLongPress,
    bool showHandle = true,
    bool isVideo = false,
  }) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            child: MediaBlock(
              url: 'a.png',
              absPath: '/tmp/not-exist-a.png',
              isVideo: isVideo,
              widthFactor: factor,
              showResizeHandle: showHandle,
              onWidthChanged: onWidthChanged,
              onWidthChangeEnd: onWidthChangeEnd,
              onLongPressStart: onLongPress == null
                  ? null
                  : (_) => onLongPress(),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('默认显示右上角缩放角标', (tester) async {
    await tester.pumpWidget(harness());
    await tester.pump();
    expect(find.byIcon(Icons.drag_handle), findsOneWidget);
  });

  testWidgets('关闭 showResizeHandle 后角标消失', (tester) async {
    await tester.pumpWidget(harness(showHandle: false));
    await tester.pump();
    expect(find.byIcon(Icons.drag_handle), findsNothing);
  });

  testWidgets('拖角向外斜拉：宽度比例变大', (tester) async {
    final values = <double>[];
    var ended = 0;
    await tester.pumpWidget(
      harness(
        factor: 0.5,
        onWidthChanged: values.add,
        onWidthChangeEnd: () => ended++,
      ),
    );
    await tester.pump();

    await tester.drag(find.byIcon(Icons.drag_handle), const Offset(60, -30));
    await tester.pumpAndSettle();

    expect(values, isNotEmpty);
    expect(values.last, greaterThan(0.5));
    expect(values.last, lessThanOrEqualTo(1.0));
    expect(ended, 1);
  });

  testWidgets('拖角向内拉：宽度比例变小', (tester) async {
    final values = <double>[];
    await tester.pumpWidget(harness(factor: 0.8, onWidthChanged: values.add));
    await tester.pump();

    await tester.drag(find.byIcon(Icons.drag_handle), const Offset(-60, 30));
    await tester.pumpAndSettle();

    expect(values, isNotEmpty);
    expect(values.last, lessThan(0.8));
    expect(values.last, greaterThanOrEqualTo(0.1));
  });

  testWidgets('拖角缩放不会触发长按', (tester) async {
    var longPressed = 0;
    await tester.pumpWidget(harness(onLongPress: () => longPressed++));
    await tester.pump();

    await tester.drag(find.byIcon(Icons.drag_handle), const Offset(40, -20));
    await tester.pumpAndSettle();

    expect(longPressed, 0);
  });

  testWidgets('长按图片块触发回调', (tester) async {
    var longPressed = 0;
    await tester.pumpWidget(harness(onLongPress: () => longPressed++));
    await tester.pump();

    await tester.longPress(find.byKey(const Key('media-image-a.png')));
    await tester.pumpAndSettle();

    expect(longPressed, 1);
  });

  testWidgets('视频块显示播放按钮与文件名', (tester) async {
    await tester.pumpWidget(harness(isVideo: true));
    await tester.pump();
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    expect(find.text('a.png'), findsOneWidget);
  });

  testWidgets('缩放角标在极小宽度下仍然可点（不越界）', (tester) async {
    final values = <double>[];
    await tester.pumpWidget(harness(factor: 0.1, onWidthChanged: values.add));
    await tester.pump();

    expect(find.byIcon(Icons.drag_handle), findsOneWidget);
    await tester.drag(find.byIcon(Icons.drag_handle), const Offset(50, -20));
    await tester.pumpAndSettle();
    expect(values, isNotEmpty);
  });
}
