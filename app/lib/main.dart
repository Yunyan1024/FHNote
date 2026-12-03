import 'package:flutter/material.dart';

import 'app_state.dart';
import 'pages/cards_page.dart';
import 'pages/docs_page.dart';
import 'pages/settings_page.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.init();
  runApp(NoteCodeApp(state: state));
}

class NoteCodeApp extends StatelessWidget {
  const NoteCodeApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'NoteCode',
        debugShowCheckedModeBanner: false,
        theme: NoteTheme.light(),
        darkTheme: NoteTheme.dark(),
        themeMode: state.themeMode,
        home: HomeShell(state: state),
      ),
    );
  }
}

/// 主壳：底部三 Tab（文档 / 闪卡 / 设置）。
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.state});

  final AppState state;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          DocsPage(state: widget.state),
          CardsPage(state: widget.state),
          SettingsPage(state: widget.state),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.folder_outlined),
            selectedIcon: Icon(Icons.folder),
            label: '文档',
          ),
          NavigationDestination(
            icon: Icon(Icons.style_outlined),
            selectedIcon: Icon(Icons.style),
            label: '闪卡',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: '设置',
          ),
        ],
      ),
    );
  }
}
