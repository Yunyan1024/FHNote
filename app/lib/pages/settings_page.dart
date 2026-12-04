import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../app_state.dart';
import '../changelog.dart';
import '../theme.dart';
import '../util.dart';
import 'attachments_page.dart';
import 'changelog_page.dart';
import 'folder_picker_page.dart';
import 'oss_settings_page.dart';
import 'update_page.dart';
import '../platform/caps.dart';

/// 设置页。
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.state});

  final AppState state;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _hasUnread = false;

  /// 安装包真实版本号（v1.4：不再硬编码）。
  String _version = '';

  @override
  void initState() {
    super.initState();
    _loadUnread();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    var text = '';
    try {
      final info = await PackageInfo.fromPlatform();
      final build = info.buildNumber.isEmpty ? '' : ' (${info.buildNumber})';
      text = 'v${info.version}$build';
    } catch (_) {
      text = '';
    }
    if (!mounted) return;
    setState(() => _version = text);
  }

  Future<void> _loadUnread() async {
    final prefs = await widget.state.readPrefs();
    final seen = prefs['lastSeenVersion'] as String?;
    if (!mounted) return;
    setState(() {
      _hasUnread = seen != latestChangelogVersion;
    });
  }

  Future<void> _openChangelog() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const ChangelogPage()));
    final prefs = await widget.state.readPrefs();
    prefs['lastSeenVersion'] = latestChangelogVersion;
    await widget.state.writePrefs(prefs);
    if (mounted) setState(() => _hasUnread = false);
  }

  /// 导出融合 JSON 到手机目录（F-100）。
  Future<void> _exportData() async {
    final path = await widget.state.saveFusionExport();
    if (!mounted) return;
    toast(context, path == null ? '这个环境不能导出文件' : '已导出到 $path');
  }

  Future<void> _pickStorage() async {
    final state = widget.state;
    final path = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) =>
            FolderPickerPage(state: state, initialPath: state.ws.rootPath),
      ),
    );
    if (path == null || path == state.ws.rootPath) return;
    try {
      await state.relocateWorkspace(path);
      if (mounted) toast(context, '存储位置已切换到：$path');
    } catch (_) {
      if (mounted) {
        toast(context, '无法写入该位置。请到 系统设置 → 应用 → NoteCode → 权限 开启「所有文件访问」。');
      }
    }
  }

  String get _themeLabel => switch (widget.state.themeMode) {
    ThemeMode.dark => '深色',
    ThemeMode.light => '浅色',
    ThemeMode.system => '跟随系统',
  };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    final state = widget.state;
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _SectionTitle('外观', colors: colors),
          _SettingsCard(
            colors: colors,
            children: [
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
            ],
          ),
          _SectionTitle('存储', colors: colors),
          _SettingsCard(
            colors: colors,
            children: [
              // 网页版数据存浏览器本地，没有可切换的存储文件夹（F-87）
              if (supportsCustomRoot)
                _SettingsItem(
                  colors: colors,
                  icon: Icons.folder_open_outlined,
                  title: '存储位置',
                  value: state.ws.rootPath,
                  onTap: _pickStorage,
                ),
              if (supportsLocalMedia)
                _SettingsItem(
                  colors: colors,
                  icon: Icons.attachment_outlined,
                  title: '附件管理',
                  value: '占用 / 引用 / 压缩',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => AttachmentsPage(state: state),
                    ),
                  ),
                ),
              // 融合前置：导出带 schema 号的 JSON（F-100，见 FUSION.md）
              if (supportsFileExport)
                _SettingsItem(
                  colors: colors,
                  icon: Icons.ios_share_outlined,
                  title: '导出数据',
                  value: 'JSON · 可与 FriendCRM 合并',
                  onTap: _exportData,
                ),
            ],
          ),
          if (supportsCloudBackup) ...[
            _SectionTitle('云存储', colors: colors),
            _SettingsCard(
              colors: colors,
              children: [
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
              ],
            ),
          ],
          _SectionTitle('复习', colors: colors),
          _SettingsCard(
            colors: colors,
            children: [
              _SettingsItem(
                colors: colors,
                icon: Icons.schedule_outlined,
                title: 'FSRS 调度算法',
                value: 'FSRS-5 默认',
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('FSRS 调度'),
                    content: const Text(
                      '采用 FSRS-5 算法（19 参数官方默认值），期望回忆率 90%。参数调整将在后续版本开放。',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('知道了'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          _SectionTitle('关于', colors: colors),
          _SettingsCard(
            colors: colors,
            children: [
              _SettingsItem(
                colors: colors,
                icon: Icons.info_outline,
                title: '版本',
                value: _version.isEmpty ? '读取中…' : _version,
              ),
              // 网页版靠刷新更新，没有 APK 可装（F-87）
              if (supportsUpdate)
                _SettingsItem(
                  colors: colors,
                  icon: Icons.system_update_outlined,
                  title: '检查更新',
                  value: '下载新版本',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => UpdatePage(state: state),
                    ),
                  ),
                ),
              _SettingsItem(
                colors: colors,
                icon: Icons.campaign_outlined,
                title: '更新记录',
                showBadge: _hasUnread,
                onTap: _openChangelog,
              ),
            ],
          ),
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
    this.showBadge = false,
  });

  final NoteColors colors;
  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;
  final bool showBadge;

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
            if (showBadge) ...[
              const SizedBox(width: 6),
              Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFFE06C6C),
                  shape: BoxShape.circle,
                ),
              ),
            ],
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
