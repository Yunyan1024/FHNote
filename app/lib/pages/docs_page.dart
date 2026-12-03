import 'package:flutter/material.dart';

import '../theme.dart';
import 'editor_page.dart';

/// 文档页 —— 文件树主页（对应 PRD §7.1）。
///
/// 第一版聚焦 UI 结构与交互：搜索框 + 文件树（文件夹展开/类型图标/数量标签）。
/// 数据源由上层注入（真实文件树通过 core 的 Workspace 提供，这里用示例数据渲染）。
class DocsPage extends StatelessWidget {
  const DocsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return Scaffold(
      appBar: AppBar(
        title: const Text('NoteCode'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 搜索框
          _SearchField(colors: colors),
          const SizedBox(height: 14),
          // 文件树
          _TreeCard(
            colors: colors,
            children: [
              const _TreeRow(
                icon: Icons.folder,
                name: 'NoteCode',
                trailing: '6',
                isFolder: true,
                expanded: true,
              ),
              const _TreeRow(
                icon: Icons.folder,
                name: '学习笔记',
                trailing: '2',
                indent: 1,
                isFolder: true,
                expanded: true,
              ),
              _TreeRow(
                icon: Icons.description_outlined,
                name: 'Flutter 状态管理',
                indent: 2,
                onTap: () => _openNote(context, 'Flutter 状态管理'),
              ),
              _TreeRow(
                icon: Icons.description_outlined,
                name: 'FSRS 算法笔记',
                indent: 2,
                onTap: () => _openNote(context, 'FSRS 算法笔记'),
              ),
              const _TreeRow(
                icon: Icons.folder,
                name: '生活',
                trailing: '1',
                indent: 1,
                isFolder: true,
              ),
              _TreeRow(
                icon: Icons.table_chart_outlined,
                name: '读书清单',
                trailing: '表格',
                indent: 1,
                onTap: () => _openNote(context, '读书清单'),
              ),
              _TreeRow(
                icon: Icons.hub_outlined,
                name: '产品知识',
                trailing: '导图',
                indent: 1,
                onTap: () => _openNote(context, '产品知识'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openNote(BuildContext context, String title) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => EditorPage(title: title)),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.colors});

  final NoteColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: colors.elev,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        children: [
          Icon(Icons.search, size: 16, color: colors.text3),
          const SizedBox(width: 8),
          Text('搜索…', style: TextStyle(color: colors.text3, fontSize: 13.5)),
        ],
      ),
    );
  }
}

class _TreeCard extends StatelessWidget {
  const _TreeCard({required this.colors, required this.children});

  final NoteColors colors;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.elev,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Column(children: children),
    );
  }
}

class _TreeRow extends StatelessWidget {
  const _TreeRow({
    required this.icon,
    required this.name,
    this.trailing,
    this.indent = 0,
    this.isFolder = false,
    this.expanded = false,
    this.onTap,
  });

  final IconData icon;
  final String name;
  final String? trailing;
  final int indent;
  final bool isFolder;
  final bool expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).brightness == Brightness.dark
        ? NoteTheme.darkColors
        : NoteTheme.lightColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: EdgeInsets.only(
          left: 10.0 + indent * 20.0,
          right: 10,
          top: 9,
          bottom: 9,
        ),
        child: Row(
          children: [
            if (isFolder)
              Icon(
                expanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_right,
                size: 15,
                color: colors.text3,
              )
            else
              const SizedBox(width: 15),
            const SizedBox(width: 8),
            Icon(icon, size: 18, color: colors.text3),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                name,
                style: TextStyle(fontSize: 14, color: colors.text),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (trailing != null)
              Text(
                trailing!,
                style: TextStyle(fontSize: 11.5, color: colors.text3),
              ),
          ],
        ),
      ),
    );
  }
}
