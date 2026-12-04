import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/settings_page.dart';

/// F-71 主题切换：设置页点一下在三态之间循环，并且写进 prefs（重启后由 init 读回）。
void main() {
  testWidgets('主题：跟随系统 → 深色 → 浅色 → 跟随系统，每步都落盘', (tester) async {
    final state = AppState(inMemory: true);
    await state.init();
    expect(state.themeMode, ThemeMode.system, reason: '新装默认跟随系统');

    // 照 main.dart 的接法包一层 ListenableBuilder，否则点完标签不会重建（App 里靠根节点重建）
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          themeMode: state.themeMode,
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          home: SettingsPage(state: state),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('跟随系统'), findsOneWidget);

    await tester.tap(find.text('跟随系统'));
    await tester.pumpAndSettle();
    expect(state.themeMode, ThemeMode.dark);
    expect(find.text('深色'), findsOneWidget);
    expect((await state.readPrefs())['theme'], 'dark');

    await tester.tap(find.text('深色'));
    await tester.pumpAndSettle();
    expect(state.themeMode, ThemeMode.light);
    expect(find.text('浅色'), findsOneWidget);
    expect((await state.readPrefs())['theme'], 'light');

    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    expect(state.themeMode, ThemeMode.system);
    expect(find.text('跟随系统'), findsOneWidget);
    expect((await state.readPrefs())['theme'], 'system');
  });

  testWidgets('主题：深色时设置页标题栏文字用深色主题的配色', (tester) async {
    final state = AppState(inMemory: true);
    await state.init();
    await state.setTheme(ThemeMode.dark);

    await tester.pumpWidget(
      ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          themeMode: state.themeMode,
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          home: SettingsPage(state: state),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('设置'), findsOneWidget);
    expect(Theme.of(tester.element(find.text('设置'))).brightness, Brightness.dark);
  });
}
