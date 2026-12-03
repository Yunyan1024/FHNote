import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

void main() {
  group('问答卡锚点编码', () {
    test('拼接后能拆回原文', () {
      final anchor = joinBasicAnchor('什么是 FSRS？', '一个记忆调度算法');
      final parts = splitBasicAnchor(anchor);
      expect(parts.front, '什么是 FSRS？');
      expect(parts.back, '一个记忆调度算法');
    });

    test('没有分隔符时整段是正面、背面为空', () {
      final parts = splitBasicAnchor('只有正面');
      expect(parts.front, '只有正面');
      expect(parts.back, '');
    });

    test('背面里出现分隔符也不影响第一次拆分', () {
      final parts = splitBasicAnchor('正面|||背面|||还有');
      expect(parts.front, '正面');
      expect(parts.back, '背面|||还有');
    });

    test('空字符串', () {
      final parts = splitBasicAnchor('');
      expect(parts.front, '');
      expect(parts.back, '');
    });
  });
}
