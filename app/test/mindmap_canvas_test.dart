import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/mindmap_page.dart';

/// F-32 自由画布：单指拖气泡，屏幕上的节点跟着手走，并且坐标写进侧车。
///
/// 只断言「拖动前后屏幕位移 ≈ 手势位移」+「侧车被写出来」，
/// 不去猜 autoLayout 给的绝对坐标，也不做两次拖动——手势 slop 会让第二次拖动不稳定。
void main() {
  testWidgets('拖气泡：节点跟着手移动，坐标写进侧车', (tester) async {
    final state = AppState(inMemory: true);
    await state.init();
    await state.createMindmap('t');

    await tester.pumpWidget(
      MaterialApp(home: MindmapPage(state: state, name: 't')),
    );
    await tester.pumpAndSettle();

    expect(find.text('中心主题'), findsOneWidget);
    final before = tester.getTopLeft(find.text('中心主题'));

    // 单指拖动：手势位移是 (40, 30)，屏幕上节点应当移动同样的量（允许 slop 误差）
    await tester.drag(find.text('中心主题'), const Offset(40, 30));
    await tester.pumpAndSettle();

    final after = tester.getTopLeft(find.text('中心主题'));
    expect((after.dx - before.dx), closeTo(40, 12), reason: '节点没有跟着手指横向移动');
    expect((after.dy - before.dy), closeTo(30, 12), reason: '节点没有跟着手指纵向移动');

    // 拖动结束后必须落盘：侧车里有节点坐标
    final sidecar = await state.readMindmapSidecar('t');
    expect(sidecar, isNotNull, reason: '拖完要写侧车，否则重启就回到自动布局');
    final nodes = (sidecar!['nodes'] as List).cast<Map>();
    expect(nodes, isNotEmpty);
    final root = nodes.map((n) => n.cast<String, dynamic>()).firstWhere((n) => n['text'] == '中心主题');
    expect(root['x'], isA<num>());
    expect(root['y'], isA<num>());
  });
}
