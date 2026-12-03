import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notecode_app/app_state.dart';
import 'package:notecode_app/pages/folder_picker_page.dart';
import 'package:notecode_app/pages/settings_page.dart';

void main() {
  Future<AppState> makeState() async {
    final state = AppState(inMemory: true);
    await state.init();
    return state;
  }

  testWidgets('FolderPickerPage：点「选这里」返回当前路径', (tester) async {
    final state = await makeState();
    String? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Center(
            child: ElevatedButton(
              onPressed: () async {
                result = await Navigator.of(ctx).push<String>(
                  MaterialPageRoute(
                    builder: (_) =>
                        FolderPickerPage(state: state, initialPath: '/mem'),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('选择存储位置'), findsOneWidget);
    expect(find.text('选这里'), findsOneWidget);

    await tester.tap(find.text('选这里'));
    await tester.pumpAndSettle();
    expect(result, '/mem');
  });

  testWidgets('FolderPickerPage：手动输入路径后「前往」更新当前路径', (tester) async {
    final state = await makeState();
    await tester.pumpWidget(
      MaterialApp(home: FolderPickerPage(state: state, initialPath: '/mem')),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), '/sdcard/Download');
    await tester.tap(find.text('前往'));
    await tester.pumpAndSettle();

    expect(find.text('/sdcard/Download'), findsWidgets);
  });

  testWidgets('设置页：换存储位置后 rootPath 更新', (tester) async {
    final state = await makeState();
    await tester.pumpWidget(MaterialApp(home: SettingsPage(state: state)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('存储位置'));
    await tester.pumpAndSettle();
    expect(find.text('选择存储位置'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '/sdcard/Download');
    await tester.tap(find.text('前往'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('选这里'));
    await tester.pumpAndSettle();

    expect(state.ws.rootPath, '/sdcard/Download');
  });
}
