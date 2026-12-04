import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

void main() {
  group('AppVersion 解析', () {
    test('常见写法', () {
      expect(AppVersion.tryParse('0.5.0'), const AppVersion(0, 5, 0));
      expect(AppVersion.tryParse('v0.5.0'), const AppVersion(0, 5, 0));
      expect(
          AppVersion.tryParse('0.5.0+1'), const AppVersion(0, 5, 0, build: 1));
      expect(AppVersion.tryParse('1.2'), const AppVersion(1, 2, 0));
      expect(AppVersion.tryParse(' 2 '), const AppVersion(2, 0, 0));
      expect(AppVersion.tryParse('1.0.0-beta.2'), const AppVersion(1, 0, 0));
    });

    test('解析不了返回 null', () {
      expect(AppVersion.tryParse(null), isNull);
      expect(AppVersion.tryParse(''), isNull);
      expect(AppVersion.tryParse('v'), isNull);
      expect(AppVersion.tryParse('abc'), isNull);
      expect(AppVersion.tryParse('1.x.0'), isNull);
    });

    test('toString 带 build', () {
      expect(AppVersion.tryParse('0.5.0+3')!.toString(), '0.5.0+3');
      expect(AppVersion.tryParse('0.5.0')!.toString(), '0.5.0');
    });
  });

  group('版本比较', () {
    test('主/次/补丁逐级比较', () {
      final a = AppVersion.tryParse('0.5.0')!;
      final b = AppVersion.tryParse('0.6.0')!;
      final c = AppVersion.tryParse('0.6.1')!;
      expect(a.compareTo(b), lessThan(0));
      expect(b.compareTo(c), lessThan(0));
      expect(c.compareTo(a), greaterThan(0));
      expect(a.compareTo(AppVersion.tryParse('0.5')!), 0);
    });

    test('build 号参与比较', () {
      final a = AppVersion.tryParse('0.5.0+1')!;
      final b = AppVersion.tryParse('0.5.0+2')!;
      expect(a.compareTo(b), lessThan(0));
      expect(b.isNewerThan(a), isTrue);
    });

    test('isUpdate', () {
      expect(AppVersion.isUpdate('0.4.0+1', '0.5.0'), isTrue);
      expect(AppVersion.isUpdate('0.5.0', '0.5.0'), isFalse);
      expect(AppVersion.isUpdate('0.5.0', '0.4.9'), isFalse);
      expect(AppVersion.isUpdate('0.5.0', 'v0.6.0'), isTrue);
      expect(AppVersion.isUpdate(null, '0.6.0'), isFalse);
      expect(AppVersion.isUpdate('0.5.0', 'nonsense'), isFalse);
    });
  });

  group('parseRelease', () {
    Map<String, dynamic> releaseJson({
      String tag = 'v0.5.0',
      String body = '## 新增\n- 附件管理',
      List<Map<String, dynamic>>? assets,
    }) =>
        {
          'tag_name': tag,
          'body': body,
          'published_at': '2026-12-04T00:00:00Z',
          'assets': assets ??
              [
                {
                  'name': 'notecode.apk',
                  'browser_download_url': 'https://example.com/notecode.apk',
                },
              ],
        };

    test('解析 tag / 日志 / APK 地址', () {
      final info = parseRelease(releaseJson())!;
      expect(info.tag, 'v0.5.0');
      expect(info.version, '0.5.0');
      expect(info.notes, contains('附件管理'));
      expect(info.apkUrl, 'https://example.com/notecode.apk');
      expect(info.hasApk, isTrue);
      expect(info.publishedAt, DateTime.utc(2026, 12, 4));
    });

    test('没有 tag 返回 null', () {
      expect(parseRelease({'body': 'x'}), isNull);
      expect(parseRelease({'tag_name': '   '}), isNull);
    });

    test('没有 apk 资产时 apkUrl 为 null', () {
      final info = parseRelease(releaseJson(assets: [
        {
          'name': 'source.zip',
          'browser_download_url': 'https://example.com/src.zip',
        },
      ]))!;
      expect(info.apkUrl, isNull);
      expect(info.hasApk, isFalse);
    });

    test('缺 body / published_at 也能解析', () {
      final info = parseRelease({'tag_name': '1.2.3'})!;
      expect(info.notes, '');
      expect(info.publishedAt, isNull);
      expect(info.version, '1.2.3');
    });

    test('APK 大小写 / 多个资产取第一个 apk', () {
      final info = parseRelease(releaseJson(assets: [
        {'name': 'a.txt', 'browser_download_url': 'https://example.com/a.txt'},
        {
          'name': 'NOTECODE.APK',
          'browser_download_url': 'https://example.com/x.apk'
        },
        {'name': 'b.apk', 'browser_download_url': 'https://example.com/b.apk'},
      ]))!;
      expect(info.apkUrl, 'https://example.com/x.apk');
    });
  });
}
