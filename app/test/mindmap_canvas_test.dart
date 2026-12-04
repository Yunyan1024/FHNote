import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/mindmap_page.dart';

/// F-32 自由画布：单指拖气泡，节点跟着手走，坐标写进侧车。
///
/// 为什么不用 `tester.drag(finder, offset)`：它把整段位移塞进一个 move 事件，
/// 会被 PanGestureRecognizer 的 slop（约 36px）整段吃掉，节点一动不动，
/// 看起来像「拖拽坏了」。改成多次小步 move 才能真实模拟手指。
void main() {
  testWidgets('拖气泡：节点跟着手走且坐标写进侧车', (tester) async {
    final state = AppState(inMemory: true);
    await state.init();
    await state.createMindmap('t');

    await tester.pumpWidget(
      MaterialApp(home: MindmapPage(state: state, name: 't')),
    );
    await tester.pumpAndSettle();

    expect(find.text('中心主题'), findsOneWidget);

    // 先点保存，把自动布局的坐标写进侧车，作为「拖动前」的基准（不写死坐标）
    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();
    final baseline = await state.readMindmapSidecar('t');
    expect(baseline, isNotNull, reason: '点保存后应当写出侧车');
    final baseRoot = (baseline!['nodes'] as List)
        .cast<Map>()
        .map((n) => n.cast<String, dynamic>())
        .firstWhere((n) => n['text'] == '中心主题');
    final baseX = (baseRoot['x'] as num).toDouble();
    final baseY = (baseRoot['y'] as num).toDouble();

    final before = tester.getTopLeft(find.text('中心主题'));

    // 10 步 × (10,7)：总位移 (100,70)，其中一部分会被 slop 吃掉，剩下的必须落到节点上
    final gesture = await tester.startGesture(tester.getCenter(find.text('中心主题')));
    await tester.pump();
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(10, 7));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();

    final after = tester.getTopLeft(find.text('中心主题'));
    final dx = after.dx - before.dx;
    final dy = after.dy - before.dy;
    expect(dx, greaterThan(20), reason: '屏幕上的气泡没有横向移动');
    expect(dy, greaterThan(10), reason: '屏幕上的气泡没有纵向移动');
    expect(dx, lessThanOrEqualTo(100));
    expect(dy, lessThanOrEqualTo(70));

    // 拖动结束必须落盘，且数据坐标要和屏幕位移一致（数据 = 用户看到的）
    final sidecar = await state.readMindmapSidecar('t');
    expect(sidecar, isNotNull, reason: '拖完要写侧车，否则重启回到自动布局');
    final nodes = (sidecar!['nodes'] as List).cast<Map>();
    final root = nodes
        .map((n) => n.cast<String, dynamic>())
        .firstWhere((n) => n['text'] == '中心主题');
    final modelX = (root['x'] as num).toDouble();
    final modelY = (root['y'] as num).toDouble();

    // 真正要守的是「模型位移 == 屏幕位移」，两边别各走各的
    expect(modelX - baseX, closeTo(dx, 3), reason: '数据坐标和屏幕位移对不上');
    expect(modelY - baseY, closeTo(dy, 3), reason: '数据坐标和屏幕位移对不上');

    // 让保存提示条（SnackBar）的计时器走完，避免 pending timer
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
