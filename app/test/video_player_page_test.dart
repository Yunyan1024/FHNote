import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/video_player_page.dart';

import 'fake_video_engine.dart';

void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  Future<FakeVideoEngine> pumpPlayer(
    WidgetTester tester, {
    Duration duration = const Duration(minutes: 2),
    Duration position = Duration.zero,
    bool failing = false,
  }) async {
    final engine = FakeVideoEngine(
      initialDuration: duration,
      initialPosition: position,
      failing: failing,
    );
    await tester.pumpWidget(MaterialApp(
      home: VideoPlayerPage(
        state: state,
        url: 'Attachments/v.mp4',
        engine: engine,
      ),
    ));
    await tester.pumpAndSettle();
    return engine;
  }

  testWidgets('初始化后显示画面、时长与控制条', (tester) async {
    final engine = await pumpPlayer(
      tester,
      duration: const Duration(minutes: 1, seconds: 30),
    );

    expect(engine.calls, contains('initialize'));
    expect(find.byKey(const Key('fake-video-view')), findsOneWidget);
    expect(find.text('0:00 / 1:30'), findsOneWidget);
    expect(find.byKey(const Key('video-progress')), findsOneWidget);
    expect(find.byKey(const Key('video-speed')), findsOneWidget);
    expect(find.byKey(const Key('video-bookmark')), findsOneWidget);
  });

  testWidgets('打不开视频时显示错误文案', (tester) async {
    await pumpPlayer(tester, failing: true);
    expect(find.textContaining('假引擎：视频损坏'), findsOneWidget);
  });

  testWidgets('点画面切换控制条显隐', (tester) async {
    await pumpPlayer(tester);
    final surface = find.byKey(const Key('video-surface'));

    AnimatedOpacity opacity() => tester.widget<AnimatedOpacity>(
          find.ancestor(
            of: find.byKey(const Key('video-play')),
            matching: find.byType(AnimatedOpacity),
          ),
        );

    expect(opacity().opacity, 1.0);

    await tester.tapAt(tester.getCenter(surface));
    await tester.pumpAndSettle();
    expect(opacity().opacity, 0.0);

    await tester.tapAt(tester.getCenter(surface));
    await tester.pumpAndSettle();
    expect(opacity().opacity, 1.0);
  });

  testWidgets('播放 / 暂停按钮', (tester) async {
    final engine = await pumpPlayer(tester);

    await tester.tap(find.byKey(const Key('video-play')));
    await tester.pumpAndSettle();
    expect(engine.calls, contains('pause'));

    await tester.tap(find.byKey(const Key('video-play')));
    await tester.pumpAndSettle();
    expect(engine.calls, contains('play'));
  });

  testWidgets('点进度条 50% 会 seek', (tester) async {
    final engine = await pumpPlayer(
      tester,
      duration: const Duration(minutes: 2),
    );

    final rect = tester.getRect(find.byKey(const Key('video-progress')));
    await tester.tapAt(Offset(rect.left + rect.width * 0.5, rect.center.dy));
    await tester.pumpAndSettle();

    expect(engine.seeks, isNotEmpty);
    expect(
      engine.seeks.last.inMilliseconds,
      closeTo(const Duration(minutes: 1).inMilliseconds, 200),
    );
  });

  testWidgets('倍速菜单：选 1.5x 生效', (tester) async {
    final engine = await pumpPlayer(tester);

    expect(find.text('1x'), findsOneWidget); // 按钮上显示的当前倍速

    await tester.tap(find.byKey(const Key('video-speed')));
    await tester.pumpAndSettle();

    expect(find.text('播放速度'), findsOneWidget);
    await tester.tap(find.text('1.5x'));
    await tester.pumpAndSettle();

    expect(engine.speeds.last, 1.5);
    expect(find.text('1.5x'), findsOneWidget);
  });

  testWidgets('长按满 1 秒变 2×，松手恢复原倍速', (tester) async {
    final engine = await pumpPlayer(tester);

    // 先选 1.5x
    await tester.tap(find.byKey(const Key('video-speed')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1.5x'));
    await tester.pumpAndSettle();
    expect(engine.speeds.last, 1.5);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('video-surface'))),
    );
    await tester.pump(const Duration(milliseconds: 1200));
    expect(engine.speeds.last, 2.0);
    expect(find.text('2x'), findsWidgets);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(engine.speeds.last, 1.5);
  });

  testWidgets('长按不到 1 秒不变 2×', (tester) async {
    final engine = await pumpPlayer(tester);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('video-surface'))),
    );
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.up();
    await tester.pumpAndSettle();

    expect(engine.speeds, isNot(contains(2.0)));
  });

  testWidgets('书签面板：打开后视频缩左、列表可见', (tester) async {
    await pumpPlayer(tester);

    await tester.tap(find.byKey(const Key('video-bookmark')));
    await tester.pumpAndSettle();

    expect(find.text('书签'), findsOneWidget);
    expect(find.textContaining('还没有书签'), findsOneWidget);
    expect(find.byKey(const Key('bookmark-add')), findsOneWidget);

    // 关闭面板
    await tester.tap(find.byKey(const Key('video-bookmark')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('bookmark-add')), findsNothing);
  });

  testWidgets('加书签：出现在列表并持久化', (tester) async {
    final engine = await pumpPlayer(tester);
    engine.setPosition(const Duration(seconds: 42));
    await tester.pump();

    await tester.tap(find.byKey(const Key('video-bookmark')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bookmark-add')));
    await tester.pumpAndSettle();

    // 对话框里改名字
    await tester.enterText(find.byType(TextField), '重点');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.text('重点'), findsOneWidget);
    expect(find.text('0:42'), findsOneWidget);

    final saved = await state.readBookmarkIndex();
    final list = saved.forUrl('Attachments/v.mp4');
    expect(list, hasLength(1));
    expect(list.single.name, '重点');
    expect(list.single.time, const Duration(seconds: 42));
  });

  testWidgets('点书签跳转到对应时间', (tester) async {
    final engine = await pumpPlayer(tester);
    engine.setPosition(const Duration(seconds: 30));
    await tester.pump();

    await tester.tap(find.byKey(const Key('video-bookmark')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bookmark-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    // 播放到别处再点书签
    engine.setPosition(const Duration(seconds: 5));
    await tester.pump();
    await tester.tap(find.byKey(const Key('bookmark-item-0')));
    await tester.pumpAndSettle();

    expect(engine.seeks.last, const Duration(seconds: 30));
  });

  testWidgets('重命名与删除书签', (tester) async {
    final engine = await pumpPlayer(tester);
    engine.setPosition(const Duration(seconds: 10));
    await tester.pump();

    await tester.tap(find.byKey(const Key('video-bookmark')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bookmark-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    expect(find.text('书签 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('bookmark-rename-0')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '新名字');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.text('新名字'), findsOneWidget);

    await tester.tap(find.byKey(const Key('bookmark-delete-0')));
    await tester.pumpAndSettle();
    expect(find.textContaining('还没有书签'), findsOneWidget);

    final saved = await state.readBookmarkIndex();
    expect(saved.forUrl('Attachments/v.mp4'), isEmpty);
  });

  testWidgets('书签重启后保留（从 state 读回）', (tester) async {
    final engine = FakeVideoEngine(initialDuration: const Duration(minutes: 1));
    await tester.pumpWidget(MaterialApp(
      home: VideoPlayerPage(
        state: state,
        url: 'Attachments/v.mp4',
        engine: engine,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('video-bookmark')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('bookmark-add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(find.text('书签 1'), findsOneWidget);

    // 重新进页面（模拟重启）
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pumpAndSettle();

    final engine2 = FakeVideoEngine(initialDuration: const Duration(minutes: 1));
    await tester.pumpWidget(MaterialApp(
      home: VideoPlayerPage(
        state: state,
        url: 'Attachments/v.mp4',
        engine: engine2,
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('video-bookmark')));
    await tester.pumpAndSettle();

    expect(find.text('书签 1'), findsOneWidget);
  });
}
