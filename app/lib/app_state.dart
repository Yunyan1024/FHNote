import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;
import 'package:path_provider/path_provider.dart';

/// 全局应用状态：持有工作区、卡片索引、主题偏好。
///
/// 用一个 [ChangeNotifier] 贯穿各页，避免引入第三方状态管理库。
///
/// 测试用 [inMemory] 模式：所有读写走内存，不碰真实磁盘，从而规避
/// widget 测试（FakeAsync）里真实 IO 的坑。
class AppState extends ChangeNotifier {
  AppState({this.rootOverride, this.inMemory = false});

  /// 测试用：覆盖工作区根目录（绕过 path_provider）。
  final String? rootOverride;

  /// 测试用：内存模式（不落盘）。
  final bool inMemory;

  nc.Workspace? _ws;
  nc.CardIndex cardIndex = nc.CardIndex();
  nc.CardService? cardService;

  /// 主题模式（system / dark / light）。
  ThemeMode themeMode = ThemeMode.system;

  // 内存虚拟文件系统（inMemory 时使用）
  final Map<String, String> _files = {}; // 相对路径 -> 内容
  final Map<String, String> _meta = {}; // meta 文件名 -> JSON 内容

  nc.Workspace get ws => _ws!;

  String get _rootPath => inMemory ? '/mem' : _ws!.rootPath;

  /// 初始化：定位可写目录并建好工作区骨架。
  Future<void> init() async {
    if (inMemory) {
      _ws = nc.Workspace('/mem');
    } else {
      final Directory? ext = await getExternalStorageDirectory();
      final base = ext ?? await getApplicationDocumentsDirectory();
      final root = rootOverride ?? '${base.path}/NoteCode';
      _ws = nc.Workspace(root);
      await Directory(root).create(recursive: true);
      await Directory('$root/Notes').create(recursive: true);
      await Directory('$root/Databases').create(recursive: true);
      await Directory('$root/Mindmaps').create(recursive: true);
    }

    cardIndex = await readCardIndex();
    cardService = nc.CardService(index: cardIndex);

    final prefs = await _readMeta('prefs.json');
    final t = prefs['theme'] as String?;
    themeMode = t == 'dark'
        ? ThemeMode.dark
        : t == 'light'
            ? ThemeMode.light
            : ThemeMode.system;
  }

  // ── 虚拟文件系统原语 ─────────────────────────
  Future<String?> _readFile(String rel) async {
    if (inMemory) return _files[rel];
    final f = File('$_rootPath/$rel');
    if (!await f.exists()) return null;
    return await f.readAsString();
  }

  Future<void> _writeFile(String rel, String content) async {
    if (inMemory) {
      _files[rel] = content;
      return;
    }
    final f = File('$_rootPath/$rel');
    await f.parent.create(recursive: true);
    await f.writeAsString(content);
  }

  Future<List<String>> _listFiles(String relDir) async {
    if (inMemory) {
      final prefix = relDir.isEmpty ? '' : '$relDir/';
      return _files.keys
          .where((p) => p.startsWith(prefix))
          .map((p) => p.substring(prefix.length))
          .where((s) => !s.contains('/'))
          .toList();
    }
    final dir = Directory('$_rootPath/$relDir');
    if (!await dir.exists()) return [];
    final out = <String>[];
    await for (final e in dir.list()) {
      if (e is File) out.add(e.path.split('/').last);
    }
    return out;
  }

  Future<void> _mkdir(String relDir) async {
    if (inMemory) return; // 目录隐式存在
    await Directory('$_rootPath/$relDir').create(recursive: true);
  }

  Future<Map<String, dynamic>> _readMeta(String name) async {
    if (inMemory) {
      final t = _meta[name];
      if (t == null || t.trim().isEmpty) return const {};
      return jsonDecode(t) as Map<String, dynamic>;
    }
    return _ws!.readMetaJson(name);
  }

  Future<void> _writeMeta(String name, Map<String, dynamic> data) async {
    if (inMemory) {
      _meta[name] = jsonEncode(data);
      return;
    }
    await _ws!.writeMetaJson(name, data);
  }

  // ── 笔记 / 文件树 ──────────────────────────────
  Future<List<nc.WorkspaceEntry>> listTree() {
    if (!inMemory) return _ws!.listTree();
    // 内存模式：由文件路径重建简单树（仅顶层，够测试/预览用）
    final top = <String, nc.WorkspaceEntry>{};
    for (final p in _files.keys) {
      final seg = p.split('/');
      final first = seg.first;
      top.putIfAbsent(
        first,
        () => nc.WorkspaceEntry(
          name: first,
          type: _entryTypeForName(seg.last),
          relativePath: first,
        ),
      );
    }
    return Future.value(top.values.toList());
  }

  nc.EntryType _entryTypeForName(String name) {
    if (name.endsWith('.md')) return nc.EntryType.note;
    return nc.EntryType.file;
  }

  Future<nc.Note> readNote(String path) async {
    final content = await _readFile(path);
    return nc.Note.parse(path, content ?? '');
  }

  Future<void> writeNote(nc.Note note) => _writeFile(note.path, note.toMarkdown());

  Future<nc.Note> createNote(String rel, {String body = ''}) async {
    final note = nc.Note(path: rel, body: body);
    await writeNote(note);
    return note;
  }

  Future<void> deleteEntry(String rel) async {
    if (inMemory) {
      _files.remove(rel);
      _files.removeWhere((k, _) => k.startsWith('$rel/'));
      return;
    }
    await _ws!.delete(rel);
  }

