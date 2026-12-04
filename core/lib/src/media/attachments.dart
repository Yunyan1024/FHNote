/// 附件统计与图片压缩（PRD 5.19）。
///
/// 纯 Dart 实现，不依赖 Flutter：App 只负责画界面，扫描 / 引用匹配 / 压缩都在这里，
/// 因此可以用 `dart test` 直接验证。
library;

import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

/// 一条附件的统计信息。
class AttachmentStat {
  const AttachmentStat({
    required this.rel,
    required this.size,
    this.referencedBy = const [],
  });

  /// 相对路径（`Attachments/a.png`）。
  final String rel;

  /// 字节数。
  final int size;

  /// 引用它的笔记相对路径列表（空 = 没人引用）。
  final List<String> referencedBy;

  /// 文件名（不含目录）。
  String get name => p.basename(rel);

  /// 是否无引用。
  bool get orphan => referencedBy.isEmpty;

  /// 被几篇笔记引用。
  int get referenceCount => referencedBy.length;
}

/// 扫描附件：把「附件列表 + 每篇笔记正文 + 大小函数」拼成统计。
///
/// 引用判定用「正文里出现该相对路径」：第一版够用，且不会误判
/// （路径里带 `Attachments/` 前缀，正文出现即代表插入了这张图）。
List<AttachmentStat> scanAttachments({
  required Iterable<String> attachments,
  required Map<String, String> noteBodies,
  int Function(String rel)? sizeOf,
}) {
  final out = <AttachmentStat>[];
  for (final rel in attachments) {
    final refs = <String>[];
    for (final entry in noteBodies.entries) {
      if (entry.value.contains(rel)) refs.add(entry.key);
    }
    refs.sort();
    out.add(AttachmentStat(
      rel: rel,
      size: sizeOf?.call(rel) ?? 0,
      referencedBy: refs,
    ));
  }
  out.sort((a, b) => a.rel.toLowerCase().compareTo(b.rel.toLowerCase()));
  return out;
}

/// 无引用的附件。
List<AttachmentStat> orphanAttachments(Iterable<AttachmentStat> stats) =>
    [for (final s in stats) if (s.orphan) s];

/// 附件总占用（字节）。
int totalAttachmentSize(Iterable<AttachmentStat> stats) {
  var total = 0;
  for (final s in stats) {
    total += s.size;
  }
  return total;
}

/// 体积文案：`820 B` / `12.4 KB` / `3.1 MB`。
String formatBytes(int bytes) {
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
  final mb = kb / 1024;
  if (mb < 1024) return '${mb.toStringAsFixed(1)} MB';
  return '${(mb / 1024).toStringAsFixed(2)} GB';
}

/// 可压缩的图片扩展名（`image` 包能解码的常见格式）。
const Set<String> compressibleImageExtensions = {
  '.jpg',
  '.jpeg',
  '.png',
  '.webp',
  '.bmp',
};

/// 该附件是否是可压缩的图片。
bool isCompressibleImage(String rel) =>
    compressibleImageExtensions.contains(p.extension(rel).toLowerCase());

/// 把图片重新编码成更小的 JPEG（等比缩到 [maxSide] 以内）。
///
/// 返回压缩后的字节；解码失败或没变小返回 null（调用方保持原文件）。
Uint8List? compressImageBytes(
  List<int> bytes, {
  int quality = 75,
  int maxSide = 2048,
}) {
  if (bytes.isEmpty) return null;
  if (quality < 1 || quality > 100) return null;
  img.Image? decoded;
  try {
    decoded = img.decodeImage(Uint8List.fromList(bytes));
  } catch (_) {
    return null;
  }
  if (decoded == null) return null;

  var image = decoded;
  final longest =
      image.width > image.height ? image.width : image.height;
  if (maxSide > 0 && longest > maxSide) {
    final scale = maxSide / longest;
    image = img.copyResize(
      image,
      width: (image.width * scale).round(),
      height: (image.height * scale).round(),
      interpolation: img.Interpolation.average,
    );
  }

  Uint8List out;
  try {
    out = img.encodeJpg(image, quality: quality);
  } catch (_) {
    return null;
  }
  if (out.length >= bytes.length) return null;
  return out;
}
