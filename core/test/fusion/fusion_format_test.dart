// covers: F-100 F-101 F-102
import 'package:notecode_core/notecode_core.dart';
import 'package:test/test.dart';

/// 融合前置（FriendCRM 约定 §4）：
///   F-100 导出 JSON 带 schema 号，能按 schema 分派
///   F-101 能读 Obsidian 风格嵌入 `![[路径|320]]`
///   F-102 时间统一 yyyy-MM-dd / yyyy-MM-dd HH:mm
void main() {
  group('F-100 导出 JSON', () {
    test('[F-100] 导出再解析，笔记 / 元数据 / 设置都不丢', () {
      final text = buildFusionExportJson(
        exportedAt: DateTime(2026, 12, 5, 9, 7),
        notes: {'b.md': '第二条', 'a/第一条.md': '# 标题'},
        meta: {'cards.json': '{"cards":[]}'},
        settings: {'theme': 'dark'},
      );
      final back = parseFusionExportJson(text);
      expect(back.schema, kFusionSchema);
      expect(back.app, 'notecode');
      expect(back.exportedAt, '2026-12-05 09:07');
      expect(back.notes.length, 2);
      expect(back.meta['cards.json'], '{"cards":[]}');
      expect(back.settings['theme'], 'dark');
    });

    test('[F-100] 笔记按路径排序后落盘（导入端才能稳定 diff）', () {
      final text = buildFusionExportJson(
        exportedAt: DateTime(2026, 1, 1),
        notes: {'z.md': 'z', 'a.md': 'a', 'm/n.md': 'n'},
      );
      final out = parseFusionExportJson(text);
      expect(out.notes.map((n) => n.path).toList(), ['a.md', 'm/n.md', 'z.md']);
    });

    test('[F-100] 不认识的 schema 直接拒绝（不许猜着读）', () {
      expect(
        () => parseFusionExportJson('{"schema": 99, "app": "notecode"}'),
        throwsFormatException,
      );
    });

    test('[F-100] 缺 schema / 不是对象都拒绝', () {
      expect(() => parseFusionExportJson('{"app":"x"}'), throwsFormatException);
      expect(() => parseFusionExportJson('[]'), throwsFormatException);
    });
  });

  group('F-102 时间格式', () {
    test('[F-102] 日期补零到 yyyy-MM-dd', () {
      expect(fmtFusionDate(DateTime(2026, 1, 5)), '2026-01-05');
      expect(fmtFusionDateTime(DateTime(2026, 1, 5, 8, 3)), '2026-01-05 08:03');
    });

    test('[F-102] 解析 yyyy-MM-dd，非法月日返回 null', () {
      final d = parseFusionDate('2026-12-05');
      expect(d, DateTime(2026, 12, 5));
      expect(parseFusionDate('2026-13-01'), isNull);
      expect(parseFusionDate('2026/12/05'), isNull);
    });
  });

  group('F-101 Obsidian 嵌入', () {
    test('[F-101] 行内 ![[路径|320]] 解析成媒体并带宽度', () {
      final inlines = parseInlines('看图 ![[media/a.jpg|320]] 结束');
      final media = inlines.firstWhere((i) => i.type == InlineType.media);
      expect(media.mediaUrl, 'media/a.jpg');
      expect(media.width, 320);
      expect(media.isVideo, isFalse);
    });

    test('[F-101] 不带宽度的嵌入宽度为 null', () {
      final media = parseInlines('![[media/a.png]]')
          .firstWhere((i) => i.type == InlineType.media);
      expect(media.mediaUrl, 'media/a.png');
      expect(media.width, isNull);
    });

    test('[F-101] 独占一行的嵌入是媒体块，且被记进媒体引用', () {
      final doc = parseMarkdown('今天\n\n![[media/b.jpg|240]]\n');
      final mediaBlock = doc.blocks.firstWhere(
        (b) => b.type == BlockType.media,
      );
      expect(mediaBlock.url, 'media/b.jpg');
      expect(
        doc.media.map((m) => m.url).toList(),
        contains('media/b.jpg'),
      );
    });

    test('[F-101] 普通 Markdown 图片语法不受影响', () {
      final media = parseInlines('![](Attachments/x.png)')
          .firstWhere((i) => i.type == InlineType.media);
      expect(media.mediaUrl, 'Attachments/x.png');
      expect(media.width, isNull);
    });
  });
}
