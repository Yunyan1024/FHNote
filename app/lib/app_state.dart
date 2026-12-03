import 'dart:io';

import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;
import 'package:path_provider/path_provider.dart';

/// 全局应用状态：持有工作区、卡片索引、主题偏好。
///
/// 用一个 [ChangeNotifier] 贯穿各页，避免引入第三方状态管理库。
class AppState extends ChangeNotifier {
  AppState({this.rootOverride});

  /// 测试用：覆盖工作区根目录（绕过 path_provider）。
  final String? rootOverride;

  nc.Workspace? _ws;
  nc.CardIndex cardIndex = nc.CardIndex();
  nc.CardService? cardService;

  /// 主题模式（system / dark / light）。
  ThemeMode themeMode = ThemeMode.system;

  nc.Workspace get ws => _ws!;

  /// 初始化：定位可写目录并建好工作区骨架。
  Future<void> init() async {
    final String root;
    if (rootOverride != null) {
      root = rootOverride!;
    } else {
      final Directory? ext = await getExternalStorageDirectory();
      final base = ext ?? await getApplicationDocumentsDirectory();
      root = '${base.path}/NoteCode';
    }
    _ws = nc.Workspace(root);
    await Directory(root).create(recursive: true);
    await Directory('$root/Notes').create(recursive: true);
    await Directory('$root/Databases').create(recursive: true);
    await Directory('$root/Mindmaps').create(recursive: true);

    cardIndex = await _ws!.readCardIndex();
    cardService = nc.CardService(index: cardIndex);

    final prefs = await _ws!.readMetaJson('prefs.json');
    final t = prefs['theme'] as String?;
    themeMode = t == 'dark'
        ? ThemeMode.dark
        : t == 'light'
            ? ThemeMode.light
            : ThemeMode.system;
  }

  // ── 笔记 / 文件树 ──────────────────────────────
  Future<List<nc.WorkspaceEntry>> listTree() => _ws!.listTree();

  Future<nc.Note> readNote(String path) => _ws!.readNote(path);

  Future<void> writeNote(nc.Note note) => _ws!.writeNote(note);

  Future<nc.Note> createNote(String rel, {String body = ''}) =>
      _ws!.createNote(rel, body: body);

  Future<void> deleteEntry(String rel) => _ws!.delete(rel);

  Future<void> createFolder(String rel) async {
    await Directory('${_ws!.rootPath}/$rel').create(recursive: true);
  }

  // ── 闪卡 ──────────────────────────────────────
  Future<void> persistCards() => _ws!.writeCardIndex(cardIndex);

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
    final dir = '${_ws!.rootPath}/Databases/$name';
    await Directory(dir).create(recursive: true);
    final content = '---\n${schema.toFrontmatter()}---\n';
    await File('$dir/_schema.md').writeAsString(content);
  }

  Future<nc.DatabaseSchema?> readDatabaseSchema(String name) async {
    final f = File('${_ws!.rootPath}/Databases/$name/_schema.md');
    if (!await f.exists()) return null;
    final text = await f.readAsString();
    final m = RegExp(r'^---\n([\s\S]*?)\n---').firstMatch(text);
    final yaml = m != null ? m.group(1)! : '';
    return nc.DatabaseSchema.fromFrontmatter(yaml);
  }

  Future<List<nc.DatabaseRow>> readDatabaseRows(String name) async {
    final dir = Directory('${_ws!.rootPath}/Databases/$name');
    final rows = <nc.DatabaseRow>[];
    await for (final e in dir.list()) {
      if (e is! File) continue;
      final fname = e.path.split('/').last;
      if (fname == '_schema.md' || !fname.endsWith('.md')) continue;
      final note = await _ws!.readNote('Databases/$name/$fname');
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
    await _ws!.writeNote(
      nc.Note(path: path, properties: {titleColumn: title}, body: ''),
    );
  }

  Future<void> setRowValue(
    String name,
    String rowPath,
    String colName,
    dynamic value,
  ) async {
    final note = await _ws!.readNote(rowPath);
    final props = {...note.properties, colName: value};
    await _ws!.writeNote(nc.Note(path: rowPath, properties: props, body: note.body));
  }

  // ── 思维导图 ──────────────────────────────────
  Future<void> createMindmap(String name) async {
    await _ws!.createNote('Mindmaps/$name.md', body: '- 中心主题\n  - 分支 1\n  - 分支 2\n');
  }

  Future<nc.Note> readMindmap(String name) => _ws!.readNote('Mindmaps/$name.md');

  Future<void> writeMindmap(String name, String body) async {
    await _ws!.writeNote(
      nc.Note(path: 'Mindmaps/$name.md', body: body),
    );
  }

  // ── 偏好 ──────────────────────────────────────
  Future<Map<String, dynamic>> readPrefs() => _ws!.readMetaJson('prefs.json');

  Future<void> writePrefs(Map<String, dynamic> prefs) =>
      _ws!.writeMetaJson('prefs.json', prefs);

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
