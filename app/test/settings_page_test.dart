import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/settings_page.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// 设置页：版本号必须读安装包真实版本（v1.4 修复）。
void main() {
  testWidgets('关于里的版本号显示真实版本，不显示硬编码的 v0.5.0', (tester) async {
    PackageInfo.setMockInitialValues(
      appName: 'NoteCode',
      packageName: 'com.yunyan.notecode',
      version: '0.6.2',
      buildNumber: '4',
      buildSignature: '',
    );

    final state = AppState(inMemory: true);
    await state.init();

    await tester.pumpWidget(MaterialApp(home: SettingsPage(state: state)));
    await tester.pumpAndSettle();

    // 「关于」在页面下方，先滚到可见再断言
    await tester.dragUntilVisible(
      find.text('v0.6.2 (4)'),
      find.byType(ListView),
      const Offset(0, -240),
    );
    await tester.pumpAndSettle();

    expect(find.text('v0.6.2 (4)'), findsOneWidget);
    expect(find.text('v0.5.0'), findsNothing);
  });
}
