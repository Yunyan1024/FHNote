import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:notecode_core/notecode_core.dart' as nc;

/// 阿里云 OSS 配置。
class OssConfig {
  const OssConfig({
    required this.endpoint,
    required this.bucket,
    required this.region,
    required this.accessKeyId,
    required this.accessKeySecret,
  });

  /// 完整 S3 兼容 endpoint，形如
  /// `https://<bucket>.s3.<region>.aliyuncs.com`（region 如 oss-cn-hangzhou）。
  final String endpoint;
  final String bucket;
  final String region;
  final String accessKeyId;
  final String accessKeySecret;

  Map<String, dynamic> toJson() => {
        'endpoint': endpoint,
        'bucket': bucket,
        'region': region,
        'accessKeyId': accessKeyId,
        'accessKeySecret': accessKeySecret,
      };

  factory OssConfig.fromJson(Map<String, dynamic> j) => OssConfig(
        endpoint: j['endpoint'] as String? ?? '',
        bucket: j['bucket'] as String? ?? '',
        region: j['region'] as String? ?? '',
        accessKeyId: j['accessKeyId'] as String? ?? '',
        accessKeySecret: j['accessKeySecret'] as String? ?? '',
      );

  bool get isComplete =>
      endpoint.isNotEmpty &&
      region.isNotEmpty &&
      accessKeyId.isNotEmpty &&
      accessKeySecret.isNotEmpty;
}

/// 阿里云 OSS 的 S3 兼容实现，用 AWS SigV4 签名。
///
/// 满足 [nc.CloudStorage] 接口，供 [nc.BackupManager] 使用。
class OssStorage implements nc.CloudStorage {
  OssStorage(this.cfg);

  final OssConfig cfg;

  static const String _service = 's3';

  Uri _uri(String key, Map<String, String>? query) {
    final base = Uri.parse(cfg.endpoint);
    final path = key.isEmpty ? '/' : '/$key';
    return base.replace(
      path: path,
      query: query == null || query.isEmpty ? null : _queryString(query),
    );
  }

  String _queryString(Map<String, String> query) {
    final keys = query.keys.toList()..sort();
    final buf = StringBuffer();
    for (final k in keys) {
      if (buf.isNotEmpty) buf.write('&');
      buf.write(Uri.encodeQueryComponent(k));
      buf.write('=');
      buf.write(Uri.encodeQueryComponent(query[k]!));
    }
    return buf.toString();
  }

  String _canonicalQuery(Map<String, String>? query) {
    if (query == null || query.isEmpty) return '';
    final keys = query.keys.toList()..sort();
    return keys
        .map((k) =>
            '${Uri.encodeQueryComponent(k)}=${Uri.encodeQueryComponent(query[k]!)}')
        .join('&');
  }

  Future<http.Response> _request(
    String method,
    String key, {
    List<int>? body,
    Map<String, String>? query,
  }) async {
    final now = DateTime.now().toUtc();
    final amzDate = _fmtDate(now);
    final amzDateTime = _fmtDateTime(now);
    final payload = body ?? const <int>[];
    final payloadHash = _hex(sha256.convert(payload).bytes);
    final canonicalUri = key.isEmpty ? '/' : '/$key';
    final canonicalQuery = _canonicalQuery(query);
    final host = Uri.parse(cfg.endpoint).host;
    final signedHeaders = 'host;x-amz-content-sha256;x-amz-date';
    final canonicalHeaders =
        'host:$host\nx-amz-content-sha256:$payloadHash\nx-amz-date:$amzDateTime\n';
    final canonicalRequest = '$method\n$canonicalUri\n$canonicalQuery\n'
        '$canonicalHeaders\n$signedHeaders\n$payloadHash';
    final scope = '$amzDate/${cfg.region}/$_service/aws4_request';
    final stringToSign = 'AWS4-HMAC-SHA256\n$amzDateTime\n$scope\n'
        '${_hex(sha256.convert(utf8.encode(canonicalRequest)).bytes)}';
    final signingKey =
        _signingKey(cfg.accessKeySecret, amzDate, cfg.region, _service);
    final signature =
        _hex(Hmac(sha256, signingKey).convert(utf8.encode(stringToSign)).bytes);
    final auth = 'AWS4-HMAC-SHA256 Credential=${cfg.accessKeyId}/$scope, '
        'SignedHeaders=$signedHeaders, Signature=$signature';

    final req = http.Request(method, _uri(key, query));
    req.headers.addAll({
      'host': host,
      'x-amz-content-sha256': payloadHash,
      'x-amz-date': amzDateTime,
      'Authorization': auth,
    });
    if (body != null) req.bodyBytes = body;

    final streamed = await req.send();
    return http.Response.fromStream(streamed);
  }

  @override
  Future<void> put(String key, List<int> bytes) async {
    final r = await _request('PUT', key, body: bytes);
    if (r.statusCode >= 300) {
      throw StateError('OSS 上传失败 ${r.statusCode}: ${r.body}');
    }
  }

  @override
  Future<List<int>?> get(String key) async {
    final r = await _request('GET', key);
    if (r.statusCode == 404) return null;
    if (r.statusCode >= 300) {
      throw StateError('OSS 下载失败 ${r.statusCode}: ${r.body}');
    }
    return r.bodyBytes;
  }

  @override
  Future<void> delete(String key) async {
    final r = await _request('DELETE', key);
    if (r.statusCode >= 300 && r.statusCode != 404) {
      throw StateError('OSS 删除失败 ${r.statusCode}: ${r.body}');
    }
  }

  @override
  Future<List<String>> list(String prefix) async {
    final keys = <String>[];
    String? token;
    do {
      final q = {'list-type': '2', 'prefix': prefix};
      if (token != null && token.isNotEmpty) q['continuation-token'] = token;
      final r = await _request('GET', '', query: q);
      if (r.statusCode >= 300) {
        throw StateError('OSS 列举失败 ${r.statusCode}: ${r.body}');
      }
      keys.addAll(_parseKeys(r.body));
      token = _parseNextToken(r.body);
    } while (token != null && token.isNotEmpty);
    return keys;
  }

  List<String> _parseKeys(String xml) {
    final re = RegExp(r'<Key>([^<]*)</Key>');
    return re.allMatches(xml).map((m) => m.group(1)!).toList();
  }

  String? _parseNextToken(String xml) {
    final m = RegExp(r'<NextContinuationToken>([^<]*)</NextContinuationToken>')
        .firstMatch(xml);
    return m?.group(1);
  }
}

String _fmtDate(DateTime d) =>
    '${d.year}${_p(d.month)}${_p(d.day)}';

String _fmtDateTime(DateTime d) =>
    '${_fmtDate(d)}T${_p(d.hour)}${_p(d.minute)}${_p(d.second)}Z';

String _p(int n) => n.toString().padLeft(2, '0');

String _hex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

List<int> _hmac(List<int> key, String data) =>
    Hmac(sha256, key).convert(utf8.encode(data)).bytes;

List<int> _signingKey(String secret, String date, String region, String service) {
  final kDate = _hmac(utf8.encode('AWS4$secret'), date);
  final kRegion = _hmac(kDate, region);
  final kService = _hmac(kRegion, service);
  return _hmac(kService, 'aws4_request');
}