  Future<void> createFolder(String rel) => _mkdir(rel);

  // ── 闪卡 ──────────────────────────────────────
  Future<void> persistCards() async {
    if (inMemory) {
      _meta['cards.json'] = cardIndex.encode();
      return;
    }
    await _ws!.writeCardIndex(cardIndex);
  }

  Future<nc.CardIndex> readCardIndex() async {
    if (inMemory) {
      final t = _meta['cards.json'];
      if (t == null || t.trim().isEmpty) return nc.CardIndex();
      return nc.CardIndex.decode(t);
    }
    return _ws!.readCardIndex();
  }

  /// 新建一个空卡组。空名/重名返回 false；成功后立即持久化。
  Future<bool> createDeck(String name) async {
    final ok = cardService!.addDeck(name);
    if (ok) await persistCards();
    return ok;
  }

  /// 从正文里的 `==高亮==` 生成挖空卡。返回本次生成的卡数。
  int makeClozeCards({
    required String source,
    required String deck,
    required String body,
  }) {
    final re = RegExp(r'==(.+?)==');
    var n = 0;
    for (final m in re.allMatches(body)) {
      cardService!.createCard(
        type: nc.CardType.cloze,
        deck: deck,
        source: source,
        anchor: m.group(0)!,
      );
      n++;
    }
    return n;
  }

  /// 从导图文本生成挖空卡。返回卡数。
  int makeClozeFromMindmap({
    required String source,
    required String deck,
    required String text,
  }) {
    final mm = nc.MindMap.parse(source, text);
    var n = 0;
    for (final node in mm.nodes) {
      if (node.isCloze) {
        cardService!.createCard(
          type: nc.CardType.cloze,
          deck: deck,
          source: source,
          anchor: node.text,
        );
        n++;
      }
    }
    return n;
  }

  // ── 多维表格 ──────────────────────────────────
  Future<void> createDatabase(String name) async {
    final schema = nc.DatabaseSchema(name: name, columns: [
      const nc.Column(name: '名称', type: nc.ColumnType.title),
      const nc.Column(
        name: '状态',
        type: nc.ColumnType.select,
        options: ['未开始', '进行中', '完成'],
      ),
    ]);
    await saveDatabaseSchema(name, schema);
  }

  Future<void> saveDatabaseSchema(String name, nc.DatabaseSchema schema) async {
    final content = '---\n${schema.toFrontmatter()}---\n';
    await _writeFile('Databases/$name/_schema.md', content);
  }

  Future<nc.DatabaseSchema?> readDatabaseSchema(String name) async {
    final text = await _readFile('Databases/$name/_schema.md');
    if (text == null) return null;
    final m = RegExp(r'^---\n([\s\S]*?)\n---').firstMatch(text);
    final yaml = m != null ? m.group(1)! : '';
    return nc.DatabaseSchema.fromFrontmatter(yaml);
  }

  Future<List<nc.DatabaseRow>> readDatabaseRows(String name) async {
    final files = await _listFiles('Databases/$name');
    final rows = <nc.DatabaseRow>[];
    for (final fname in files) {
      if (fname == '_schema.md' || !fname.endsWith('.md')) continue;
      final note = await readNote('Databases/$name/$fname');
      rows.add(nc.DatabaseRow.fromNote(note));
    }
    rows.sort((a, b) => a.path.compareTo(b.path));
    return rows;
  }

  Future<void> addDatabaseRow(
    String name,
    String titleColumn,
    String title,
  ) async {
    final ts = DateTime.now().millisecondsSinceEpoch;
    final path = 'Databases/$name/row-$ts.md';
    await writeNote(nc.Note(path: path, properties: {titleColumn: title}, body: ''));
  }

  Future<void> setRowValue(
    String name,
    String rowPath,
    String colName,
    dynamic value,
  ) async {
    final note = await readNote(rowPath);
    final props = {...note.properties, colName: value};
    await writeNote(nc.Note(path: rowPath, properties: props, body: note.body));
  }

  // ── 思维导图 ──────────────────────────────────
  Future<void> createMindmap(String name) async {
    await createNote('Mindmaps/$name.md', body: '- 中心主题\n  - 分支 1\n  - 分支 2\n');
  }

  Future<nc.Note> readMindmap(String name) => readNote('Mindmaps/$name.md');

  Future<void> writeMindmap(String name, String body) async {
    await writeNote(nc.Note(path: 'Mindmaps/$name.md', body: body));
  }

  // ── 偏好 ──────────────────────────────────────
  Future<Map<String, dynamic>> readPrefs() => _readMeta('prefs.json');

  Future<void> writePrefs(Map<String, dynamic> prefs) =>
      _writeMeta('prefs.json', prefs);

  Future<void> setTheme(ThemeMode mode) async {
    themeMode = mode;
    notifyListeners();
    final prefs = await readPrefs();
    prefs['theme'] = mode == ThemeMode.dark
        ? 'dark'
        : mode == ThemeMode.light
            ? 'light'
            : 'system';
    await writePrefs(prefs);
  }

  // ── 工具栏配置 ─────────────────────────────
  Future<Set<String>> loadHiddenToolbarKeys() async {
    final prefs = await readPrefs();
    final list =
        (prefs['toolbarHidden'] as List?)?.cast<String>() ?? const <String>[];
    return list.toSet();
  }

  Future<void> saveHiddenToolbarKeys(Set<String> keys) async {
    final prefs = await readPrefs();
    prefs['toolbarHidden'] = keys.toList();
    await writePrefs(prefs);
  }
}
