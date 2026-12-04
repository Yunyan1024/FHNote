import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/update_page.dart';
import 'package:notecode_app/update_service.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

/// 假更新服务：不联网、不装 App，只记录调用。
class FakeUpdateService implements UpdateService {
  FakeUpdateService({
    this.version = '0.5.0+1',
    this.release,
    this.downloadPath = '/tmp/notecode.apk',
    this.installOk = true,
    this.downloadSteps = const [0.25, 0.75],
  });

  String version;
  nc.ReleaseInfo? release;
  String? downloadPath;
  bool installOk;
  List<double> downloadSteps;

  int fetchCount = 0;
  int downloadCount = 0;
  final List<String> installed = [];

  @override
  Future<String> currentVersion() async => version;

  @override
  Future<nc.ReleaseInfo?> fetchLatest() async {
    fetchCount++;
    return release;
  }

  @override
  Future<String?> download(
    nc.ReleaseInfo release, {
    void Function(double progress)? onProgress,
  }) async {
    downloadCount++;
    for (final p in downloadSteps) {
      onProgress?.call(p);
    }
    onProgress?.call(1);
    return downloadPath;
  }

  @override
  Future<bool> installApk(String path) async {
    installed.add(path);
    return installOk;
  }
}

void main() {
  late AppState state;

  setUp(() async {
    state = AppState(inMemory: true);
    await state.init();
  });

  nc.ReleaseInfo releaseOf(String version, {String notes = '- 新增附件管理'}) =>
      nc.ReleaseInfo(
        tag: 'v$version',
        version: version,
        notes: notes,
        apkUrl: 'https://example.com/notecode.apk',
      );

  Future<void> pumpPage(WidgetTester tester, UpdateService service) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: UpdatePage(state: state, service: service),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('显示当前版本', (tester) async {
    final service = FakeUpdateService();
    // 关掉自动检查，只看版本卡
    final prefs = await state.readPrefs();
    prefs['autoCheckUpdate'] = false;
    await state.writePrefs(prefs);

    await pumpPage(tester, service);

    expect(find.byKey(const Key('current-version')), findsOneWidget);
    expect(find.text('v0.5.0+1'), findsOneWidget);
    expect(service.fetchCount, 0); // 关掉自动检查就不会自己查
  });

  testWidgets('自动检查：进页面自动查一次', (tester) async {
    final service = FakeUpdateService(release: releaseOf('0.5.0'));
    await pumpPage(tester, service);

    expect(service.fetchCount, 1);
    expect(find.byKey(const Key('up-to-date')), findsOneWidget);
    expect(find.text('已是最新版本'), findsOneWidget);
  });

  testWidgets('有新版：显示版本号、更新日志、立即更新与忽略', (tester) async {
    final service = FakeUpdateService(
      release: releaseOf('0.6.0', notes: '- 新增附件管理\n- 修了复习页'),
    );
    await pumpPage(tester, service);

    expect(find.byKey(const Key('latest-version')), findsOneWidget);
    expect(find.text('发现新版本 v0.6.0'), findsOneWidget);
    expect(find.byKey(const Key('release-notes')), findsOneWidget);
    expect(find.textContaining('新增附件管理'), findsOneWidget);
    expect(find.byKey(const Key('download-update')), findsOneWidget);
    expect(find.byKey(const Key('ignore-update')), findsOneWidget);
  });

  testWidgets('检查失败显示错误文案', (tester) async {
    final service = FakeUpdateService(release: null);
    await pumpPage(tester, service);

    expect(find.byKey(const Key('update-error')), findsOneWidget);
    expect(find.textContaining('检查更新失败'), findsOneWidget);
  });

  testWidgets('忽略此版本：按钮消失、记住忽略、可取消', (tester) async {
    final service = FakeUpdateService(release: releaseOf('0.6.0'));
    await pumpPage(tester, service);

    await tester.tap(find.byKey(const Key('ignore-update')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('download-update')), findsNothing);
    expect(find.byKey(const Key('ignored-version')), findsOneWidget);

    final prefs = await state.readPrefs();
    expect(prefs['ignoredUpdateVersion'], '0.6.0');

    await tester.tap(find.byKey(const Key('unignore-update')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('download-update')), findsOneWidget);
    final after = await state.readPrefs();
    expect(after.containsKey('ignoredUpdateVersion'), isFalse);
  });

  testWidgets('下载显示进度，完成后能点安装', (tester) async {
    final service = FakeUpdateService(
      release: releaseOf('0.6.0'),
      downloadPath: '/tmp/notecode-0.6.0.apk',
    );
    await pumpPage(tester, service);

    await tester.tap(find.byKey(const Key('download-update')));
    await tester.pumpAndSettle();

    expect(service.downloadCount, 1);
    expect(find.byKey(const Key('downloaded-hint')), findsOneWidget);
    expect(find.byKey(const Key('install-update')), findsOneWidget);

    await tester.tap(find.byKey(const Key('install-update')));
    await tester.pumpAndSettle();
    expect(service.installed, ['/tmp/notecode-0.6.0.apk']);
    expect(find.textContaining('系统安装器'), findsWidgets);
  });

  testWidgets('下载失败提示', (tester) async {
    final service = FakeUpdateService(
      release: releaseOf('0.6.0'),
      downloadPath: null,
    );
    await pumpPage(tester, service);

    await tester.tap(find.byKey(const Key('download-update')));
    await tester.pumpAndSettle();

    expect(find.textContaining('下载失败'), findsOneWidget);
    expect(find.byKey(const Key('install-update')), findsNothing);
  });

  testWidgets('安装失败提示检查权限', (tester) async {
    final service = FakeUpdateService(
      release: releaseOf('0.6.0'),
      installOk: false,
    );
    await pumpPage(tester, service);

    await tester.tap(find.byKey(const Key('download-update')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('install-update')));
    await tester.pumpAndSettle();

    expect(find.textContaining('安装未知应用'), findsOneWidget);
  });

  testWidgets('没有 APK 资产时立即更新按钮置灰', (tester) async {
    final service = FakeUpdateService(
      release: nc.ReleaseInfo(tag: 'v0.6.0', version: '0.6.0'),
    );
    await pumpPage(tester, service);

    final button = tester.widget<FilledButton>(
      find.ancestor(of: find.text('立即更新'), matching: find.byType(FilledButton)),
    );
    expect(button.onPressed, isNull);
    expect(find.textContaining('没有上传 APK'), findsOneWidget);
  });

  testWidgets('自动检查开关写进 prefs', (tester) async {
    final service = FakeUpdateService(release: releaseOf('0.5.0'));
    await pumpPage(tester, service);

    await tester.tap(find.byKey(const Key('auto-check')));
    await tester.pumpAndSettle();

    final prefs = await state.readPrefs();
    expect(prefs['autoCheckUpdate'], isFalse);
  });

  testWidgets('手动点检查更新会重新拉一次', (tester) async {
    final service = FakeUpdateService(release: releaseOf('0.5.0'));
    await pumpPage(tester, service);
    expect(service.fetchCount, 1);

    await tester.tap(find.byKey(const Key('check-update')));
    await tester.pumpAndSettle();
    expect(service.fetchCount, 2);
  });
}
