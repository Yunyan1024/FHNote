import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/widgets/editor_preview.dart';
import 'package:notecode_app/widgets/live_image.dart';

import 'fake_video_engine.dart';

void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  /// 长按一个 widget 中心，按住直到检查完再松手。
  Future<TestGesture> holdCenter(WidgetTester tester, Finder finder) async {
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    return gesture;
  }

  testWidgets('显示图片与 LIVE 角标', (tester) async {
    final engine = FakeVideoEngine();
    await tester.pumpWidget(
      host(
        LiveImage(
          image: const SizedBox(
            key: Key('static-image'),
            width: 200,
            height: 120,
          ),
          videoAbsPath: 'Attachments/a.mp4',
          engine: engine,
        ),
      ),
    );

    expect(find.byKey(const Key('static-image')), findsOneWidget);
    expect(find.byKey(const Key('live-badge')), findsOneWidget);
    expect(find.text('LIVE'), findsOneWidget);
    // 还没长按，不碰引擎
    expect(engine.calls, isEmpty);
  });

  testWidgets('长按 → 静音循环播放配对视频，松手 → 暂停回静态图', (tester) async {
    final engine = FakeVideoEngine();
    await tester.pumpWidget(
      host(
        LiveImage(
          image: const SizedBox(
            key: Key('static-image'),
            width: 200,
            height: 120,
          ),
          videoAbsPath: 'Attachments/a.mp4',
          engine: engine,
        ),
      ),
    );

    final gesture = await holdCenter(
      tester,
      find.byKey(const Key('live-image')),
    );
    await tester.pump();

    expect(engine.calls, contains('initialize'));
    expect(engine.calls, contains('looping:true'));
    expect(engine.calls, contains('volume:0.0'));
    expect(engine.calls, contains('play'));
    expect(engine.value.isPlaying, isTrue);
    // 播放时显示视频画面，角标隐藏
    expect(find.byKey(const Key('fake-video-view')), findsOneWidget);
    expect(find.byKey(const Key('static-image')), findsNothing);
    expect(find.byKey(const Key('live-badge')), findsNothing);

    await gesture.up();
    await tester.pumpAndSettle();

    expect(engine.calls, contains('pause'));
    expect(engine.value.isPlaying, isFalse);
    expect(find.byKey(const Key('static-image')), findsOneWidget);
    expect(find.byKey(const Key('live-badge')), findsOneWidget);
  });

  testWidgets('第二次长按不会重新初始化引擎', (tester) async {
    final engine = FakeVideoEngine();
    await tester.pumpWidget(
      host(
        LiveImage(
          image: const SizedBox(
            key: Key('static-image'),
            width: 200,
            height: 120,
          ),
          videoAbsPath: 'Attachments/a.mp4',
          engine: engine,
        ),
      ),
    );

    final first = await holdCenter(tester, find.byKey(const Key('live-image')));
    await tester.pump();
    await first.up();
    await tester.pumpAndSettle();

    final second = await holdCenter(
      tester,
      find.byKey(const Key('live-image')),
    );
    await tester.pump();
    await second.up();
    await tester.pumpAndSettle();

    expect(engine.calls.where((c) => c == 'initialize'), hasLength(1));
    expect(engine.calls.where((c) => c == 'play'), hasLength(2));
  });

  testWidgets('引擎初始化失败时保持静态图', (tester) async {
    final engine = FakeVideoEngine(failing: true);
    await tester.pumpWidget(
      host(
        LiveImage(
          image: const SizedBox(
            key: Key('static-image'),
            width: 200,
            height: 120,
          ),
          videoAbsPath: 'Attachments/a.mp4',
          engine: engine,
        ),
      ),
    );

    final gesture = await holdCenter(
      tester,
      find.byKey(const Key('live-image')),
    );
    await tester.pump();

    expect(engine.value.error, isNotNull);
    expect(find.byKey(const Key('static-image')), findsOneWidget);
    expect(find.byKey(const Key('fake-video-view')), findsNothing);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('showBadge=false 时不显示角标', (tester) async {
    await tester.pumpWidget(
      host(
        LiveImage(
          image: const SizedBox(width: 200, height: 120),
          videoAbsPath: 'Attachments/a.mp4',
          engine: FakeVideoEngine(),
          showBadge: false,
        ),
      ),
    );
    expect(find.byKey(const Key('live-badge')), findsNothing);
  });

  testWidgets('预览里 Live 图带 LIVE 角标（普通图片没有）', (tester) async {
    final state = AppState(inMemory: true);
    await state.init();

    await tester.pumpWidget(
      host(
        SingleChildScrollView(
          child: EditorPreview(
            state: state,
            markdown:
                '![](Attachments/live.jpg)\n\n![](Attachments/plain.jpg)\n',
            liveVideos: const {'Attachments/live.jpg': 'Attachments/live.mp4'},
          ),
        ),
      ),
    );

    expect(find.text('LIVE'), findsOneWidget);
    expect(find.byKey(const Key('live-badge')), findsOneWidget);
  });
}
