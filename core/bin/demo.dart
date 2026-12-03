/// NoteCode 命令行演示程序。
///
/// 在本机运行，真实走一遍完整流程：
/// 建库 → 写 Markdown 笔记 → 解析/提取卡片候选 → 制卡 →
/// 卡组统计 → FSRS 复习 → 思维导图 → 多维表格 → 备份。
///
/// 运行方式：
///   dart run bin/demo.dart
library;

import 'dart:io';

import 'package:notecode_core/notecode_core.dart';
import 'package:path/path.dart' as p;

/// 内存版云存储（演示备份用，不真实联网）。
class _MemoryCloud implements CloudStorage {
  final Map<String, List<int>> store = {};

  @override
  Future<void> put(String key, List<int> bytes) async => store[key] = bytes;

  @override
  Future<List<int>?> get(String key) async => store[key];

  @override
  Future<void> delete(String key) async => store.remove(key);

  @override
  Future<List<String>> list(String prefix) async =>
      store.keys.where((k) => k.startsWith(prefix)).toList();
}

void _title(String s) {
  print('\n${'=' * 56}');
  print('  $s');
  print('${'=' * 56}');
}

Future<void> main(List<String> args) async {
  print('NoteCode 演示 —— 本地优先笔记的核心逻辑跑通');
  print('（数据全在 Markdown 文件里，下面每一步都是真实读写文件）\n');

  // 建一个临时演示库
  final demoRoot = await Directory.systemTemp.createTemp('notecode_demo_');
  final ws = Workspace(demoRoot.path);
  print('📁 已建演示库：${demoRoot.path}');

  // ── 1. 写笔记 ──
  _title('① 写一篇 Markdown 笔记');
  const noteContent = '''# 今日待办

## 上午
- [ ] 整理「==笔记选段制卡==」的交互稿
- [ ] 研究 FSRS 的 ==最优参数==
- [x] 回复邮件

参考 [[思源笔记]] 的交互，见 [[笔记-卡片联动设计]]。

> 每张卡片本质上就是笔记里的一段文本，改卡片即改原文。
''';
  final note = await ws.createNote('Notes/今日待办.md', body: noteContent);
  print('已写入：${note.path}');
  print('正文行数：${noteContent.split('\n').length} 行');

  // ── 2. 解析笔记，提取卡片候选 ──
  _title('② 解析 Markdown，提取卡片候选');
  final parsed = parseMarkdown(note.body);
  print('解析出 ${parsed.blocks.length} 个块');
  print('双向链接：${parsed.wikiLinks.join('、')}');
  print('待办数：${parsed.blocks.where((b) => b.type == BlockType.task).length}');
  print('卡片候选（高亮/挖空）：${parsed.candidates.length} 个');
  for (final c in parsed.candidates) {
    print('   · 「${c.inline.text}」');
  }

  // ── 3. 制作闪卡 ──
  _title('③ 制作闪卡（写进卡片索引）');
  final index = CardIndex();
  final scheduler = FsrsScheduler();
  for (var i = 0; i < parsed.candidates.length; i++) {
    final c = parsed.candidates[i];
    index.addCard(CardInfo(
      id: 'card-$i',
      type: CardType.cloze,
      deck: '默认',
      source: note.path,
      anchor: '$i',
    ));
    print('已制卡：card-$i（挖空「${c.inline.text}」，卡组=默认）');
  }
  await ws.writeCardIndex(index);
  print('卡片索引已保存到 .notecode/cards.json');

  // ── 4. 卡组统计 ──
  _title('④ 卡组统计');
  for (final deck in index.deckNames()) {
    final s = index.deckStats(deck);
    print('卡组「$deck」：新 ${s.newCount} · 学习 ${s.learningCount} · 待复习 ${s.reviewCount}');
  }

  // ── 5. FSRS 复习 ──
  _title('⑤ 用 FSRS 算法复习（评分四档）');
  final card = FsrsCard(id: 'card-0', state: CardState.newCard);
  print('一张新卡「serendipity」复习流程：');
  final log1 = scheduler.review(card, Rating.good);
  print('  第1次复习 → 评分「良好」：状态=${_stateName(log1.state)}，'
      '间隔=${log1.scheduledDays.toStringAsFixed(1)} 天，'
      '稳定性=${log1.card.stability.toStringAsFixed(2)}');
  final card2 = log1.card;
  final log2 = scheduler.review(card2, Rating.easy,
      now: DateTime.now().add(const Duration(days: 3)));
  print('  3天后复习 → 评分「简单」：状态=${_stateName(log2.state)}，'
      '间隔=${log2.scheduledDays.toStringAsFixed(1)} 天，'
      '稳定性=${log2.card.stability.toStringAsFixed(2)}');
  print('  （间隔随稳定性增长而变大——这就是间隔重复的记忆逻辑）');

  // ── 6. 思维导图 ──
  _title('⑥ 思维导图（幕布式大纲 + 挖空）');
  const mindMd = '- 产品知识\n'
      '  - 竞品分析\n'
      '  - 用户研究\n'
      '    - ==访谈法==\n'
      '  - ==需求文档==';
  final mind = MindMap.parse('产品知识', mindMd);
  print('导图「${mind.title}」，共 ${mind.nodes.length} 个节点');
  print('挖空 ${mind.clozeCount} 处：${mind.clozeTexts().join('、')}');
  print('整图可作为一张闪卡（挖空变填空）');

  // ── 7. 多维表格 ──
  _title('⑦ 多维表格（Notion 式）');
  final schema = DatabaseSchema(
    name: '读书清单',
    columns: [
      const Column(name: '书名', type: ColumnType.title),
      const Column(name: '状态', type: ColumnType.select, options: ['在读', '已读', '想读']),
      const Column(name: '评分', type: ColumnType.number),
    ],
    views: const [
      View(name: '表格', type: ViewType.table),
      View(name: '看板', type: ViewType.board, groupBy: '状态'),
    ],
  );
  print('表格「${schema.name}」，${schema.columns.length} 列');
  final rows = [
    DatabaseRow(path: 'a.md', values: {'书名': '设计中的设计', '状态': '在读', '评分': 4}),
    DatabaseRow(path: 'b.md', values: {'书名': '人类简史', '状态': '已读', '评分': 5}),
    DatabaseRow(path: 'c.md', values: {'书名': '置身事内', '状态': '在读', '评分': 4}),
  ];
  final groups = groupRowsByColumn(rows, schema.columns[1]);
  print('看板分组（按「状态」）：');
  for (final g in groups) {
    print('  「${g.name}」：${g.rows.map((r) => r.title).join('、')}');
  }

  // ── 8. 备份 ──
  _title('⑧ 备份（模拟云存储）');
  final cloud = _MemoryCloud();
  final backup = BackupManager(workspace: demoRoot.path, storage: cloud);
  final manifest = await backup.backup();
  print('已备份 ${manifest.entries.length} 个文件到「云」');
  for (final e in manifest.entries) {
    print('  · ${e.path}（${e.size} 字节）');
  }
  print('清单文件：manifest.json（含每文件 SHA 指纹，可增量/校验）');

  // ── 收尾 ──
  _title('演示结束');
  print('全部功能在本机真实跑通：');
  print('  笔记读写 · Markdown 解析 · 制卡 · FSRS 复习');
  print('  思维导图 · 多维表格 · 备份');
  print('\n演示库位置：${demoRoot.path}（可删除）');
}

String _stateName(CardState s) {
  switch (s) {
    case CardState.newCard:
      return '新卡';
    case CardState.learning:
      return '学习中';
    case CardState.review:
      return '复习';
    case CardState.relearning:
      return '重学';
  }
}
