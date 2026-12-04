// covers: G01 G02 G03 G04 G05 G06 G07 G08 G09 G10 G11 G12 G13 G14 G15 G16 G17 G18
import com.notecode.util.FusionExport;
import com.notecode.util.Markdown;
import com.notecode.data.CardInfo;
import com.notecode.util.Attachments;
import com.notecode.util.CardQuery;
import com.notecode.util.Cloze;
import com.notecode.util.DbQuery;
import com.notecode.util.DbSchema;
import com.notecode.util.FrontMatter;
import com.notecode.util.Fsrs;
import com.notecode.util.MdEdit;
import com.notecode.util.MindTree;
import com.notecode.util.Occlusion;
import com.notecode.util.MediaKind;
import com.notecode.util.Versions;
import com.notecode.util.Widths;
import com.notecode.util.Paths;
import com.notecode.util.Texts;

import java.util.ArrayList;
import java.util.Calendar;
import java.util.Date;
import java.util.GregorianCalendar;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.Set;
import java.util.List;
import java.util.Map;

/** 纯逻辑自测（不碰 android.jar，可在 JDK 上直接跑）。 */
public final class TestMain {
    private static int passed = 0;
    private static int failed = 0;

    private static void check(String name, boolean ok) {
        if (ok) {
            passed++;
            System.out.println("  ✓ " + name);
        } else {
            failed++;
            System.out.println("  ✗ " + name);
        }
    }

