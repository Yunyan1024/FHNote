import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/mindmap_page.dart';

/// F-32 自由画布：拖气泡改数据坐标并写进侧车（缩放/平移是视图操作，见文件末尾说明）。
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

  testWidgets('拖气泡：节点坐标跟着手走并写进侧车', (tester) async {
    final state = await makeState();

    await tester.pumpWidget(
      MaterialApp(home: MindmapPage(state: state, name: 't')),
    );
    await tester.pumpAndSettle();

    // 第一次拖动同时触发 _persist：之后侧车里才有真实坐标可读
    await tester.drag(find.text('中心主题'), const Offset(48, 36));
    await tester.pumpAndSettle();

    final first = await rootNode(state);
    final x1 = (first['x'] as num).toDouble();
    final y1 = (first['y'] as num).toDouble();

    // 再拖一次：Δ 必须原样加到节点坐标上（数据坐标 = 屏幕上挪动的量）
    await tester.drag(find.text('中心主题'), const Offset(-16, 24));
    await tester.pumpAndSettle();

    final second = await rootNode(state);
    expect((second['x'] as num).toDouble(), closeTo(x1 - 16, 8));
    expect((second['y'] as num).toDouble(), closeTo(y1 + 24, 8));

    // 说明：双指缩放/单指平移属于纯视图操作（不改数据），widget 测试里两指手势
    // 会和气泡自己的 onPan 抢手势，断言不稳定，所以这里不覆盖——见 guard/coverage.json 的 note。
  });
}
