/// 版本比较与 GitHub Release 解析（PRD 5.20 版本更新）。
///
/// 纯 Dart：App 只负责网络请求和界面，解析 / 比较都在这里，可直接 `dart test`。
library;

/// 语义化版本（`0.5.0+1` / `v0.5.0` 都能解析）。
class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.major, this.minor, this.patch, {this.build});

  final int major;
  final int minor;
  final int patch;

  /// `+1` 里的构建号（可空）。
  final int? build;

  /// 解析版本字符串；解析不了返回 null。
  static AppVersion? tryParse(String? text) {
    if (text == null) return null;
    var s = text.trim();
    if (s.isEmpty) return null;
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    // 去掉 -beta 之类的预发布后缀
    final dash = s.indexOf('-');
    if (dash > 0) s = s.substring(0, dash);
    int? build;
    final plus = s.indexOf('+');
    if (plus >= 0) {
      build = int.tryParse(s.substring(plus + 1));
      s = s.substring(0, plus);
    }
    final parts = s.split('.');
    if (parts.isEmpty) return null;
    final nums = <int>[];
    for (final part in parts) {
      final n = int.tryParse(part);
      if (n == null) return null;
      nums.add(n);
    }
    if (nums.isEmpty) return null;
    return AppVersion(
      nums.isNotEmpty ? nums[0] : 0,
      nums.length > 1 ? nums[1] : 0,
      nums.length > 2 ? nums[2] : 0,
      build: build,
    );
  }

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    return (build ?? 0).compareTo(other.build ?? 0);
  }

  /// 是否比 [other] 新。
  bool isNewerThan(AppVersion other) => compareTo(other) > 0;

  /// [candidate] 是否比 [current] 新（任一解析失败都算「没有更新」）。
  static bool isUpdate(String? current, String? candidate) {
    final c = tryParse(current);
    final n = tryParse(candidate);
    if (c == null || n == null) return false;
    return n.isNewerThan(c);
  }

  @override
  String toString() =>
      build == null ? '$major.$minor.$patch' : '$major.$minor.$patch+$build';

  @override
  bool operator ==(Object other) =>
      other is AppVersion && compareTo(other) == 0;

  @override
  int get hashCode => Object.hash(major, minor, patch, build);
}

/// 一条 Release 信息。
class ReleaseInfo {
  const ReleaseInfo({
    required this.tag,
    required this.version,
    this.notes = '',
    this.apkUrl,
    this.publishedAt,
  });

  /// 原始 tag（`v0.5.0`）。
  final String tag;

  /// 解析出的版本号。
  final String version;

  /// 更新日志（Markdown）。
  final String notes;

  /// APK 下载地址（找不到 apk 资产时为 null）。
  final String? apkUrl;

  final DateTime? publishedAt;

  bool get hasApk => apkUrl != null && apkUrl!.isNotEmpty;
}

/// 从 GitHub `releases/latest` 的 JSON 解析 Release；缺 tag 返回 null。
ReleaseInfo? parseRelease(Map<String, dynamic> json) {
  final tag = json['tag_name'] as String? ?? '';
  if (tag.trim().isEmpty) return null;

  String? apkUrl;
  final assets = json['assets'];
  if (assets is List) {
    for (final a in assets) {
      if (a is! Map) continue;
      final name = (a['name'] as String? ?? '').toLowerCase();
      final url = a['browser_download_url'] as String?;
      if (url == null || url.isEmpty) continue;
      if (name.endsWith('.apk')) {
        apkUrl = url;
        break;
      }
    }
  }

  final version = AppVersion.tryParse(tag);
  return ReleaseInfo(
    tag: tag,
    version: version?.toString() ?? tag,
    notes: json['body'] as String? ?? '',
    apkUrl: apkUrl,
    publishedAt: json['published_at'] is String
        ? DateTime.tryParse(json['published_at'] as String)
        : null,
  );
}
