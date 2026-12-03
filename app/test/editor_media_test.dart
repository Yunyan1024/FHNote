import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/media_picker.dart';
import 'package:notecode_app/pages/editor_page.dart';
import 'package:notecode_app/widgets/editor_preview.dart';
import 'package:notecode_app/pages/video_player_page.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import 'fake_video_engine.dart';

/// 假的选择器：返回预设结果并记录调用次数。
class _FakePicker implements MediaPicker {
  _FakePicker({this.image, this.video});

  final PickedMedia? image;
  final PickedMedia? video;
  int imageCalls = 0;
  int videoCalls = 0;

  @override
  Future<PickedMedia?> pickImage() async {
    imageCalls++;
    return image;
  }

  @override
  Future<PickedMedia?> pickVideo() async {
    videoCalls++;
    return video;
  }
}

PickedMedia _img(String path) =>
    PickedMedia(path: path, kind: nc.MediaKind.image);

PickedMedia _vid(String path) =>
    PickedMedia(path: path, kind: nc.MediaKind.video);

void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  Future<void> pumpEditor(
    WidgetTester tester,
    MediaPicker picker, {
    String body = '',
  }) async {
    await state.createNote('Notes/t.md', body: body);
    await tester.pumpWidget(
      MaterialApp(
        home: EditorPage(
          state: state,
          notePath: 'Notes/t.md',
          mediaPicker: picker,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  String bodyText(WidgetTester tester) =>
      tester.widget<TextField>(find.byType(TextField)).controller!.text;

  testWidgets('点图片按钮：选中后插入 Markdown 媒体语法', (tester) async {
    final picker = _FakePicker(image: _img('/tmp/pick/photo.png'));
    await pumpEditor(tester, picker, body: '');

    await tester.tap(find.byIcon(Icons.image_outlined));
    await tester.pumpAndSettle();

    expect(picker.imageCalls, 1);
    expect(bodyText(tester), contains('![](Attachments/photo.png)'));
    // 独占一行
    expect(bodyText(tester), startsWith('![](Attachments/photo.png)'));
  });

  testWidgets('点视频按钮：选中后插入 .mp4 媒体语法', (tester) async {
    final picker = _FakePicker(video: _vid('/tmp/pick/clip.mp4'));
    await pumpEditor(tester, picker, body: '');

    await tester.ensureVisible(find.byIcon(Icons.movie_outlined));
    await tester.tap(find.byIcon(Icons.movie_outlined));
    await tester.pumpAndSettle();

    expect(picker.videoCalls, 1);
    expect(bodyText(tester), contains('![](Attachments/clip.mp4)'));
  });

  testWidgets('在已有文字中间插入：自动另起一行', (tester) async {
    final picker = _FakePicker(image: _img('/tmp/pick/a.png'));
    await pumpEditor(tester, picker, body: 'hello world');

    // 光标放到 hello 之后（第 5 个字符处）
    final tf = tester.widget<TextField>(find.byType(TextField));
    tf.controller!.selection = const TextSelection.collapsed(offset: 5);
    await tester.pump();

    await tester.tap(find.byIcon(Icons.image_outlined));
    await tester.pumpAndSettle();

    expect(bodyText(tester), 'hello\n![](Attachments/a.png)\n world');
  });

  testWidgets('取消选择：不改动正文', (tester) async {
    final picker = _FakePicker(image: null, video: null);
    await pumpEditor(tester, picker, body: '原文');

    await tester.tap(find.byIcon(Icons.image_outlined));
    await tester.pumpAndSettle();

    expect(picker.imageCalls, 1);
    expect(bodyText(tester), '原文');
  });

  testWidgets('插入后可撤销', (tester) async {
    final picker = _FakePicker(image: _img('/tmp/pick/b.png'));
    await pumpEditor(tester, picker, body: 'x');

    await tester.tap(find.byIcon(Icons.image_outlined));
    await tester.pumpAndSettle();
    expect(bodyText(tester), contains('![](Attachments/b.png)'));

    await tester.tap(find.byIcon(Icons.undo));
    await tester.pump();

    expect(bodyText(tester), 'x');
  });

  testWidgets('预览模式：显示渲染视图并隐藏源码输入框', (tester) async {
    await pumpEditor(tester, _FakePicker(), body: '# 标题\n\n正文');

    expect(find.byType(TextField), findsOneWidget);

    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pumpAndSettle();

    expect(find.byType(EditorPreview), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('标题'), findsOneWidget);

    // 切回编辑
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('预览模式：点视频封面进入全屏播放器', (tester) async {
    final engine = FakeVideoEngine();
    await state.createNote('Notes/t.md', body: '![](Attachments/clip.mp4)');
    await tester.pumpWidget(MaterialApp(
      home: EditorPage(
        state: state,
        notePath: 'Notes/t.md',
        mediaPicker: _FakePicker(),
        videoEngineBuilder: (_) => engine,
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('media-video-Attachments/clip.mp4')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('media-video-Attachments/clip.mp4')));
    await tester.pumpAndSettle();

    expect(find.byType(VideoPlayerPage), findsOneWidget);
  });

  testWidgets('预览模式：图片按 Markdown 渲染成图片块', (tester) async {
    await pumpEditor(tester, _FakePicker(), body: '![](Attachments/pic.png)');

    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('media-image-Attachments/pic.png')),
      findsOneWidget,
    );
  });
}
