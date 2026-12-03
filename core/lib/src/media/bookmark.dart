/// 视频书签。
///
/// 一个视频可以打多个书签（时间点 + 名字），存在 `.notecode/bookmarks.json`
/// 侧车里（url → 书签列表），不污染 Markdown。
library;

import 'dart:convert';

/// 单个书签。
class VideoBookmark {
  const VideoBookmark({required this.time, required this.name});

  /// 时间点。
  final Duration time;

  /// 书签名字（用户可改）。
  final String name;

  Map<String, dynamic> toJson() => {
        'timeMs': time.inMilliseconds,
        'name': name,
      };

  factory VideoBookmark.fromJson(Map<String, dynamic> json) {
    final ms = json['timeMs'];
    final t = ms is num ? ms.toInt() : 0;
    return VideoBookmark(
      time: Duration(milliseconds: t < 0 ? 0 : t),
      name: (json['name'] as String?) ?? '',
    );
  }

  VideoBookmark copyWith({Duration? time, String? name}) =>
      VideoBookmark(time: time ?? this.time, name: name ?? this.name);

  /// `1:23` 形式的时间文本。
  String get label {
    final total = time.inSeconds;
    final m = total ~/ 60;
    final s = total % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  bool operator ==(Object other) =>
      other is VideoBookmark && other.time == time && other.name == name;

  @override
  int get hashCode => Object.hash(time, name);
}

/// 书签索引：视频 url → 书签列表。
class BookmarkIndex {
  BookmarkIndex({Map<String, List<VideoBookmark>>? byUrl})
      : byUrl = byUrl ?? {};

  final Map<String, List<VideoBookmark>> byUrl;

  /// 某视频的全部书签（按时间升序）。
  List<VideoBookmark> forUrl(String url) => byUrl[url] ?? const [];

  /// 覆盖某视频的书签列表（自动按时间排序）。
  void setForUrl(String url, List<VideoBookmark> bookmarks) {
    final sorted = List<VideoBookmark>.of(bookmarks)
      ..sort((a, b) => a.time.compareTo(b.time));
    if (sorted.isEmpty) {
      byUrl.remove(url);
    } else {
      byUrl[url] = sorted;
    }
  }

  /// 追加一个书签；同一时间点只保留一个。
  void add(String url, VideoBookmark bookmark) {
    final list = List<VideoBookmark>.of(forUrl(url));
    list.removeWhere((b) => b.time == bookmark.time);
    list.add(bookmark);
    setForUrl(url, list);
  }

  /// 删除某视频第 [index] 个书签。
  void removeAt(String url, int index) {
    final list = List<VideoBookmark>.of(forUrl(url));
    if (index < 0 || index >= list.length) return;
    list.removeAt(index);
    setForUrl(url, list);
  }

  /// 重命名第 [index] 个书签。
  void rename(String url, int index, String name) {
    final list = List<VideoBookmark>.of(forUrl(url));
    if (index < 0 || index >= list.length) return;
    list[index] = list[index].copyWith(name: name);
    setForUrl(url, list);
  }

  /// 删除某视频的全部书签。
  void removeUrl(String url) => byUrl.remove(url);

  Map<String, dynamic> toJson() => {
        for (final e in byUrl.entries)
          e.key: [for (final b in e.value) b.toJson()],
      };

  factory BookmarkIndex.fromJson(Map<String, dynamic> json) {
    final out = <String, List<VideoBookmark>>{};
    json.forEach((url, raw) {
      if (url.isEmpty || raw is! List) return;
      final list = <VideoBookmark>[];
      for (final item in raw) {
        if (item is Map) {
          final b = VideoBookmark.fromJson(item.cast<String, dynamic>());
          if (!list.any((x) => x.time == b.time)) list.add(b);
        }
      }
      if (list.isNotEmpty) {
        out[url] = list..sort((a, b) => a.time.compareTo(b.time));
      }
    });
    return BookmarkIndex(byUrl: out);
  }

  /// 从 JSON 文本解析；空 / 坏数据返回空索引。
  static BookmarkIndex decode(String text) {
    if (text.trim().isEmpty) return BookmarkIndex();
    try {
      final raw = jsonDecode(text);
      if (raw is Map<String, dynamic>) return BookmarkIndex.fromJson(raw);
      return BookmarkIndex();
    } catch (_) {
      return BookmarkIndex();
    }
  }

  String encode() => jsonEncode(toJson());
}
