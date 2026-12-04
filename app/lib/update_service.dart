import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:notecode_core/notecode_core.dart' as nc;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// 版本更新服务（PRD 5.20）。
///
/// 抽成接口是为了 widget 测试能注入假实现：真实实现要联网、要调系统安装器。
abstract class UpdateService {
  /// 当前 App 版本（`0.5.0+1`）。
  Future<String> currentVersion();

  /// 拉 GitHub 最新 Release；没有 / 网络失败返回 null。
  Future<nc.ReleaseInfo?> fetchLatest();

  /// 下载 APK，返回本地文件路径；[onProgress] 传 0–1。
  Future<String?> download(
    nc.ReleaseInfo release, {
    void Function(double progress)? onProgress,
  });

  /// 调系统安装器；返回是否成功发起。
  Future<bool> installApk(String path);
}

/// 真实实现：GitHub API + 临时目录 + 系统安装器。
class HttpUpdateService implements UpdateService {
  HttpUpdateService({
    this.owner = 'Yunyan1024',
    this.repo = 'NoteCode',
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String owner;
  final String repo;
  final http.Client _client;

  static const String _apiBase = 'https://api.github.com';

  @override
  Future<String> currentVersion() async {
    final info = await PackageInfo.fromPlatform();
    final build = info.buildNumber;
    return build.isEmpty ? info.version : '${info.version}+$build';
  }

  @override
  Future<nc.ReleaseInfo?> fetchLatest() async {
    try {
      final res = await _client.get(
        Uri.parse('$_apiBase/repos/$owner/$repo/releases/latest'),
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'NoteCode',
        },
      );
      if (res.statusCode != 200) return null;
      final json = jsonDecode(utf8.decode(res.bodyBytes));
      if (json is! Map<String, dynamic>) return null;
      return nc.parseRelease(json);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<String?> download(
    nc.ReleaseInfo release, {
    void Function(double progress)? onProgress,
  }) async {
    final url = release.apkUrl;
    if (url == null || url.isEmpty) return null;
    try {
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/notecode-${release.version}.apk';
      final file = File(path);

      final request = http.Request('GET', Uri.parse(url));
      final response = await _client.send(request);
      if (response.statusCode != 200) return null;

      final total = response.contentLength ?? 0;
      var received = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk in response.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) onProgress?.call(received / total);
        }
      } finally {
        await sink.flush();
        await sink.close();
      }
      onProgress?.call(1);
      return path;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool> installApk(String path) async {
    try {
      final result = await OpenFilex.open(path);
      return result.type == ResultType.done;
    } catch (_) {
      return false;
    }
  }
}
