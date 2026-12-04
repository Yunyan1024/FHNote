import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/mindmap_page.dart';

/// F-32 自由画布：拖气泡会改数据坐标并写进侧车；缩放只改变屏幕上看到的位置，不许改数据坐标。
void main() {
  Future<AppState> makeState() async {
    final state = AppState(inMemory: true);
    await state.init();
    await state.createMindmap('t');
    return state;
  }

  /// 从侧车里取中心节点（数据坐标的唯一真相）。
  Future<Map<String, dynamic>> rootNode(AppState state) async {
    final sidecar = await state.readMindmapSidecar('t');
    expect(sidecar, isNotNull, reason: '拖完应当写侧车');
    final nodes = (sidecar!['nodes'] as List).cast<Map>();
    return nodes
        .map((n) => n.cast<String, dynamic>())
        .firstWhere((n) => n['text'] == '中心主题');
  }

  testWidgets('拖气泡改坐标并落盘；双指缩放不动数据坐标', (tester) async {
    final state = await makeState();

    await tester.pumpWidget(
      MaterialApp(home: MindmapPage(state: state, name: 't')),
    );
    await tester.pumpAndSettle();

    final before = await rootNode(state);
    final x0 = (before['x'] as num).toDouble();
    final y0 = (before['y'] as num).toDouble();

    // 单指拖气泡：Δ 直接加到节点坐标上
    await tester.drag(find.text('中心主题'), const Offset(48, 36));
    await tester.pumpAndSettle();

    final dragged = await rootNode(state);
    final dx = (dragged['x'] as num).toDouble();
    final dy = (dragged['y'] as num).toDouble();
    expect(dx, closeTo(x0 + 48, 8));
    expect(dy, closeTo(y0 + 36, 8));
    expect(dragged['x'], isNotNull);

    // 双指张开：屏幕上的气泡位置会变（InteractiveViewer 缩放了），但数据坐标不许变
    final screenBefore = tester.getTopLeft(find.text('中心主题'));
    final center = tester.getCenter(find.text('中心主题'));
    final g1 = await tester.startGesture(center + const Offset(-30, 0));
    final g2 = await tester.startGesture(center + const Offset(30, 0));
    await tester.pump();
    await g1.moveBy(const Offset(-60, 0));
    await g2.moveBy(const Offset(60, 0));
    await tester.pump();
    await g1.up();
    await g2.up();
    await tester.pumpAndSettle();

    final zoomed = await rootNode(state);
    expect((zoomed['x'] as num).toDouble(), dx, reason: '缩放不能改数据坐标');
    expect((zoomed['y'] as num).toDouble(), dy, reason: '缩放不能改数据坐标');
    expect(
      tester.getTopLeft(find.text('中心主题')),
      isNot(screenBefore),
      reason: '双指张开后屏幕位置应当变化',
    );
  });
}
