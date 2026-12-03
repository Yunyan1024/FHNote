/// 更新记录（changelog）。
///
/// 每次发版在顶部插入一条新记录，设置页「更新记录」据此展示公告，
/// 并通过「最后已读版本」判断是否有未读。
library;

/// 一条更新记录。
class ChangelogEntry {
  const ChangelogEntry({
    required this.version,
    required this.date,
    required this.items,
  });

  final String version;
  final String date;
  final List<String> items;
}

/// 更新记录（倒序，最新在前）。
const List<ChangelogEntry> kChangelog = [
  ChangelogEntry(version: '0.4.0', date: '2026-12-04', items: [
    '思维导图：自由画布（双指缩放/平移、拖拽气泡、点选改字、加粗/倾斜/删除线/高亮/增删节点、连线平滑、换颜色/形状、大纲⇄画布切换、位置样式持久化）',
    '存储位置：可自定义本地存储文件夹（目录浏览 + 手动输路径），新笔记写入选定目录，电脑 USB 可直读',
    '设置：新增「更新记录」页，未读版本红点提醒',
  ]),
  ChangelogEntry(version: '0.3.0', date: '2026-12-04', items: [
    '编辑器底部悬浮工具栏：撤销/重做/小标题/加粗/倾斜/删除线/高亮/行内代码/引用/链接/列表/待办/缩进/分割线，可自定义显示',
    '闪卡：可新建空卡组',
    '多维表格：手动加行加列、单选/多选/日期、筛选、排序、画廊视图',
  ]),
  ChangelogEntry(version: '0.2.0', date: '2026-12-04', items: [
    'UI 接入核心：真实文件树、笔记读写、高亮制卡、FSRS 复习、多维表格、思维导图大纲、OSS 备份',
  ]),
  ChangelogEntry(version: '0.1.0', date: '2026-12-04', items: [
    '首个 APK：核心逻辑（FSRS 调度 / Markdown 解析 / 文件存储 / 多维表格模型 / 备份）',
  ]),
];

/// 最新版本号（用于未读红点判断）。
String get latestChangelogVersion => kChangelog.first.version;
