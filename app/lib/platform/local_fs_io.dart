/// `dart:io` 实现（手机 / 桌面）。
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

/// 把一段字节流写进文件的最小接口（下载 APK 用）。
abstract class ByteSinkWriter {
  void add(List<int> chunk);

  Future<void> close();
}

bool fileExistsSync(String path) => File(path).existsSync();

Future<Uint8List> readBytes(String path) => File(path).readAsBytes();

Future<String?> readText(String path) async {
  final f = File(path);
  if (!await f.exists()) return null;
  return f.readAsString();
}

Future<void> writeText(String path, String text) async {
  final f = File(path);
  await f.parent.create(recursive: true);
  await f.writeAsString(text);
}

Future<void> createDir(String path) => Directory(path).create(recursive: true);

/// 目录下的文件名（不含子目录）。
Future<List<String>> listFileNames(String dir) async {
  final d = Directory(dir);
  if (!await d.exists()) return const [];
  final out = <String>[];
  await for (final e in d.list()) {
    if (e is File) out.add(e.path.split('/').last);
  }
  return out;
}

/// 目录下的子目录绝对路径（跳过隐藏目录）。
Future<List<String>> listDirPaths(String dir) async {
  final d = Directory(dir);
  if (!await d.exists()) return const [];
  final out = <String>[];
  await for (final e in d.list()) {
    if (e is Directory) {
      final name = e.path.split('/').last;
      if (name.startsWith('.')) continue;
      out.add(e.path);
    }
  }
  out.sort();
  return out;
}

Future<void> deleteFile(String path) async {
  final f = File(path);
  if (await f.exists()) await f.delete();
}

/// 可写性探针：写一个小文件再删掉，失败即抛异常。
Future<void> probeWritable(String path) async {
  await writeText(path, 'ok');
  await deleteFile(path);
}

ByteSinkWriter openByteSink(String path) => _IoByteSink(path);

class _IoByteSink implements ByteSinkWriter {
  _IoByteSink(this.path);

  final String path;
  IOSink? _sink;

  @override
  void add(List<int> chunk) {
    final s = _sink ??= File(path).openWrite();
    s.add(chunk);
  }

  @override
  Future<void> close() async {
    final s = _sink;
    if (s == null) {
      await File(path).create(recursive: true);
      return;
    }
    await s.flush();
    await s.close();
  }
}

Widget localImage(
  String path, {
  Key? key,
  BoxFit? fit,
  double? width,
  double? height,
  ImageErrorWidgetBuilder? errorBuilder,
  ImageFrameBuilder? frameBuilder,
}) => Image.file(
  File(path),
  key: key,
  fit: fit,
  width: width,
  height: height,
  errorBuilder: errorBuilder,
  frameBuilder: frameBuilder,
);

ImageProvider localImageProvider(String path) => FileImage(File(path));
