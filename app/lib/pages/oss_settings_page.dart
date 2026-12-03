import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../oss_client.dart';
import '../theme.dart';
import '../util.dart';

/// 阿里云 OSS 配置 + 备份 / 恢复。
class OssSettingsPage extends StatefulWidget {
  const OssSettingsPage({super.key, required this.state});

  final AppState state;

  @override
  State<OssSettingsPage> createState() => _OssSettingsPageState();
}

class _OssSettingsPageState extends State<OssSettingsPage> {
  final _endpoint = TextEditingController();
  final _region = TextEditingController();
  final _ak = TextEditingController();
  final _sk = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _endpoint.dispose();
    _region.dispose();
    _ak.dispose();
    _sk.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await widget.state.readPrefs();
    final cfg = OssConfig.fromJson(
      (prefs['oss'] as Map?)?.cast<String, dynamic>() ?? const {},
    );
    _endpoint.text = cfg.endpoint;
    _region.text = cfg.region;
    _ak.text = cfg.accessKeyId;
    _sk.text = cfg.accessKeySecret;
    if (mounted) setState(() {});
  }

  OssConfig _config() => OssConfig(
        endpoint: _endpoint.text.trim(),
        bucket: '',
        region: _region.text.trim(),
        accessKeyId: _ak.text.trim(),
        accessKeySecret: _sk.text.trim(),
      );

  Future<void> _save() async {
    final prefs = await widget.state.readPrefs();
    prefs['oss'] = _config().toJson();
    await widget.state.writePrefs(prefs);
    if (mounted) toast(context, 'OSS 配置已保存');
  }

  Future<void> _run(Future<void> Function() action, String doneMsg) async {
    if (!_config().isComplete) {
      toast(context, '请先填全配置再操作');
      return;
    }
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) toast(context, doneMsg);
    } catch (e) {
      if (mounted) toast(context, '操作失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backup() async {
    final manager = nc.BackupManager(
      workspace: widget.state.ws.rootPath,
      storage: OssStorage(_config()),
    );
    await _run(() async {
      await manager.backup();
    }, '备份完成');
  }

  Future<void> _restore() async {
    final ok = await confirm(
      context,
      '从云端恢复',
      '会用云端备份覆盖本地文件，确定吗？',
    );
    if (!ok) return;
    final manager = nc.BackupManager(
      workspace: widget.state.ws.rootPath,
      storage: OssStorage(_config()),
    );
    await _run(() async {
      await manager.restore();
    }, '恢复完成');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Scaffold(
      appBar: AppBar(title: const Text('阿里云 OSS')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _hint(colors),
          const SizedBox(height: 12),
          _field(_endpoint, 'Endpoint（S3 兼容地址）',
              'https://你的bucket.s3.oss-cn-hangzhou.aliyuncs.com'),
          _field(_region, 'Region', 'oss-cn-hangzhou'),
          _field(_ak, 'AccessKey ID', ''),
          _field(_sk, 'AccessKey Secret', '', obscure: true),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: const Text('保存配置'),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : _backup,
                  child: const Text('立即备份'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy ? null : _restore,
                  child: const Text('从云端恢复'),
                ),
              ),
            ],
          ),
          if (_busy) ...[
            const SizedBox(height: 16),
            const Center(child: CircularProgressIndicator()),
          ],
        ],
      ),
    );
  }

  Widget _hint(NoteColors colors) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.elev,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Text(
        '把阿里云 OSS 的访问信息填进来即可备份。Endpoint 用 S3 兼容地址（桶名.s3.地域.aliyuncs.com）。AccessKey 可在阿里云控制台的 AccessKey 管理里创建。',
        style: TextStyle(fontSize: 12.5, color: colors.text2, height: 1.5),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String hint, {
    bool obscure = false,
  }) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        style: TextStyle(color: colors.text, fontSize: 14),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          hintStyle: TextStyle(color: colors.text3, fontSize: 12),
          border: OutlineInputBorder(),
        ),
      ),
    );
  }
}
