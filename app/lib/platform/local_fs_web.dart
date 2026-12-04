/// 浏览器实现：没有文件系统，一律降级（F-87）。
///
/// 这些函数只为了「编译得过」存在；会调用它们的功能在网页版被隐藏，
/// 万一漏了也只会给出占位图标，不会崩。
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';

/// 把一段字节流写进文件的最小接口（浏览器版丢弃写入）。
abstract class ByteSinkWriter {
  void add(List<int> chunk);

  Future<void> close();
}

bool fileExistsSync(String path) => false;

Future<Uint8List> readBytes(String path) async => Uint8List(0);

Future<String?> readText(String path) async => null;

Future<void> writeText(String path, String text) async {}

Future<void> createDir(String path) async {}

Future<List<String>> listFileNames(String dir) async => const [];

Future<List<String>> listDirPaths(String dir) async => const [];

Future<void> deleteFile(String path) async {}

Future<void> probeWritable(String path) async {}

ByteSinkWriter openByteSink(String path) => _WebByteSink();

class _WebByteSink implements ByteSinkWriter {
  @override
  void add(List<int> chunk) {}

  @override
  Future<void> close() async {}
}

Widget localImage(
  String path, {
  Key? key,
  BoxFit? fit,
  double? width,
  double? height,
  ImageErrorWidgetBuilder? errorBuilder,
  ImageFrameBuilder? frameBuilder,
}) => _MissingImage(key: key, width: width, height: height);

ImageProvider localImageProvider(String path) => MemoryImage(_emptyBytes);

final Uint8List _emptyBytes = Uint8List(0);

class _MissingImage extends StatelessWidget {
  const _MissingImage({super.key, this.width, this.height});

  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: const Center(
      child: Icon(Icons.broken_image_outlined, color: Colors.white24, size: 32),
    ),
  );
}
