import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../theme.dart';
import '../widgets/doc_markdown.dart';

/// 读文档资源的方式（测试可注入，避免依赖真实 asset bundle）。
typedef DocLoader = Future<String> Function(String assetPath);

/// 项目文档入口（F-88）：PRD 与开发计划的只读浏览。
///
/// 内容来自 `app/assets/docs/`，由 `tool/sync_docs.mjs` 从仓库根单向复制，
/// 保证 App 里看到的和仓库里的是同一份。
const List<ProjectDoc> kProjectDocs = [
  ProjectDoc(
    key: 'prd',
    title: 'PRD 需求文档',
    assetPath: 'assets/docs/PRD.md',
    subtitle: '版本记录、需求原文、验收标准',
  ),
  ProjectDoc(
    key: 'plan',
    title: '开发计划',
    assetPath: 'assets/docs/DEVELOPMENT_PLAN.md',
    subtitle: '每版的拆解、验证方式与回滚方案',
  ),
];

/// 一份可浏览的项目文档。
class ProjectDoc {
  const ProjectDoc({
    required this.key,
    required this.title,
    required this.assetPath,
    required this.subtitle,
  });

  final String key;
  final String title;
  final String assetPath;
  final String subtitle;
}

/// 文档入口列表（嵌在「更新记录」页底部，也可单独放进别的页面）。
class ProjectDocList extends StatelessWidget {
  const ProjectDocList({super.key, required this.colors, this.loader});

  final NoteColors colors;
  final DocLoader? loader;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final doc in kProjectDocs)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: colors.elev,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                key: Key('doc-open-${doc.key}'),
                borderRadius: BorderRadius.circular(8),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ProjectDocViewerPage(doc: doc, loader: loader),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.article_outlined,
                        size: 20,
                        color: colors.accent2,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              doc.title,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: colors.text,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              doc.subtitle,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.text3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, size: 18, color: colors.text3),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Text(
          '这两份文档随 App 打包，内容取自仓库根目录，构建时同步。',
          style: TextStyle(fontSize: 11.5, color: colors.text3, height: 1.6),
        ),
      ],
    );
  }
}

/// 单篇文档阅读页：标题分级 + 表格 + 代码块，右上角「目录」可跳转。
class ProjectDocViewerPage extends StatefulWidget {
  const ProjectDocViewerPage({
    super.key,
    required this.doc,
    this.loader,
  });

  final ProjectDoc doc;
  final DocLoader? loader;

  @override
  State<ProjectDocViewerPage> createState() => _ProjectDocViewerPageState();
}

class _ProjectDocViewerPageState extends State<ProjectDocViewerPage> {
  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _keys = {};
  List<DocBlock> _blocks = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final text = await (widget.loader ?? rootBundle.loadString)(
        widget.doc.assetPath,
      );
      final blocks = parseDocBlocks(text);
      if (!mounted) return;
      setState(() {
        _blocks = blocks;
        for (var i = 0; i < blocks.length; i++) {
          _keys[i] = GlobalKey();
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  /// 目录条目：一到二级标题。
  List<({int index, DocBlock block})> get _toc => [
    for (var i = 0; i < _blocks.length; i++)
      if (_blocks[i].kind == DocBlockKind.heading && _blocks[i].level <= 2)
        (index: i, block: _blocks[i]),
  ];

  Future<void> _openToc() async {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    final entries = _toc;
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.72,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: Row(
                  children: [
                    Text(
                      '目录',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: colors.text,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${entries.length} 节',
                      style: TextStyle(fontSize: 11.5, color: colors.text3),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  children: [
                    for (final e in entries)
                      InkWell(
                        key: Key('toc-${e.index}'),
                        onTap: () => Navigator.pop(ctx, e.index),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            e.block.level == 2 ? 30 : 16,
                            9,
                            16,
                            9,
                          ),
                          child: Text(
                            e.block.text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: e.block.level == 1 ? 13.5 : 12.5,
                              fontWeight: e.block.level == 1
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: e.block.level == 1
                                  ? colors.text
                                  : colors.text2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    final ctx = _keys[picked]?.currentContext;
    if (ctx == null) return;
    await Scrollable.ensureVisible(
      ctx,
      duration: const Duration(milliseconds: 220),
      alignment: 0.02,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.doc.title),
        actions: [
          IconButton(
            key: const Key('doc-toc'),
            tooltip: '目录',
            icon: const Icon(Icons.list_alt),
            onPressed: _loading || _error != null ? null : _openToc,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  '打不开这份文档：$_error',
                  style: TextStyle(fontSize: 13, color: colors.bad),
                ),
              ),
            )
          : DocMarkdown(
              blocks: _blocks,
              colors: colors,
              blockKeys: _keys,
              controller: _scroll,
            ),
    );
  }
}
