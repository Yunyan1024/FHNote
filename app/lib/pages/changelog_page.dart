import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../changelog.dart';
import '../doc_version.dart';
import '../theme.dart';
import 'project_docs_page.dart';

/// 更新记录页：顶部是两份项目文档的版本号（F-109），中间按时间倒序展示公告，
/// 底部是「项目文档」入口（F-88）。
class ChangelogPage extends StatefulWidget {
  const ChangelogPage({super.key, this.loader});

  /// 文档读取方式（测试注入假文档；正式环境走 asset bundle）。
  final DocLoader? loader;

  @override
  State<ChangelogPage> createState() => _ChangelogPageState();
}

class _ChangelogPageState extends State<ChangelogPage> {
  /// 文档 key → 从正文里读到的版本号；还没读完时 key 不存在，读失败值为 null。
  final Map<String, String?> _docVersions = {};

  @override
  void initState() {
    super.initState();
    _loadVersions();
  }

  Future<void> _loadVersions() async {
    final load = widget.loader ?? rootBundle.loadString;
    for (final doc in kProjectDocs) {
      String? version;
      try {
        version = docVersionOf(doc.key, await load(doc.assetPath));
      } catch (_) {
        version = null; // 文档缺失也不影响看公告
      }
      if (!mounted) return;
      setState(() => _docVersions[doc.key] = version);
    }
  }

  /// 顶部「文档版本」：PRD / 开发计划各一枚 chip，显示版本号并可直接点开。
  Widget _docVersionSection(NoteColors colors) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '文档版本',
          key: const Key('changelog-doc-versions-title'),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: colors.text2,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final doc in kProjectDocs) _docChip(colors, doc)],
        ),
        const SizedBox(height: 6),
        Text(
          '点开直接看这一版的需求与计划原文',
          style: TextStyle(fontSize: 11.5, color: colors.text3),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _docChip(NoteColors colors, ProjectDoc doc) {
    final label = doc.key == 'prd' ? 'PRD' : '开发计划';
    final loaded = _docVersions.containsKey(doc.key);
    final version = _docVersions[doc.key];
    final text = loaded ? '$label ${version ?? '—'}' : '$label …';
    return Material(
      color: colors.elev,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: Key('doc-version-${doc.key}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ProjectDocViewerPage(doc: doc, loader: widget.loader),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border, width: 0.6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.article_outlined, size: 14, color: colors.accent2),
              const SizedBox(width: 6),
              Text(text, style: TextStyle(fontSize: 12.5, color: colors.text)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Scaffold(
      appBar: AppBar(title: const Text('更新记录')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _docVersionSection(colors),
          for (final e in kChangelog) _entry(colors, e),
          const SizedBox(height: 6),
          Text(
            '项目文档',
            key: const Key('changelog-docs-title'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.text2,
            ),
          ),
          const SizedBox(height: 10),
          ProjectDocList(colors: colors, loader: widget.loader),
        ],
      ),
    );
  }

  Widget _entry(NoteColors colors, ChangelogEntry e) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.elev,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'v${e.version}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colors.accent2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(e.date, style: TextStyle(fontSize: 12, color: colors.text3)),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in e.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('· ', style: TextStyle(color: colors.accent2)),
                  Expanded(
                    child: Text(
                      item,
                      style: TextStyle(fontSize: 13.5, height: 1.5, color: colors.text),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
