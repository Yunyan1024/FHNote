import 'dart:convert';
import 'dart:io';

import 'package:notecode_core/src/sync/backup.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// 内存版云存储，用于测试。
class MemoryStorage implements CloudStorage {
  final Map<String, List<int>> store = {};

  @override
  Future<void> put(String key, List<int> bytes) async {
    store[key] = List.from(bytes);
  }

  @override
  Future<List<int>?> get(String key) async => store[key];

  @override
  Future<void> delete(String key) async {
    store.remove(key);
  }

  @override
  Future<List<String>> list(String prefix) async {
    return store.keys.where((k) => k.startsWith(prefix)).toList();
  }
}

void main() {
  late Directory tmpDir;
  late MemoryStorage storage;
  late BackupManager manager;

  setUp(() async {
    tmpDir = await Directory.systemTemp.createTemp('notecode_backup_');
    storage = MemoryStorage();
    manager = BackupManager(workspace: tmpDir.path, storage: storage);
  });

  tearDown(() async {
    if (await tmpDir.exists()) {
      await tmpDir.delete(recursive: true);
    }
  });

  Future<void> writeFile(String rel, String content) async {
    final f = File(p.join(tmpDir.path, rel));
    await f.parent.create(recursive: true);
    await f.writeAsString(content);
  }

  group('sha256 指纹', () {
    test('确定性：相同内容相同哈希', () {
      final a = BackupManager.sha256(utf8.encode('hello'));
      final b = BackupManager.sha256(utf8.encode('hello'));
      expect(a, b);
      expect(a, isNotEmpty);
    });

    test('不同内容不同哈希', () {
      final a = BackupManager.sha256(utf8.encode('hello'));
      final b = BackupManager.sha256(utf8.encode('world'));
      expect(a, isNot(b));
    });

    test('空内容哈希稳定', () {
      expect(BackupManager.sha256(const []), BackupManager.sha256(const []));
    });
  });

  group('buildManifest', () {
    test('遍历工作区文件，忽略 .notecode 与隐藏文件', () async {
      await writeFile('Notes/a.md', 'content A');
      await writeFile('Notes/b.md', 'content B');
      await writeFile('.hidden.md', 'hidden');
      await writeFile('.notecode/config.json', '{}');

      final manifest = await manager.buildManifest();
      final paths = manifest.entries.map((e) => e.path).toSet();
      expect(paths, containsAll(['Notes/a.md', 'Notes/b.md']));
      expect(paths.contains('.hidden.md'), false);
      expect(paths.contains('.notecode/config.json'), false);
    });

    test('条目按路径排序', () async {
      await writeFile('b.md', 'b');
      await writeFile('a.md', 'a');
      final manifest = await manager.buildManifest();
      expect(manifest.entries.first.path, 'a.md');
      expect(manifest.entries.last.path, 'b.md');
    });

    test('记录大小与哈希', () async {
      await writeFile('a.md', 'hello');
      final manifest = await manager.buildManifest();
      final entry = manifest.entryFor('a.md');
      expect(entry, isNotNull);
      expect(entry!.size, 5);
      expect(entry.sha256, BackupManager.sha256(utf8.encode('hello')));
    });
  });

  group('backup + restore', () {
    test('完整备份上传所有文件与清单', () async {
      await writeFile('Notes/a.md', 'content A');
      await writeFile('Notes/b.md', 'content B');

      final manifest = await manager.backup();
      expect(manifest.entries.length, 2);
      // 远端有清单 + 2 个文件
      expect(storage.store.containsKey('manifest.json'), true);
      expect(storage.store.containsKey('files/Notes/a.md'), true);
      expect(storage.store.containsKey('files/Notes/b.md'), true);
    });

    test('恢复：下载回文件并校验', () async {
      await writeFile('Notes/a.md', 'content A');
      await writeFile('Notes/b.md', 'content B');
      await manager.backup();

      // 清空本地
      await tmpDir.delete(recursive: true);
      await Directory(tmpDir.path).create();

      final count = await manager.restore();
      expect(count, 2);
      expect(File(p.join(tmpDir.path, 'Notes/a.md')).readAsStringSync(),
          'content A');
      expect(File(p.join(tmpDir.path, 'Notes/b.md')).readAsStringSync(),
          'content B');
    });

    test('恢复时清单缺失抛错', () async {
      expect(() => manager.restore(), throwsStateError);
    });

    test('恢复时文件缺失抛错', () async {
      await writeFile('Notes/a.md', 'x');
      await manager.backup();
      // 人为删除一个远端文件
      storage.store.remove('files/Notes/a.md');
      expect(() => manager.restore(), throwsStateError);
    });
  });

  group('diff 增量', () {
    test('首次备份：全部需上传，无需删除', () async {
      await writeFile('a.md', 'a');
      await writeFile('b.md', 'b');
      final localManifest = await manager.buildManifest();
      final remote = BackupManifest(
        version: 1,
        createdAt: DateTime.now(),
        entries: const [],
      );
      final d = await manager.diff(remote);
      expect(d.toUpload, containsAll(['a.md', 'b.md']));
      expect(d.toDelete, isEmpty);
      expect(localManifest.entries.length, 2);
    });

    test('内容未变：无需上传', () async {
      await writeFile('a.md', 'unchanged');
      final localManifest = await manager.buildManifest();
      final d = await manager.diff(localManifest);
      expect(d.toUpload, isEmpty);
      expect(d.toDelete, isEmpty);
    });

    test('修改文件：需上传该文件', () async {
      await writeFile('a.md', 'old');
      final oldManifest = await manager.buildManifest();
      // 修改内容
      await writeFile('a.md', 'new content');
      final d = await manager.diff(oldManifest);
      expect(d.toUpload, ['a.md']);
    });

    test('删除文件：需删除远端对应文件', () async {
      await writeFile('a.md', 'a');
      await writeFile('b.md', 'b');
      final oldManifest = await manager.buildManifest();
      // 删除 b.md
      await File(p.join(tmpDir.path, 'b.md')).delete();
      final d = await manager.diff(oldManifest);
      expect(d.toUpload, isEmpty);
      expect(d.toDelete, ['b.md']);
    });
  });

  group('verifyLocal', () {
    test('一致时返回空', () async {
      await writeFile('a.md', 'x');
      final manifest = await manager.buildManifest();
      final mismatches = await manager.verifyLocal(manifest);
      expect(mismatches, isEmpty);
    });

    test('文件被修改时返回不一致', () async {
      await writeFile('a.md', 'original');
      final manifest = await manager.buildManifest();
      await writeFile('a.md', 'changed');
      final mismatches = await manager.verifyLocal(manifest);
      expect(mismatches, ['a.md']);
    });
  });
}
