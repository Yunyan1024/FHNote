/// 媒体侧车索引（`.notecode/media.json`）。
///
/// 记录「媒体相对路径 → 排版信息」，避免把宽度等排版细节写进 Markdown 正文
/// （见 DEVELOPMENT_PLAN 决策 D1）。第一版记录：
/// - 宽度比例 `widths`：url → 0.1–1.0
/// - Live 图配对 `liveVideos`：图片 url → 配对视频 url
library;

import 'dart:convert';

/// 媒体排版索引。
class MediaIndex {
  MediaIndex({
    Map<String, double>? widths,
    Map<String, String>? liveVideos,
  })  : widths = widths ?? {},
        liveVideos = liveVideos ?? {};

  /// 最小 / 最大宽度比例。
  static const double minWidth = 0.1;
  static const double maxWidth = 1.0;

  /// url → 宽度比例。
  final Map<String, double> widths;

  /// 图片 url → Live 配对视频 url。
  final Map<String, String> liveVideos;

  /// 取宽度比例；未设置时返回 [fallback]。
  double widthOf(String url, {double fallback = maxWidth}) =>
      widths[url] ?? fallback;

  /// 设置宽度比例（自动夹到 0.1–1.0）。
  void setWidth(String url, double factor) {
    widths[url] = factor.isNaN ? maxWidth : factor.clamp(minWidth, maxWidth);
  }

  /// 取 Live 配对视频；没有返回 null。
  String? liveVideoOf(String url) => liveVideos[url];

  /// 记录 Live 配对。
  void setLiveVideo(String imageUrl, String videoUrl) {
    liveVideos[imageUrl] = videoUrl;
  }

  /// 删除某个媒体的一切记录。
  void remove(String url) {
    widths.remove(url);
    liveVideos.remove(url);
  }

  /// 媒体是否在索引里有记录。
  bool contains(String url) =>
      widths.containsKey(url) || liveVideos.containsKey(url);

  /// 转 JSON。
  Map<String, dynamic> toJson() => {
        'widths': {
          for (final e in widths.entries) e.key: e.value,
        },
        'liveVideos': {
          for (final e in liveVideos.entries) e.key: e.value,
        },
      };

  /// 从 JSON 构造（缺字段 / 类型不对都容忍）。
  factory MediaIndex.fromJson(Map<String, dynamic> json) {
    final widths = <String, double>{};
    final rawWidths = json['widths'];
    if (rawWidths is Map) {
      rawWidths.forEach((k, v) {
        final d = v is num ? v.toDouble() : double.tryParse('$v');
        if (d != null && k is String && k.isNotEmpty) {
          widths[k] = d.isNaN ? maxWidth : d.clamp(minWidth, maxWidth);
        }
      });
    }

    final liveVideos = <String, String>{};
    final rawLive = json['liveVideos'];
    if (rawLive is Map) {
      rawLive.forEach((k, v) {
        if (k is String && v is String && k.isNotEmpty && v.isNotEmpty) {
          liveVideos[k] = v;
        }
      });
    }

    return MediaIndex(widths: widths, liveVideos: liveVideos);
  }

  /// 从 JSON 文本解析；空 / 坏数据返回空索引。
  static MediaIndex decode(String text) {
    if (text.trim().isEmpty) return MediaIndex();
    try {
      final raw = jsonDecode(text);
      if (raw is Map<String, dynamic>) return MediaIndex.fromJson(raw);
      return MediaIndex();
    } catch (_) {
      return MediaIndex();
    }
  }

  /// 序列化为 JSON 文本。
  String encode() => jsonEncode(toJson());
}
