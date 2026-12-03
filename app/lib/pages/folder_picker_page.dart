import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';

/// 目录浏览器：浏览并选择本地文件夹作为存储根。
///
/// 自研实现（`dart:io` `Directory.list()`），不引入第三方选择器插件。
/// 页面负责浏览；选定后通过 `Navigator.pop(路径)` 返回，由调用方执行搬迁。
class FolderPickerPage extends StatefulWidget {
  const FolderPickerPage({
    super.key,
    required this.state,
    required this.initialPath,
  });

  final AppState state;
  final String initialPath;

  @override
  State<FolderPickerPage> createState() => _FolderPickerPageState();
}

class _FolderPickerPageState extends State<FolderPickerPage> {
  late String _path = widget.initialPath;
  List<String> _subdirs = const [];
  bool _loading = true;
  final TextEditingController _manual = TextEditingController();

  @override
  void initState() {
    super.initState();
    _manual.text = widget.initialPath;
    _refresh();
  }

  @override
  void dispose() {
    _manual.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final dirs = await widget.state.listDirectories(_path);
    if (!mounted) return;
    setState(() {
      _subdirs = dirs;
      _loading = false;
    });
  }

  String get _parentPath {
    final p = _path;
    if (p == '/') return p;
    final idx = p.lastIndexOf('/');
    if (idx <= 0) return '/';
    return p.substring(0, idx);
  }

  void _enter(String dir) {
    setState(() => _path = dir);
    _manual.text = dir;
    _refresh();
  }

  void _goUp() {
    if (_path == '/') return;
    _enter(_parentPath);
  }

  void _goManual() {
    final p = _manual.text.trim();
    if (p.isEmpty) return;
    var t = p;
    if (t.length > 1 && t.endsWith('/')) t = t.substring(0, t.length - 1);
    _enter(t);
  }

  void _select() => Navigator.of(context).pop(_path);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Scaffold(
      appBar: AppBar(
        title: const Text('选择存储位置'),
        actions: [
          TextButton(
            onPressed: _select,
            child: Text('选这里', style: TextStyle(color: colors.accent2)),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            color: colors.hover,
            child: Text(
              _path,
              style: TextStyle(fontSize: 13, color: colors.text2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 4),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manual,
                    style: TextStyle(fontSize: 13, color: colors.text),
                    decoration: const InputDecoration(
                      hintText: '输入路径，如 /sdcard/Documents',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _goManual, child: const Text('前往')),
              ],
            ),
          ),
          if (_path != '/')
            ListTile(
              leading: Icon(Icons.arrow_upward, color: colors.text2),
              title: Text('返回上级', style: TextStyle(color: colors.text)),
              onTap: _goUp,
            ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _subdirs.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            '此目录下没有子文件夹。\n\n可点右上角「选这里」直接使用当前目录，\n或在上方手动输入一个路径。',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: colors.text3, height: 1.6),
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _subdirs.length,
                        itemBuilder: (context, i) {
                          final d = _subdirs[i];
                          final name = d.split('/').last;
                          return ListTile(
                            leading:
                                Icon(Icons.folder_outlined, color: colors.text2),
                            title: Text(name, style: TextStyle(color: colors.text)),
                            onTap: () => _enter(d),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
