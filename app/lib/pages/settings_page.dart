import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme.dart';
import '../util.dart';
import 'oss_settings_page.dart';

/// 设置页。
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.state});

  final AppState state;

  String get _themeLabel => switch (state.themeMode) {
        ThemeMode.dark => '深色',
        ThemeMode.light => '浅色',
        ThemeMode.system => '跟随系统',
      };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionTitle('外观', colors: colors),
          _SettingsCard(colors: colors, children: [
            _SettingsItem(
              colors: colors,
              icon: Icons.brightness_6_outlined,
              title: '主题',
              value: _themeLabel,
              onTap: () {
                final next = state.themeMode == ThemeMode.system
                    ? ThemeMode.dark
                    : state.themeMode == ThemeMode.dark
                        ? ThemeMode.light
                        : ThemeMode.system;
                state.setTheme(next);
              },
            ),
          ]),
          _SectionTitle('云存储', colors: colors),
          _SettingsCard(colors: colors, children: [
            _SettingsItem(
              colors: colors,
              icon: Icons.cloud_outlined,
              title: '阿里云 OSS',
              value: '备份与恢复',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => OssSettingsPage(state: state),
                ),
              ),
            ),
          ]),
          _SectionTitle('复习', colors: colors),
          _SettingsCard(colors: colors, children: [
            _SettingsItem(
              colors: colors,
              icon: Icons.schedule_outlined,
              title: 'FSRS 调度算法',
              value: 'FSRS-5 默认',
              onTap: () => showDialog<void>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('FSRS 调度'),
                  content: const Text('采用 FSRS-5 算法（19 参数官方默认值），期望回忆率 90%。参数调整将在后续版本开放。'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('知道了'),
                    ),
                  ],
                ),
              ),
            ),
          ]),
          _SectionTitle('关于', colors: colors),
          _SettingsCard(colors: colors, children: [
            _SettingsItem(
              colors: colors,
              icon: Icons.info_outline,
              title: '版本',
              value: 'v0.2.0',
            ),
            _SettingsItem(
              colors: colors,
              icon: Icons.folder_open_outlined,
              title: '数据文件夹',
              value: state.ws.rootPath,
            ),
          ]),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {required this.colors});
  final String text;
  final NoteColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 0, 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 1,
          color: colors.text3,
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.colors, required this.children});
  final NoteColors colors;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: colors.elev,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(children: children),
    );
  }
}

class _SettingsItem extends StatelessWidget {
  const _SettingsItem({
    required this.colors,
    required this.icon,
    required this.title,
    this.value,
    this.onTap,
  });

  final NoteColors colors;
  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 20, color: colors.text2),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(fontSize: 14, color: colors.text),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (value != null)
              Flexible(
                child: Text(
                  value!,
                  style: TextStyle(fontSize: 12, color: colors.text3),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, size: 18, color: colors.text3),
            ],
          ],
        ),
      ),
    );
  }
}
