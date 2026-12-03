import 'package:notecode_core/src/database/schema.dart';
import 'package:test/test.dart';

void main() {
  group('视图类型 - gallery', () {
    test('viewTypeFromString 支持 gallery', () {
      expect(viewTypeFromString('gallery'), ViewType.gallery);
      expect(viewTypeFromString('board'), ViewType.board);
      expect(viewTypeFromString('table'), ViewType.table);
      expect(viewTypeFromString('weird'), ViewType.table);
    });

    test('viewTypeToString', () {
      expect(viewTypeToString(ViewType.gallery), 'gallery');
      expect(viewTypeToString(ViewType.board), 'board');
      expect(viewTypeToString(ViewType.table), 'table');
    });

    test('View json round-trip gallery', () {
      final v = View(name: '画廊', type: ViewType.gallery);
      final r = View.fromJson(v.toJson());
      expect(r.type, ViewType.gallery);
      expect(r.name, '画廊');
    });
  });

  group('filterRows', () {
    final col = Column(name: '状态', type: ColumnType.select);
    final rows = [
      DatabaseRow(path: 'a.md', values: {'状态': '读完'}),
      DatabaseRow(path: 'b.md', values: {'状态': '在读'}),
      DatabaseRow(path: 'c.md', values: {}),
      DatabaseRow(path: 'd.md', values: {'状态': '读完'}),
    ];

    test('按值等值过滤', () {
      final r = filterRows(rows, col, '读完');
      expect(r.length, 2);
      expect(r.every((x) => x.values['状态'] == '读完'), isTrue);
    });

    test('null 过滤返回空值行', () {
      final r = filterRows(rows, col, null);
      expect(r.length, 1);
      expect(r.first.path, 'c.md');
    });

    test('空字符串值也视为空值过滤', () {
      final rows2 = [
        DatabaseRow(path: 'a.md', values: {'状态': ''}),
        DatabaseRow(path: 'b.md', values: {'状态': '在读'}),
      ];
      final r = filterRows(rows2, col, '');
      expect(r.length, 1);
      expect(r.first.path, 'a.md');
    });

    test('无匹配返回空', () {
      final r = filterRows(rows, col, '不存在的值');
      expect(r, isEmpty);
    });
  });
}
