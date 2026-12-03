import 'package:notecode_core/src/database/schema.dart';
import 'package:notecode_core/src/models/note.dart';
import 'package:test/test.dart';

void main() {
  group('Column 与列类型', () {
    test('columnTypeFromString 支持全部类型', () {
      expect(columnTypeFromString('title'), ColumnType.title);
      expect(columnTypeFromString('text'), ColumnType.text);
      expect(columnTypeFromString('number'), ColumnType.number);
      expect(columnTypeFromString('date'), ColumnType.date);
      expect(columnTypeFromString('select'), ColumnType.select);
      expect(columnTypeFromString('multiSelect'), ColumnType.multiSelect);
      expect(columnTypeFromString('checkbox'), ColumnType.checkbox);
    });

    test('未知类型回落为 text', () {
      expect(columnTypeFromString('weird'), ColumnType.text);
    });

    test('Column json round-trip', () {
      final c = Column(
        name: '状态',
        type: ColumnType.select,
        options: ['在读', '已读'],
      );
      final r = Column.fromJson(c.toJson());
      expect(r.name, '状态');
      expect(r.type, ColumnType.select);
      expect(r.options, ['在读', '已读']);
    });
  });

  group('DatabaseSchema - frontmatter 解析', () {
    test('解析列定义', () {
      const yaml = 'type: database\n'
          'name: 读书清单\n'
          'columns:\n'
          '  - { name: 书名, type: title }\n'
          '  - { name: 状态, type: select, options: [在读, 已读, 想读] }\n'
          '  - { name: 评分, type: number }';
      final schema = DatabaseSchema.fromFrontmatter(yaml);
      expect(schema.name, '读书清单');
      expect(schema.columns.length, 3);
      expect(schema.columns[0].name, '书名');
      expect(schema.columns[0].type, ColumnType.title);
      expect(schema.columns[1].options, ['在读', '已读', '想读']);
      expect(schema.columns[2].type, ColumnType.number);
    });

    test('解析视图定义', () {
      const yaml = 'name: 表格\n'
          'views:\n'
          '  - { name: 看板, type: board, groupBy: 状态 }';
      final schema = DatabaseSchema.fromFrontmatter(yaml);
      expect(schema.views.length, 1);
      expect(schema.views[0].name, '看板');
      expect(schema.views[0].type, ViewType.board);
      expect(schema.views[0].groupBy, '状态');
    });

    test('titleColumn 优先 title 类型', () {
      final schema = DatabaseSchema(
        name: 'x',
        columns: [
          Column(name: '状态', type: ColumnType.select),
          Column(name: '书名', type: ColumnType.title),
        ],
      );
      expect(schema.titleColumnName, '书名');
    });

    test('无 title 列时回落到第一列', () {
      final schema = DatabaseSchema(
        name: 'x',
        columns: [Column(name: '状态', type: ColumnType.select)],
      );
      expect(schema.titleColumnName, '状态');
    });
  });

  group('DatabaseSchema - round-trip', () {
    test('serialize → parse 一致', () {
      final schema = DatabaseSchema(
        name: '读书清单',
        columns: [
          Column(name: '书名', type: ColumnType.title),
          Column(
            name: '状态',
            type: ColumnType.select,
            options: ['在读', '已读', '想读'],
          ),
          Column(name: '评分', type: ColumnType.number),
        ],
        views: [
          View(name: '表格', type: ViewType.table),
          View(name: '看板', type: ViewType.board, groupBy: '状态'),
        ],
      );
      final parsed = DatabaseSchema.fromFrontmatter(schema.toFrontmatter());
      expect(parsed.name, '读书清单');
      expect(parsed.columns.length, 3);
      expect(parsed.columns[1].options, ['在读', '已读', '想读']);
      expect(parsed.views.length, 2);
      expect(parsed.views[1].type, ViewType.board);
      expect(parsed.views[1].groupBy, '状态');
    });

    test('含空格/特殊字符的名称 round-trip', () {
      final schema = DatabaseSchema(
        name: '我的 书单',
        columns: [Column(name: '评分 (星)', type: ColumnType.number)],
      );
      final parsed = DatabaseSchema.fromFrontmatter(schema.toFrontmatter());
      expect(parsed.name, '我的 书单');
      expect(parsed.columns[0].name, '评分 (星)');
    });
  });

  group('DatabaseRow', () {
    test('fromNote / toNote round-trip', () {
      final note = Note(
        path: 'Databases/读书清单/设计中的设计.md',
        properties: {'书名': '设计中的设计', '状态': '在读', '评分': 4},
        body: '正文',
      );
      final row = DatabaseRow.fromNote(note);
      expect(row.title, '设计中的设计');
      expect(row.values['状态'], '在读');
      final back = row.toNote();
      expect(back.properties, note.properties);
      expect(back.body, '正文');
    });

    test('title 取第一个非空字符串值', () {
      final row = DatabaseRow(
        path: 'x.md',
        values: {'书名': '人类简史', '状态': '已读'},
      );
      expect(row.title, '人类简史');
    });
  });

  group('看板分组', () {
    List<DatabaseRow> rows() => [
          DatabaseRow(path: 'a.md', values: {'书名': 'A', '状态': '在读'}),
          DatabaseRow(path: 'b.md', values: {'书名': 'B', '状态': '已读'}),
          DatabaseRow(path: 'c.md', values: {'书名': 'C', '状态': '在读'}),
          DatabaseRow(path: 'd.md', values: {'书名': 'D'}),
        ];

    test('按单选列分组', () {
      final groups = groupRowsByColumn(
        rows(),
        Column(name: '状态', type: ColumnType.select),
      );
      expect(groups.length, 3);
      final zaiDu = groups.firstWhere((g) => g.name == '在读');
      expect(zaiDu.rows.length, 2);
      final wei = groups.firstWhere((g) => g.name == '（未分组）');
      expect(wei.rows.length, 1);
    });
  });

  group('行排序', () {
    List<DatabaseRow> rows() => [
          DatabaseRow(path: 'a.md', values: {'评分': 3}),
          DatabaseRow(path: 'b.md', values: {'评分': 5}),
          DatabaseRow(path: 'c.md', values: {'评分': 1}),
          DatabaseRow(path: 'd.md', values: {'评分': null}),
        ];

    test('数字升序，空值排后', () {
      final sorted = sortRows(
        rows(),
        Column(name: '评分', type: ColumnType.number),
      );
      expect(sorted.map((r) => r.values['评分']).toList(), [1, 3, 5, null]);
    });

    test('数字降序', () {
      final sorted = sortRows(
        rows(),
        Column(name: '评分', type: ColumnType.number),
        ascending: false,
      );
      expect(sorted.map((r) => r.values['评分']).toList(), [5, 3, 1, null]);
    });

    test('文本排序', () {
      final rows2 = [
        DatabaseRow(path: 'a.md', values: {'书名': 'banana'}),
        DatabaseRow(path: 'b.md', values: {'书名': 'Apple'}),
        DatabaseRow(path: 'c.md', values: {'书名': 'cherry'}),
      ];
      final sorted = sortRows(
        rows2,
        Column(name: '书名', type: ColumnType.title),
      );
      // 字典序：Apple < banana < cherry
      expect(sorted.map((r) => r.values['书名']).toList(),
          ['Apple', 'banana', 'cherry']);
    });
  });
}
