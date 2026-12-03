import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

void main() {
  group('NoteCode Core 骨架', () {
    test('版本信息存在', () {
      expect(NoteCodeCore.name, 'NoteCode Core');
      expect(NoteCodeCore.version, isNotEmpty);
    });

    test('库可被 import', () {
      // 能 import 且不抛错即通过
      expect(NoteCodeCore.name, isA<String>());
    });
  });
}
