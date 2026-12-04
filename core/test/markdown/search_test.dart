import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

/// F-103 首页搜索（纯逻辑）：标题命中优先、正文给片段、结果带路径。
void main() {
  test('[F-103] 标题命中排在前', () {
    final hits = searchNotes({
      '数学/错题.md': '正文里也有三角形',
      '三角形面积.md': '无关正文',
    }, '三角形');
    expect(hits.length, 2);
    expect(hits.first.path, '三角形面积.md');
    expect(hits.first.titleMatch, isTrue);
    expect(hits.last.titleMatch, isFalse);
  });

  test('[F-103] 只命中正文时给带上下文的片段', () {
    final hits = searchNotes({'笔记.md': '前面的话，这里有勾股定理，后面的话'}, '勾股定理');
    expect(hits.length, 1);
    expect(hits.single.titleMatch, isFalse);
    expect(hits.single.snippet, contains('勾股定理'));
    expect(hits.single.snippet.length, lessThan(80));
  });

  test('[F-103] 忽略大小写，且能搜到英文', () {
    final hits = searchNotes({'a.md': 'Hello FSRS World'}, 'fsrs');
    expect(hits.single.path, 'a.md');
  });

  test('[F-103] 空查询返回空（界面自己决定显示首页）', () {
    expect(searchNotes({'a.md': 'x'}, '   '), isEmpty);
  });

  test('[F-103] 路径与父目录解析', () {
    expect(noteTitleOf('语文/静夜思.md'), '静夜思');
    expect(noteParentOf('语文/静夜思.md'), '语文');
    expect(noteParentOf('根.md'), '');
  });

  test('[F-103] 片段太长时会截断并加省略号', () {
    final body = '${'a' * 100}关键词${'b' * 100}';
    final snippet = snippetAround(body, '关键词');
    expect(snippet.startsWith('…'), isTrue);
    expect(snippet.endsWith('…'), isTrue);
  });
}
