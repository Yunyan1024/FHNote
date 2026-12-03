import 'package:notecode_core/src/models/note.dart';
import 'package:test/test.dart';

void main() {
  group('Note.parse - frontmatter 解析', () {
    test('无 frontmatter 时全文为正文', () {
      final note = Note.parse('a.md', '# 标题\n\n正文内容');
      expect(note.properties, isEmpty);
      expect(note.body, '# 标题\n\n正文内容');
    });

    test('有 frontmatter 时正确拆分属性与正文', () {
      const content = '---\n'
          'type: note\n'
          'tags: [生活, 待办]\n'
          'cards: 2\n'
          '---\n'
          '# 今日待办\n\n- [ ] 事项';
      final note = Note.parse('Notes/今日待办.md', content);
      expect(note.properties['type'], 'note');
      expect(note.properties['tags'], ['生活', '待办']);
      expect(note.properties['cards'], 2);
      expect(note.body, '# 今日待办\n\n- [ ] 事项');
    });

    test('CRLF 换行也能正确解析', () {
      const content = '---\r\n'
          'title: 测试\r\n'
          '---\r\n'
          'body\r\nline2';
      final note = Note.parse('x.md', content);
      expect(note.properties['title'], '测试');
      expect(note.body, 'body\nline2');
    });

    test('frontmatter 无结束标记时视为正文', () {
      const content = '---\ntitle: 未闭合';
      final note = Note.parse('x.md', content);
      expect(note.properties, isEmpty);
      expect(note.body, content);
    });
  });

  group('Note.parse - 属性标量类型', () {
    test('布尔与 null', () {
      final note = Note.parse(
        'x.md',
        '---\ndone: true\nskip: false\nempty: null\n---\nbody',
      );
      expect(note.properties['done'], true);
      expect(note.properties['skip'], false);
      expect(note.properties['empty'], isNull);
    });

    test('数字（整数/浮点）', () {
      final note = Note.parse('x.md', '---\ncount: 42\nratio: 1.5\n---\nb');
      expect(note.properties['count'], 42);
      expect(note.properties['ratio'], 1.5);
    });

    test('引号字符串', () {
      final note = Note.parse('x.md', '---\nname: "带 空格"\n---\nb');
      expect(note.properties['name'], '带 空格');
    });
  });

  group('Note.toMarkdown - 序列化', () {
    test('空属性只输出正文', () {
      final note = Note(path: 'x.md', body: 'just body');
      expect(note.toMarkdown(), 'just body');
    });

    test('属性 + 正文正确输出，且 round-trip 一致', () {
      final note = Note(
        path: 'x.md',
        properties: {'type': 'note', 'tags': ['a', 'b'], 'cards': 3},
        body: '# hi\n\nbody',
      );
      final md = note.toMarkdown();
      final reparsed = Note.parse('x.md', md);
      expect(reparsed.properties['type'], 'note');
      expect(reparsed.properties['tags'], ['a', 'b']);
      expect(reparsed.properties['cards'], 3);
      expect(reparsed.body, '# hi\n\nbody');
    });

    test('含特殊字符的字符串属性加引号，round-trip 不变', () {
      final note = Note(
        path: 'x.md',
        properties: {'title': 'a: b # c'},
        body: 'b',
      );
      final reparsed = Note.parse('x.md', note.toMarkdown());
      expect(reparsed.properties['title'], 'a: b # c');
    });
  });

  group('parseSimpleYaml', () {
    test('空文本返回空 map', () {
      expect(parseSimpleYaml(''), isEmpty);
    });

    test('空列表', () {
      expect(parseSimpleYaml('tags: []'), {'tags': <String>[]});
    });

    test('忽略无冒号行与空行', () {
      expect(parseSimpleYaml('a: 1\n\nnot a kv\nb: 2'), {'a': 1, 'b': 2});
    });
  });
}
