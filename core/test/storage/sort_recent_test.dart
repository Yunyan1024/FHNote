import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

/// F-97：文档页默认按「最近动过」排序（时间存 recent.json，不依赖 mtime）。
void main() {
  WorkspaceEntry note(String name) => WorkspaceEntry(
    name: name,
    type: EntryType.note,
    relativePath: name,
  );
  WorkspaceEntry folder(String name) => WorkspaceEntry(
    name: name,
    type: EntryType.folder,
    relativePath: name,
  );

  test('[F-97] 最近动过的排最前，没记录的排后面', () {
    final entries = [note('旧.md'), note('新.md'), note('没记录.md')];
    final sorted = sortEntriesByRecent(entries, {'旧.md': 100, '新.md': 900});
    expect(sorted.map((e) => e.name).toList(), ['新.md', '旧.md', '没记录.md']);
  });

  test('[F-97] 时间相同：文件夹在前，再按名称升序', () {
    final entries = [note('b.md'), folder('Z目录'), note('a.md')];
    final sorted = sortEntriesByRecent(entries, {});
    expect(sorted.map((e) => e.name).toList(), ['Z目录', 'a.md', 'b.md']);
  });

  test('[F-97] 不改动传入列表（首页多次排序不会越排越乱）', () {
    final entries = [note('a.md'), note('b.md')];
    sortEntriesByRecent(entries, {'b.md': 5});
    expect(entries.map((e) => e.name).toList(), ['a.md', 'b.md']);
  });
}