    public static void main(String[] args) {
        Date d = new GregorianCalendar(2026, Calendar.DECEMBER, 5, 8, 6).getTime();

        // G02 时间格式（融合约定 §4）
        check("日期 yyyy-MM-dd", "2026-12-05".equals(Texts.date(d)));
        check("日期时间 yyyy-MM-dd HH:mm", "2026-12-05 08:06".equals(Texts.dateTime(d)));
        check("解析合法日期", Texts.parseDate("2026-12-05") != null);
        check("拒绝非法日期", Texts.parseDate("2026/12/05") == null);

        // G01 标题与预览（文档列表的数据来源）
        check("标题去掉 .md", "笔记".equals(Texts.titleOf("a/笔记.md")));
        check("预览取第一个标题", "标题".equals(Texts.firstLine("\n# 标题\n正文")));
        check("预览回退第一行", "正文".equals(Texts.firstLine("\n正文\n# 标题")));

        // G03 融合导出 JSON
        Map<String, String> notes = new LinkedHashMap<String, String>();
        notes.put("b.md", "第二条");
        notes.put("a.md", "第一条");
        Map<String, String> meta = new LinkedHashMap<String, String>();
        meta.put("cards.json", "{\"cards\":[]}");
        Map<String, String> settings = new LinkedHashMap<String, String>();
        settings.put("theme", "dark");
        String json = FusionExport.build(d, notes, meta, settings);
        check("schema 号", json.contains("\"schema\": 1"));
        check("app 标识", json.contains("\"app\": \"notecode\""));
        check("导出时间格式", json.contains("\"exported_at\": \"2026-12-05 08:06\""));
        check("笔记按路径排序", json.indexOf("\"a.md\"") < json.indexOf("\"b.md\""));
        check("元数据原样嵌入", json.contains("\"cards.json\": {\"cards\":[]}"));
        check("设置项带出", json.contains("\"theme\": \"dark\""));
        check("正文转义换行", FusionExport.build(d, mapOf("x.md", "a\nb"), empty(), empty())
                .contains("a\\nb"));

        // G04 Markdown 块解析（预览用）
        List<Markdown.Block> bs = Markdown.parse(
                "# 大标题\n\n## 小标题\n\n第一行\n第二行\n\n- 列表项\n- [x] 做完了\n"
                        + "> 引用一\n> 引用二\n\n```\ncode here\n```\n\n---\n\n![[media/a.jpg|320]]\n");
        check("标题层级", bs.get(0).kind == Markdown.Kind.HEADING && bs.get(0).level == 1
                && "大标题".equals(bs.get(0).text));
        check("二级标题", bs.get(1).level == 2 && "小标题".equals(bs.get(1).text));
        check("段落合并连续行", bs.get(2).kind == Markdown.Kind.PARAGRAPH
                && "第一行 第二行".equals(bs.get(2).text));
        check("列表项", bs.get(3).kind == Markdown.Kind.LIST && "列表项".equals(bs.get(3).text));
        check("待办勾选", bs.get(4).kind == Markdown.Kind.TODO && bs.get(4).checked
                && "做完了".equals(bs.get(4).text));
        check("引用合并", bs.get(5).kind == Markdown.Kind.QUOTE
                && "引用一 引用二".equals(bs.get(5).text));
        check("代码块原样", bs.get(6).kind == Markdown.Kind.CODE
                && bs.get(6).text.contains("code here"));
        check("分割线", bs.get(7).kind == Markdown.Kind.HR);
        check("Obsidian 嵌入取路径", bs.get(8).kind == Markdown.Kind.MEDIA
                && "media/a.jpg".equals(bs.get(8).url));

        // G05 多选批量：路径工具与重名规则
        check("取父目录", "a/b".equals(Paths.parent("a/b/c.md")));
        check("根目录的父是空", "".equals(Paths.parent("x.md")));
        check("取文件名", "c.md".equals(Paths.name("a/b/c.md")));
        check("拼接目录", "a/b.md".equals(Paths.join("a", "b.md")));
        check("根目录不加斜杠", "b.md".equals(Paths.join("", "b.md")));
        Set<String> existing = new HashSet<String>();
        existing.add("笔记.md");
        check("重名加序号", "笔记 (2).md".equals(Paths.uniqueName(existing, "笔记.md")));
        existing.add("笔记 (2).md");
        check("重名继续加序号", "笔记 (3).md".equals(Paths.uniqueName(existing, "笔记.md")));
        check("不重名原样返回", "新笔记.md".equals(Paths.uniqueName(existing, "新笔记.md")));

        // G06 面包屑：根目录只有一段，逐级拼接
        check("面包屑根目录", Paths.breadcrumb("").size() == 1
                && "NoteCode".equals(Paths.breadcrumb("").get(0)[0]));
        check("面包屑两级", Paths.breadcrumb("语文/古诗").size() == 3);
        check("面包屑路径拼接", "语文/古诗".equals(Paths.breadcrumb("语文/古诗").get(2)[1]));

        // G07 编辑操作（工具栏）：包裹选区 / 行前缀可切换 / 插入
        MdEdit.Result wrap = MdEdit.wrap("你好", 0, 2, "**", "**");
        check("包住选区", "**你好**".equals(wrap.text));
        MdEdit.Result caret = MdEdit.wrap("abc", 1, 1, "*", "*");
        check("无选区插入空标记", "a**bc".equals(caret.text) && caret.start == 2);
        MdEdit.Result bold = MdEdit.linePrefix("正文", 0, "# ");
        check("加标题", "# 正文".equals(bold.text));
        MdEdit.Result unbold = MdEdit.linePrefix("# 正文", 0, "# ");
        check("再点一次取消标题", "正文".equals(unbold.text));
        MdEdit.Result ins = MdEdit.insert("ab", 1, "\n---\n");
        check("插入分割线", "a\n---\nb".equals(ins.text));
        check("标题前缀", "# ".equals(MdEdit.heading(1)) && "### ".equals(MdEdit.heading(3)));
        check("零级标题为空", "".equals(MdEdit.heading(0)));

        // G08 FSRS-5 调度（与 Flutter 版同参数同公式）
        long now = 1765000000000L;
        Fsrs.Card fresh = new Fsrs.Card("c1");
        Fsrs.Card good = Fsrs.review(fresh, Fsrs.GOOD, now);
        check("新卡评 Good 直接毕业", good.state == Fsrs.STATE_REVIEW && good.reps == 1);
        check("新卡 Good 初始稳定性 = w[2]", Math.abs(good.stability - Fsrs.W[2]) < 1e-9);
        check("初始难度在 1..10", good.difficulty >= 1 && good.difficulty <= 10);
        check("到期时间在未来", good.due > now);
        Fsrs.Card again = Fsrs.review(fresh, Fsrs.AGAIN, now);
        check("新卡评 Again 进学习", again.state == Fsrs.STATE_LEARNING);
        Fsrs.Card again2 = Fsrs.review(good, Fsrs.AGAIN, now + 3L * 24 * 3600 * 1000);
        check("复习时 Again 计 lapse", again2.lapses == 1
                && again2.state == Fsrs.STATE_RELEARNING);
        Fsrs.Card hard = Fsrs.review(good, Fsrs.HARD, now + 3L * 24 * 3600 * 1000);
        Fsrs.Card easy = Fsrs.review(good, Fsrs.EASY, now + 3L * 24 * 3600 * 1000);
        Fsrs.Card good2 = Fsrs.review(good, Fsrs.GOOD, now + 3L * 24 * 3600 * 1000);
        check("Hard 间隔 ≤ Good ≤ Easy", hard.scheduledDays <= good2.scheduledDays
                && good2.scheduledDays <= easy.scheduledDays);
        check("复习成功稳定性上升", good2.stability > good.stability);
        check("遗忘曲线 R(0,S)=1", Math.abs(Fsrs.retrievability(0, 10) - 1.0) < 1e-9);
        check("R(S,S)≈0.9", Math.abs(Fsrs.retrievability(10, 10) - 0.9) < 1e-6);
        check("不改动传入的卡", fresh.state == Fsrs.STATE_NEW && fresh.reps == 0);

        // G09 挖空：正面遮住答案、背面还原
        check("取出挖空答案", Cloze.answers("a ==X== b ==Y==").size() == 2);
        check("正面遮住", "a ▢▢▢ b".equals(Cloze.front("a ==X== b")));
        check("背面去掉标记", "a X b".equals(Cloze.back("a ==X== b")));
        check("没有挖空就不算卡", !Cloze.hasCloze("普通正文"));

        // G10 卡片管理器查询：搜索 / 状态筛选 / 暂停排最后
        CardInfo c1 = new CardInfo();
        c1.id = "1";
        c1.source = "语文/静夜思.md";
        c1.deck = "语文";
        c1.state = "newCard";
        CardInfo c2 = new CardInfo();
        c2.id = "2";
        c2.source = "英语/单词.md";
        c2.deck = "英语";
        c2.state = "review";
        c2.due = "2026-01-01T00:00:00.000";
        c2.suspended = true;
        List<CardInfo> all = new ArrayList<CardInfo>();
        all.add(c2);
        all.add(c1);
        check("搜索命中来源", CardQuery.query(all, "静夜", "").size() == 1);
        check("搜索命中卡组", CardQuery.query(all, "英语", "").size() == 1);
        check("空搜索不过滤", CardQuery.query(all, "", "").size() == 2);
        check("状态筛选新卡", CardQuery.query(all, "", CardQuery.NEW).size() == 1);
        check("暂停卡不进普通筛选", CardQuery.query(all, "", CardQuery.REVIEW).isEmpty());
        check("暂停筛选单独看", CardQuery.query(all, "", CardQuery.SUSPENDED).size() == 1);
        check("暂停排最后", CardQuery.sortByDue(all).get(1).id.equals("2"));

        // G11 多维表格：frontmatter 往返 + schema 解析
        java.util.LinkedHashMap<String, String> props = new java.util.LinkedHashMap<String, String>();
        props.put("书名", "三体");
        props.put("评分", "9");
        String file = FrontMatter.file(props, "正文");
        java.util.Map<String, String> back = FrontMatter.parse(file);
        check("frontmatter 往返", "三体".equals(back.get("书名")) && "9".equals(back.get("评分")));
        check("正文单独取出", "正文".equals(FrontMatter.body(file)));
        String schemaText = "---\ntype: database\nname: 读书清单\ncolumns:\n"
                + "  - { name: 书名, type: title }\n"
                + "  - { name: 状态, type: select, options: [未读, 在读, 读完] }\n---\n";
        DbSchema.Table table = DbSchema.parse(schemaText);
        check("解析表名", "读书清单".equals(table.name));
        check("解析列数", table.columns.size() == 2);
        check("标题列", "书名".equals(table.titleColumn()));
        check("单选选项", table.columns.get(1).options.size() == 3);

        // G12 导图：大纲解析 / 还原 / 自动布局
        MindTree tree = MindTree.parse("语文", "- 古诗\n  - 静夜思\n- 文言文\n");
        check("导图顶层节点数", tree.root.children.size() == 2);
        check("导图嵌套子节点", tree.root.children.get(0).children.size() == 1);
        check("导图节点层级", tree.root.children.get(0).children.get(0).level == 1);
        String outline = tree.toMarkdown();
        check("大纲可以写回", outline.contains("- 古诗") && outline.contains("  - 静夜思"));
        MindTree roundTrip = MindTree.parse("语文", outline);
        check("往返结构不变", roundTrip.root.children.size() == 2
                && roundTrip.root.children.get(0).children.size() == 1);
        tree.autoLayout(40, 40, 170, 56);
        check("自动布局给坐标", tree.root.children.get(0).x > tree.root.x);
        check("按文本找节点", tree.find("静夜思") != null);

        // G13 附件扫描：谁在用 / 孤儿 / 占用 / 大小格式
        java.util.Set<String> atts = new java.util.LinkedHashSet<String>();
        atts.add("Attachments/a.png");
        atts.add("Attachments/orphan.png");
        java.util.Map<String, String> bodies = new java.util.LinkedHashMap<String, String>();
        bodies.put("笔记.md", "看图 ![](Attachments/a.png) 结束");
        java.util.Map<String, Long> sizes = new java.util.LinkedHashMap<String, Long>();
        sizes.put("Attachments/a.png", 2048L);
        sizes.put("Attachments/orphan.png", 1024L * 1024L);
        java.util.List<Attachments.Stat> stats = Attachments.scan(atts, bodies, sizes);
        check("附件统计条数", stats.size() == 2);
        check("被引用识别", Attachments.orphans(stats).size() == 1
                && "Attachments/orphan.png".equals(Attachments.orphans(stats).get(0).rel));
        check("总占用", Attachments.totalBytes(stats) == 2048L + 1024L * 1024L);
        check("大小格式 KB", "2 KB".equals(Attachments.humanSize(2048)));
        check("大小格式 MB", "1.0 MB".equals(Attachments.humanSize(1024 * 1024)));
        check("正文引用提取", Attachments.referencedIn("![](Attachments/x.png)").contains("Attachments/x.png"));

        // G14 遮挡框：视图坐标归一化、存取格式、面积过滤
        Occlusion box = Occlusion.fromPoints(100, 50, 300, 150, 400, 200);
        check("遮挡框归一化", Math.abs(box.x - 0.25f) < 1e-6
                && Math.abs(box.w - 0.5f) < 1e-6 && Math.abs(box.h - 0.5f) < 1e-6);
        check("反向拖动也归一化", Math.abs(Occlusion.fromPoints(300, 150, 100, 50, 400, 200).x
                - 0.25f) < 1e-6);
        Occlusion parsed = Occlusion.parse(box.format());
        check("遮挡框存取往返", parsed != null && Math.abs(parsed.w - 0.5f) < 1e-4);
        check("非法文本返回 null", Occlusion.parse("1,2,3") == null);
        check("太小的框不算", !Occlusion.fromPoints(10, 10, 11, 11, 400, 200).isUsable());
        check("正常框可用", Occlusion.fromPoints(0, 0, 100, 100, 400, 200).isUsable());

        // G15 版本比较（检查更新用）
        check("版本号规范化", "0.9.9".equals(Versions.normalize("v0.9.9+18")));
        check("按数字比较而不是字符串", Versions.compare("0.10.0", "0.9.9") > 0);
        check("同版本为 0", Versions.compare("1.0", "1.0.0") == 0);
        check("旧版本为负", Versions.compare("0.9.8", "0.9.9") < 0);
        check("带 v 前缀也能比", Versions.compare("v0.9.9", "0.9.8") > 0);

        // G16 媒体类型判定（预览里图片直接画、视频点开播放）
        check("识别视频", MediaKind.isVideo("Attachments/a.mp4") && MediaKind.isVideo("x.MOV"));
        check("识别图片", MediaKind.isImage("Attachments/a.JPG") && MediaKind.isImage("b.png"));
        check("视频不算图片", !MediaKind.isImage("a.mp4") && !MediaKind.isVideo("a.png"));
        check("其他类型", "file".equals(MediaKind.label("a.pdf")));

        // G17 表格查询：关键字过滤 + 按列排序
        class FakeRow implements DbQuery.RowLike {
            final String t;
            final java.util.Map<String, String> v = new java.util.LinkedHashMap<String, String>();

            FakeRow(String t, String n, String score) {
                this.t = t;
                v.put("书名", t);
                v.put("评分", score);
                v.put("状态", n);
            }

            @Override
            public String title() {
                return t;
            }

            @Override
            public java.util.Map<String, String> values() {
                return v;
            }
        }
        java.util.List<FakeRow> rows = new ArrayList<FakeRow>();
        rows.add(new FakeRow("三体", "读完", "9"));
        rows.add(new FakeRow("活着", "在读", "10"));
        check("关键字命中标题", DbQuery.filter(rows, "三体").size() == 1);
        check("关键字命中别的列", DbQuery.filter(rows, "在读").size() == 1);
        check("空关键字不过滤", DbQuery.filter(rows, "").size() == 2);
        check("数字列按数值排序", "活着".equals(
                DbQuery.sortBy(rows, "评分", true, false).get(1).title()));
        check("倒序", "活着".equals(
                DbQuery.sortBy(rows, "评分", true, true).get(0).title()));
        // 按字典序：三(U+4E09) < 活(U+6D3B)，升序第二个是「活着」
        check("文本列排序", "活着".equals(
                DbQuery.sortBy(rows, "书名", false, false).get(1).title()));

        // G18 图片宽度比例：夹紧 / 百分比 / 解析
        check("宽度下限", Math.abs(Widths.clamp(0.05) - 0.2) < 1e-9);
        check("宽度上限", Math.abs(Widths.clamp(0.9) - 0.9) < 1e-9);
        check("百分比文案", "50%".equals(Widths.percent(0.5)));
        check("解析百分比", Math.abs(Widths.parse("75%") - 0.75) < 1e-9);
        check("解析裸数字当百分比", Math.abs(Widths.parse("50") - 0.5) < 1e-9);
        check("非法值回退铺满", Math.abs(Widths.parse("abc") - 1.0) < 1e-9);

        System.out.println();
        System.out.println(passed + " passed, " + failed + " failed");
        if (failed > 0) System.exit(1);
    }

    private static Map<String, String> mapOf(String k, String v) {
        Map<String, String> m = new LinkedHashMap<String, String>();
        m.put(k, v);
        return m;
    }

    private static Map<String, String> empty() {
        return new LinkedHashMap<String, String>();
    }
}
