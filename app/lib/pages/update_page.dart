import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../theme.dart';
import '../update_service.dart';
import '../util.dart';

/// 版本更新页（PRD 5.20）：当前版本、检查更新、更新日志、下载安装、忽略、自动检查。
class UpdatePage extends StatefulWidget {
  const UpdatePage({super.key, required this.state, this.service});

  final AppState state;

  /// 检查 / 下载 / 安装服务（测试注入假实现）。
  final UpdateService? service;

  @override
  State<UpdatePage> createState() => _UpdatePageState();
}

class _UpdatePageState extends State<UpdatePage> {
  late final UpdateService _service = widget.service ?? HttpUpdateService();

  String _current = '';
  bool _loadingVersion = true;

  bool _checking = false;
  bool _checked = false;
  String? _error;
  nc.ReleaseInfo? _latest;

  String? _ignoredVersion;
  bool _autoCheck = true;

  bool _downloading = false;
  double _progress = 0;
  String? _downloadedPath;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final prefs = await widget.state.readPrefs();
    final version = await _service.currentVersion();
    if (!mounted) return;
    setState(() {
      _current = version;
      _loadingVersion = false;
      _ignoredVersion = prefs['ignoredUpdateVersion'] as String?;
      _autoCheck = prefs['autoCheckUpdate'] != false;
    });
    if (_autoCheck) await _check();
  }

  bool get _hasUpdate {
    final latest = _latest;
    if (latest == null) return false;
    if (_ignoredVersion != null && _ignoredVersion == latest.version) {
      return false;
    }
    return nc.AppVersion.isUpdate(_current, latest.version);
  }

  Future<void> _check() async {
    setState(() {
      _checking = true;
      _checked = true;
      _error = null;
      _downloadedPath = null;
    });
    final latest = await _service.fetchLatest();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _latest = latest;
      if (latest == null) {
        _error = '检查更新失败：网络不通或 GitHub 暂时不可用';
      }
    });
  }

  Future<void> _setAutoCheck(bool value) async {
    setState(() => _autoCheck = value);
    final prefs = await widget.state.readPrefs();
    prefs['autoCheckUpdate'] = value;
    await widget.state.writePrefs(prefs);
  }

  Future<void> _ignore() async {
    final latest = _latest;
    if (latest == null) return;
    setState(() => _ignoredVersion = latest.version);
    final prefs = await widget.state.readPrefs();
    prefs['ignoredUpdateVersion'] = latest.version;
    await widget.state.writePrefs(prefs);
    if (!mounted) return;
    toast(context, '已忽略 v${latest.version}');
  }

  Future<void> _unignore() async {
    setState(() => _ignoredVersion = null);
    final prefs = await widget.state.readPrefs();
    prefs.remove('ignoredUpdateVersion');
    await widget.state.writePrefs(prefs);
    if (!mounted) return;
    toast(context, '不再忽略这个版本');
  }

  Future<void> _download() async {
    final latest = _latest;
    if (latest == null) return;
    setState(() {
      _downloading = true;
      _progress = 0;
      _error = null;
    });
    final path = await _service.download(
      latest,
      onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      },
    );
    if (!mounted) return;
    setState(() {
      _downloading = false;
      _downloadedPath = path;
      if (path == null) _error = '下载失败，请稍后再试';
    });
  }

  Future<void> _install() async {
    final path = _downloadedPath;
    if (path == null) return;
    final ok = await _service.installApk(path);
    if (!mounted) return;
    toast(context, ok ? '正在打开系统安装器…' : '打不开安装器，请检查「安装未知应用」权限');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;

    return Scaffold(
      appBar: AppBar(title: const Text('版本更新')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _versionCard(colors),
          const SizedBox(height: 12),
          _checkCard(colors),
          if (_latest != null && _hasUpdate) ...[
            const SizedBox(height: 12),
            _releaseCard(colors, _latest!),
          ],
          if (_latest != null &&
              !_hasUpdate &&
              _ignoredVersion == _latest!.version) ...[
            const SizedBox(height: 12),
            _ignoredCard(colors, _latest!),
          ],
          if (_checked &&
              !_checking &&
              _latest != null &&
              !_hasUpdate &&
              _ignoredVersion != _latest!.version) ...[
            const SizedBox(height: 12),
            _upToDateCard(colors),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            _errorCard(colors, _error!),
          ],
          const SizedBox(height: 12),
          _autoCheckCard(colors),
        ],
      ),
    );
  }

  Widget _card(NoteColors colors, {required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.elev,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: child,
    );
  }

  Widget _versionCard(NoteColors colors) {
    return _card(
      colors,
      child: Row(
        children: [
          Icon(Icons.info_outline, color: colors.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '当前版本',
                  style: TextStyle(fontSize: 12, color: colors.text3),
                ),
                const SizedBox(height: 2),
                Text(
                  _loadingVersion ? '读取中…' : 'v$_current',
                  key: const Key('current-version'),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: colors.text,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _checkCard(NoteColors colors) {
    return _card(
      colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '检查 GitHub 上的最新版本，发现新版本可以直接下载安装。',
            style: TextStyle(fontSize: 12.5, color: colors.text3),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              FilledButton.icon(
                key: const Key('check-update'),
                onPressed: _checking ? null : _check,
                icon: _checking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh, size: 18),
                label: Text(_checking ? '检查中…' : '检查更新'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _releaseCard(NoteColors colors, nc.ReleaseInfo release) {
    return _card(
      colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.new_releases_outlined, color: colors.good, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '发现新版本 v${release.version}',
                  key: const Key('latest-version'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.text,
                  ),
                ),
              ),
            ],
          ),
          if (release.notes.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.border),
              ),
              child: Text(
                release.notes.trim(),
                key: const Key('release-notes'),
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.5,
                  color: colors.text2,
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (_downloading) ...[
            LinearProgressIndicator(
              key: const Key('download-progress'),
              value: _progress,
              color: colors.accent,
              backgroundColor: colors.border,
            ),
            const SizedBox(height: 6),
            Text(
              '下载中 ${(_progress * 100).round()}%',
              key: const Key('download-percent'),
              style: TextStyle(fontSize: 12, color: colors.text3),
            ),
          ] else if (_downloadedPath != null) ...[
            Text(
              '已下载，点下面「安装」跳系统安装器。',
              key: const Key('downloaded-hint'),
              style: TextStyle(fontSize: 12.5, color: colors.good),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                FilledButton.icon(
                  key: const Key('install-update'),
                  onPressed: _install,
                  icon: const Icon(Icons.install_mobile_outlined, size: 18),
                  label: const Text('安装'),
                ),
              ],
            ),
          ] else ...[
            Row(
              children: [
                FilledButton.icon(
                  key: const Key('download-update'),
                  onPressed: release.hasApk ? _download : null,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('立即更新'),
                ),
                const SizedBox(width: 10),
                TextButton(
                  key: const Key('ignore-update'),
                  onPressed: _ignore,
                  child: const Text('忽略此版本'),
                ),
              ],
            ),
            if (!release.hasApk)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  '这个版本没有上传 APK，稍后再试。',
                  style: TextStyle(fontSize: 12, color: colors.warn),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _ignoredCard(NoteColors colors, nc.ReleaseInfo release) {
    return _card(
      colors,
      child: Row(
        children: [
          Icon(Icons.visibility_off_outlined, color: colors.text3, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '已忽略 v${release.version}',
              key: const Key('ignored-version'),
              style: TextStyle(fontSize: 13, color: colors.text2),
            ),
          ),
          TextButton(
            key: const Key('unignore-update'),
            onPressed: _unignore,
            child: const Text('取消忽略'),
          ),
        ],
      ),
    );
  }

  Widget _upToDateCard(NoteColors colors) {
    return _card(
      colors,
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, color: colors.good, size: 20),
          const SizedBox(width: 8),
          Text(
            '已是最新版本',
            key: const Key('up-to-date'),
            style: TextStyle(fontSize: 13.5, color: colors.text),
          ),
        ],
      ),
    );
  }

  Widget _errorCard(NoteColors colors, String message) {
    return _card(
      colors,
      child: Row(
        children: [
          Icon(Icons.error_outline, color: colors.bad, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              key: const Key('update-error'),
              style: TextStyle(fontSize: 12.5, color: colors.bad),
            ),
          ),
        ],
      ),
    );
  }

  Widget _autoCheckCard(NoteColors colors) {
    return _card(
      colors,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '自动检查更新',
                  style: TextStyle(fontSize: 14, color: colors.text),
                ),
                const SizedBox(height: 2),
                Text(
                  '打开后进这个页面会自动检查一次',
                  style: TextStyle(fontSize: 11.5, color: colors.text3),
                ),
              ],
            ),
          ),
          Switch(
            key: const Key('auto-check'),
            value: _autoCheck,
            onChanged: _setAutoCheck,
          ),
        ],
      ),
    );
  }
}
