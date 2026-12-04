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
  final Set<String> _memoryAttachments = {}; // 内存模式的附件相对路径
  final Map<String, int> _memoryAttachmentSizes = {}; // 内存模式附件字节数

  // 自定义存储根目录（缓存 / inMemory 持久化）
  String? _customRoot;

  nc.Workspace get ws => _ws!;

  String get _rootPath => inMemory ? '/mem' : _ws!.rootPath;

  /// 初始化：定位可写目录并建好工作区骨架。
  Future<void> init() async {
    if (inMemory) {
      _ws = nc.Workspace('/mem');
    } else if (rootOverride != null) {
      // 测试用：直接用指定目录，绕开 path_provider。
      _ws = nc.Workspace(rootOverride!);
      await _ws!.ensureDirs();
      await _ws!.migrateNotesToRoot();
    } else {
      final Directory? ext = await getExternalStorageDirectory();
      final base = ext ?? await getApplicationDocumentsDirectory();
      final saved = await loadCustomRoot();
      final root = saved ?? '${base.path}/NoteCode';
      _ws = nc.Workspace(root);
      await _ws!.ensureDirs();
      // v1.4：旧工作区的 Notes/ 内容迁到根目录（已迁移过则为空操作）
      await _ws!.migrateNotesToRoot();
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
    return Future.value(_memTree(''));
  }

  /// 内存模式：按路径重建文件夹树（v1.4：测试需要真实的目录层级）。
  List<nc.WorkspaceEntry> _memTree(String dirRel) {
    final prefix = dirRel.isEmpty ? '' : '$dirRel/';
    final dirs = <String>{};
    final files = <String>{};
    for (final key in _files.keys) {
      if (!key.startsWith(prefix)) continue;
      final rest = key.substring(prefix.length);
      final slash = rest.indexOf('/');
      if (slash < 0) {
        files.add(rest);
      } else {
        dirs.add(rest.substring(0, slash));
      }
    }
    final entries = <nc.WorkspaceEntry>[];
    for (final d in dirs) {
      final rel = dirRel.isEmpty ? d : '$dirRel/$d';
      entries.add(
        nc.WorkspaceEntry(
          name: d,
          type: nc.EntryType.folder,
          relativePath: rel,
          children: _memTree(rel),
        ),
      );
    }
    for (final f in files) {
      entries.add(
        nc.WorkspaceEntry(
          name: f,
          type: _entryTypeForName(f),
          relativePath: dirRel.isEmpty ? f : '$dirRel/$f',
        ),
      );
    }
    return entries;
  }

  nc.EntryType _entryTypeForName(String name) {
    if (name.endsWith('.md')) return nc.EntryType.note;
    return nc.EntryType.file;
  }

  Future<nc.Note> readNote(String path) async {
    final content = await _readFile(path);
    return nc.Note.parse(path, content ?? '');
  }

  Future<void> writeNote(nc.Note note) =>
      _writeFile(note.path, note.toMarkdown());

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

  // ── 首页顺序 / 重命名 / 复制（v1.4） ─────────────
  /// 读取首页条目顺序；损坏或无记录时返回空。
  Future<List<String>> readRootOrder() async {
    if (inMemory) {
      final t = _meta['order.json'];
      if (t == null || t.trim().isEmpty) return const [];
      try {
        final m = jsonDecode(t) as Map<String, dynamic>;
        final list = m['order'];
        if (list is! List) return const [];
        return list.whereType<String>().toList();
      } catch (_) {
        return const [];
      }
    }
    return _ws!.readRootOrder();
  }

  /// 保存首页条目顺序。
  Future<void> writeRootOrder(List<String> order) => _writeMeta('order.json', {
    'order': order,
  });

  String _joinRel(String parent, String child) =>
      parent.isEmpty ? child : '$parent/$child';

  bool _memExists(String rel) =>
      _files.containsKey(rel) || _files.keys.any((k) => k.startsWith('$rel/'));

  /// 重命名条目；重名自动加序号，返回新路径。
  Future<String> renameEntry(String rel, String newName) async {
    if (!inMemory) return _ws!.renameEntry(rel, newName);

    final trimmed = newName.trim();
    if (trimmed.isEmpty) throw ArgumentError('名称不能为空');
    final isFile = _files.containsKey(rel);
    final slash = rel.lastIndexOf('/');
    final parent = slash < 0 ? '' : rel.substring(0, slash);
    final ext = isFile && rel.endsWith('.md') ? '.md' : '';
    final base = ext.isEmpty
        ? trimmed
        : trimmed.replaceAll(RegExp(r'\.md$'), '');

    var candidate = '$base$ext';
    var i = 2;
    while (_memExists(_joinRel(parent, candidate))) {
      candidate = '$base ($i)$ext';
      i++;
    }
    final newRel = _joinRel(parent, candidate);
    if (newRel == rel) return rel;

    if (isFile) {
      final content = _files.remove(rel)!;
      _files[newRel] = content;
    } else {
      for (final key in _files.keys.where((k) => k.startsWith('$rel/')).toList()) {
        final content = _files.remove(key)!;
        _files['$newRel/${key.substring(rel.length + 1)}'] = content;
      }
    }
    return newRel;
  }

  /// 复制条目（文件夹递归），复制件叫「名字 (副本)」，返回新路径。
  Future<String> copyEntry(String rel) async {
    if (!inMemory) return _ws!.copyEntry(rel);

    final isFile = _files.containsKey(rel);
    final slash = rel.lastIndexOf('/');
    final parent = slash < 0 ? '' : rel.substring(0, slash);
    final name = slash < 0 ? rel : rel.substring(slash + 1);
    final dot = name.lastIndexOf('.');
    final ext = isFile && dot > 0 ? name.substring(dot) : '';
    final base = ext.isEmpty ? name : name.substring(0, name.length - ext.length);

    var candidate = '$base (副本)$ext';
    var i = 2;
    while (_memExists(_joinRel(parent, candidate))) {
      candidate = '$base (副本 $i)$ext';
      i++;
    }
    final newRel = _joinRel(parent, candidate);
    if (isFile) {
      _files[newRel] = _files[rel]!;
    } else {
      for (final key in _files.keys
          .where((k) => k.startsWith('$rel/'))
          .toList()) {
        _files['$newRel/${key.substring(rel.length + 1)}'] = _files[key]!;
      }
    }
    return newRel;
  }

  // ── 存储位置 ──────────────────────────────────
  /// 读取已保存的自定义存储根（固定存到 App 私有目录，避免根目录变更后丢失）。
  Future<String?> loadCustomRoot() async {
    if (inMemory) return _customRoot;
    final dir =
        await getExternalStorageDirectory() ??
        await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/.notecode_root');
    if (!await f.exists()) return null;
    final t = (await f.readAsString()).trim();
    return t.isEmpty ? null : t;
  }

  /// 保存自定义存储根到 App 私有目录。
  Future<void> saveCustomRoot(String root) async {
    if (inMemory) {
      _customRoot = root;
      return;
    }
    final dir =
        await getExternalStorageDirectory() ??
        await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/.notecode_root');
    await f.writeAsString(root);
  }

  /// 把工作区切换到新的根目录（建好骨架并探测可写性；不可写抛异常）。
  Future<void> relocateWorkspace(String newRoot) async {
    if (inMemory) {
      _ws = nc.Workspace(newRoot);
      _customRoot = newRoot;
      cardIndex = await readCardIndex();
      cardService = nc.CardService(index: cardIndex);
      notifyListeners();
      return;
    }
    await Directory(newRoot).create(recursive: true);
    _ws = nc.Workspace(newRoot);
    await _ws!.ensureDirs();
    // 可写性探针：写不进说明没开「所有文件访问」权限
    final probe = File('$newRoot/.notecode/.probe');
    await probe.parent.create(recursive: true);
    await probe.writeAsString('ok');
    await probe.delete();
    _ws = nc.Workspace(newRoot);
    cardIndex = await readCardIndex();
    cardService = nc.CardService(index: cardIndex);
    await saveCustomRoot(newRoot);
    notifyListeners();
  }

  /// 列出目录下的子目录绝对路径（供文件夹选择器浏览）。
  Future<List<String>> listDirectories(String path) async {
    if (inMemory) return const [];
    final dir = Directory(path);
    if (!await dir.exists()) return const [];
    final out = <String>[];
    await for (final e in dir.list()) {
      if (e is Directory) {
        final name = e.path.split('/').last;
        if (name.startsWith('.')) continue; // 隐藏目录不展示
        out.add(e.path);
      }
    }
    out.sort();
    return out;
  }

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

  /// 从图片遮挡框生成遮挡卡。返回卡数。
  int addOcclusionCards({
    required String imageUrl,
    required String deck,
    required String source,
    required List<nc.Occlusion> boxes,
  }) {
    var n = 0;
    for (final box in boxes) {
      cardService!.createCard(
        type: nc.CardType.occlusion,
        deck: deck,
        source: source,
        image: imageUrl,
        occlusion: box,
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
    final schema = nc.DatabaseSchema(
      name: name,
      columns: [
        const nc.Column(name: '名称', type: nc.ColumnType.title),
        const nc.Column(
          name: '状态',
          type: nc.ColumnType.select,
          options: ['未开始', '进行中', '完成'],
        ),
      ],
    );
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
    await writeNote(
      nc.Note(path: path, properties: {titleColumn: title}, body: ''),
    );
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

  /// 读取导图侧车 JSON（节点坐标/颜色/形状）。不存在返回 null。
  Future<Map<String, dynamic>?> readMindmapSidecar(String name) async {
    if (inMemory) {
      final t = _meta['mindmaps/$name.json'];
      if (t == null || t.trim().isEmpty) return null;
      return jsonDecode(t) as Map<String, dynamic>;
    }
    final m = await _ws!.readMetaJson('mindmaps/$name.json');
    return m.isEmpty ? null : m;
  }

  /// 写导图侧车 JSON（节点坐标/颜色/形状）。
  Future<void> writeMindmapSidecar(String name, Map<String, dynamic> data) =>
      _writeMeta('mindmaps/$name.json', data);

  // ── 附件 / 媒体 ────────────────────────────────
  /// 把本地文件复制进工作区附件目录，返回相对路径（`Attachments/xxx`）。
  ///
  /// 失败返回 null（例如没有读写权限）。
  Future<String?> attachMedia(String srcPath, {String? name}) async {
    final fileName = name ?? srcPath.split('/').last;
    if (inMemory) {
      final rel = 'Attachments/$fileName';
      _memoryAttachments.add(rel);
      return rel;
    }
    try {
      return await _ws!.copyAttachment(File(srcPath), name: name);
    } catch (_) {
      return null;
    }
  }

  /// 直接写入附件（字节），返回相对路径。失败返回 null。
  Future<String?> writeAttachment(List<int> bytes, String name) async {
    if (inMemory) {
      final rel = 'Attachments/$name';
      _memoryAttachments.add(rel);
      _memoryAttachmentSizes[rel] = bytes.length;
      return rel;
    }
    try {
      return await _ws!.writeAttachment(bytes, name);
    } catch (_) {
      return null;
    }
  }

  /// 附件相对路径 → 绝对路径（供 Image.file / 视频播放器打开）。
  String absPathFor(String rel) {
    if (inMemory) return rel;
    return _ws!.attachmentAbsPath(rel);
  }

  /// 列出全部附件（相对路径）。
  Future<List<String>> listAttachments() async {
    if (inMemory) {
      // 内存模式没有真实磁盘：附件单独记在 _memoryAttachments 里
      // （_files 是文档虚拟文件系统，不含附件）。
      return _memoryAttachments.toList()..sort();
    }
    return _ws!.listAttachments();
  }

  /// 删除附件；返回是否真的删掉。
  Future<bool> deleteAttachment(String rel) async {
    if (inMemory) {
      _memoryAttachmentSizes.remove(rel);
      return _memoryAttachments.remove(rel);
    }
    return _ws!.deleteAttachment(rel);
  }

  /// 附件统计：大小 + 被哪些笔记引用（PRD 5.19）。
  Future<List<nc.AttachmentStat>> scanAttachments() async {
    if (inMemory) {
      return nc.scanAttachments(
        attachments: _memoryAttachments,
        noteBodies: Map<String, String>.from(_files),
        sizeOf: (rel) => _memoryAttachmentSizes[rel] ?? 0,
      );
    }
    return _ws!.scanAttachments();
  }

  /// 压缩图片附件（重新编码）；返回是否真的变小。
  Future<bool> compressAttachment(String rel) async {
    if (inMemory) return false; // 内存模式没有真实图片可压缩
    return _ws!.compressAttachment(rel);
  }

  // ── 媒体排版索引（media.json 侧车）──────────────
  /// 读侧车索引（宽度比例 / Live 配对）。
  Future<nc.MediaIndex> readMediaIndex() async {
    if (inMemory) {
      final t = _meta['media.json'];
      if (t == null || t.trim().isEmpty) return nc.MediaIndex();
      return nc.MediaIndex.decode(t);
    }
    return _ws!.readMediaIndex();
  }

  /// 写侧车索引。
  Future<void> writeMediaIndex(nc.MediaIndex index) async {
    if (inMemory) {
      _meta['media.json'] = index.encode();
      return;
    }
    await _ws!.writeMediaIndex(index);
  }

  /// 读视频书签索引（bookmarks.json 侧车）。
  Future<nc.BookmarkIndex> readBookmarkIndex() async {
    if (inMemory) {
      final t = _meta['bookmarks.json'];
      if (t == null || t.trim().isEmpty) return nc.BookmarkIndex();
      return nc.BookmarkIndex.decode(t);
    }
    return _ws!.readBookmarkIndex();
  }

  /// 写视频书签索引。
  Future<void> writeBookmarkIndex(nc.BookmarkIndex index) async {
    if (inMemory) {
      _meta['bookmarks.json'] = index.encode();
      return;
    }
    await _ws!.writeBookmarkIndex(index);
  }

  /// 列出工作区里所有笔记相对路径（排除导图与表格 schema）。
  Future<List<String>> listNotePaths() async {
    List<String> all;
    if (inMemory) {
      all = _files.keys.where((k) => k.endsWith('.md')).toList();
    } else {
      final out = <String>[];
      Future<void> walk(List<nc.WorkspaceEntry> entries) async {
        for (final e in entries) {
          if (e.isFolder) {
            await walk(e.children);
          } else if (e.type == nc.EntryType.note) {
            out.add(e.relativePath);
          }
        }
      }

      await walk(await _ws!.listTree());
      all = out;
    }
    final filtered =
        all
            .where(
              (p) =>
                  !p.startsWith('Mindmaps/') &&
                  !p.startsWith('Databases/') &&
                  !p.endsWith('_schema.md'),
            )
            .toList()
          ..sort();
    return filtered;
  }

  // ── 偏好 ──────────────────────────────────────
  // 返回可变副本：调用方（setTheme / 工具栏 / 更新记录）会就地改后再写回。
  Future<Map<String, dynamic>> readPrefs() async =>
      Map<String, dynamic>.from(await _readMeta('prefs.json'));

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
