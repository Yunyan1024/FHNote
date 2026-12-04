import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/changelog.dart';
import 'package:notecode_app/pages/changelog_page.dart';
import 'package:notecode_app/pages/settings_page.dart';

/// F-76 更新记录：按版本倒序展示公告；有未读版本时设置页显示红点，点开后清除并记住已读。
///
/// 守的三件事：
///   1. 新版本要插在 `kChangelog` 顶部（插到底部用户就看不到最新内容）
///   2. 未读红点的出现条件（lastSeenVersion != latestChangelogVersion）
///   3. 点开更新记录后写回已读、红点消失，且重开设置页仍是已读

const _badgeColor = Color(0xFFE06C6C);

/// 未读红点是一个 8×8 的圆点，靠颜色定位（它是私有组件，测试不能直接引用类型）。
Finder _unreadBadge() => find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).color == _badgeColor,
    );

int _versionValue(String v) {
  final parts = v.split('.').map(int.parse).toList();
  return parts[0] * 10000 + parts[1] * 100 + parts[2];
}

Future<void> _scrollToChangelog(WidgetTester tester) async {
  await tester.dragUntilVisible(
    find.text('更新记录'),
    find.byType(ListView),
    const Offset(0, -240),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('更新记录：最新一条的版本号必须等于 pubspec 里的版本', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)', multiLine: true)
        .firstMatch(pubspec)
        ?.group(1);
    expect(version, isNotNull, reason: 'pubspec.yaml 里应当有 version: x.y.z');
    expect(
      kChangelog.first.version,
      version,
      reason: '发了 $version 却没在 kChangelog 顶部补公告，用户点开「更新记录」看不到这次改了什么',
    );
  });

  testWidgets('更新记录：版本严格倒序，最新一条在最上面', (tester) async {
    final versions = kChangelog.map((e) => e.version).toList();
    expect(versions.length, greaterThan(1), reason: '更新记录只有一条时这条测试没意义');

    for (var i = 1; i < versions.length; i++) {
      expect(
        _versionValue(versions[i - 1]),
        greaterThan(_versionValue(versions[i])),
        reason: '${versions[i - 1]} 应排在 ${versions[i]} 前面（新版本插在 kChangelog 顶部）',
      );
    }
    expect(latestChangelogVersion, versions.first);

    await tester.pumpWidget(const MaterialApp(home: ChangelogPage()));
    await tester.pumpAndSettle();

    expect(find.text('更新记录'), findsOneWidget);
    // 页面上「最新版本」的位置必须高于第二新的版本
    final newestY = tester.getTopLeft(find.text('v${versions[0]}')).dy;
    final secondY = tester.getTopLeft(find.text('v${versions[1]}')).dy;
    expect(newestY, lessThan(secondY));
  });

  testWidgets('有未读时显示红点，点开更新记录后清除并记住已读', (tester) async {
    final state = AppState(inMemory: true);
    await state.init();

    await tester.pumpWidget(MaterialApp(home: SettingsPage(state: state)));
    await tester.pumpAndSettle();
    await _scrollToChangelog(tester);

    expect(_unreadBadge(), findsOneWidget, reason: '没读过更新记录时应有未读红点');

    await tester.tap(find.text('更新记录'));
    await tester.pumpAndSettle();
    expect(find.text('v$latestChangelogVersion'), findsWidgets, reason: '点开应进入更新记录页');

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(_unreadBadge(), findsNothing, reason: '看过之后红点要消失');
    final prefs = await state.readPrefs();
    expect(prefs['lastSeenVersion'], latestChangelogVersion, reason: '已读版本要落盘，重启后不再提醒');

    // 重新进一次设置页：已读状态要保留，不能又冒出红点
    await tester.pumpWidget(MaterialApp(home: SettingsPage(state: state)));
    await tester.pumpAndSettle();
    await _scrollToChangelog(tester);
    expect(_unreadBadge(), findsNothing);
  });
}
