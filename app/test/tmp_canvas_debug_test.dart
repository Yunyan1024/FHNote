// 临时诊断（验证完即删）：打印遮挡页画布尺寸与拖拽后的状态。
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/occlusion_page.dart';

void main() {
  testWidgets('debug: canvas rect and drag', (tester) async {
    final state = AppState(inMemory: true);
    await state.init();

    await tester.pumpWidget(
      MaterialApp(
        home: OcclusionPage(
          state: state,
          imageUrl: 'Attachments/pic.png',
          source: 'Notes/a.md',
          aspectOverride: 1.0,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final rect = tester.getRect(find.byKey(const Key('occlusion-canvas')));
    // ignore: avoid_print
    print('DEBUG canvas rect=$rect');

    final start = Offset(
      rect.left + rect.width * 0.2,
      rect.top + rect.height * 0.2,
    );
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(Offset(rect.width * 0.4, 0));
    await tester.pump();
    await gesture.moveBy(Offset(0, rect.height * 0.4));
    await tester.pump();
    // ignore: avoid_print
    print(
      'DEBUG during drag texts=${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList()}',
    );
    await gesture.up();
    await tester.pumpAndSettle();

    // ignore: avoid_print
    print(
      'DEBUG after drag texts=${tester.widgetList<Text>(find.byType(Text)).map((t) => t.data).toList()}',
    );

    expect(find.byKey(const Key('occlusion-canvas')), findsOneWidget);
  });
}
