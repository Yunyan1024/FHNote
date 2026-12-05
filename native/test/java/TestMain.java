// covers: G38 G36 G37 G34 G01 G02 G03 G04 G05 G06 G07 G08 G09 G10 G11 G12 G13 G14 G15 G16 G17 G18 G19 G20 G21 G22 G23 G24 G25 G26 G27 G28 G29 G30 G31 G32 G33 G35
import com.notecode.util.FusionExport;
import com.notecode.util.BackupPlan;
import com.notecode.util.Board;
import com.notecode.util.Base64Codec;
import com.notecode.util.BookmarkJson;
import com.notecode.util.Changelog;
import com.notecode.util.MdBlocks;
import com.notecode.util.MdTable;
import com.notecode.util.MediaJson;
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
import com.notecode.util.Radius;
import com.notecode.util.Viewport;
import com.notecode.util.Occlusion;
import com.notecode.util.MediaKind;
import com.notecode.util.Versions;
import com.notecode.util.Widths;
import com.notecode.util.CardFace;
import com.notecode.util.DocVersion;
import com.notecode.util.Order;
import com.notecode.util.OssSign;
import com.notecode.util.Zipper;
import com.notecode.util.Paths;
import com.notecode.util.Recent;
import com.notecode.util.Search;
import com.notecode.data.Entry;
import com.notecode.data.FileNoteRepository;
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
        // 软件已改名「方恒笔记」，根节点跟着变
        check("面包屑根目录", Paths.breadcrumb("").size() == 1
                && "\u65b9\u6052\u7b14\u8bb0".equals(Paths.breadcrumb("").get(0)[0]));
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

        // G12 追加：节点增删与外框（导图页的「加子节点 / 删除气泡 / 居中」都靠这几个）
        MindTree big = MindTree.parse("语文", "- 古诗\n  - 静夜思\n- 文言文\n");
        big.autoLayout(40, 40, 170, 56);
        MindTree.Node poem = big.find("古诗");
        MindTree.Node added = big.addChild(poem, "唐诗");
        check("新子节点挂在父节点下", poem.children.size() == 2
                && poem.children.get(1) == added);
        check("新子节点在父节点右侧下一行", added.x > poem.x && added.level == poem.level + 1);
        double[] span = big.bounds();
        check("外框覆盖到新节点", span != null && span[2] >= added.x && span[3] >= added.y);
        big.remove(poem);
        check("删节点连同子树", big.find("古诗") == null && big.find("静夜思") == null);
        check("删完兄弟节点还在", big.find("文言文") != null);
        check("根节点删不掉", big.remove(big.root) == null);

        // G36 圆角档位：全 App 的圆角都从这里取，越界要夹住
        check("圆角负值归零", Radius.of(-5f) == 0f);
        check("圆角原值保留", Radius.of(12f) == 12f);
        check("圆角夹到上限", Radius.of(60f) == Radius.MAX);
        check("胶囊取半高", Radius.pill(48) == 24f);
        check("卡片比输入框圆", Radius.CARD > Radius.FIELD);

        // G37 导图视图适配：小图不放大到糊脸、大图缩到下限、没测量就不动
        double[] mapBox = {40, 40, 380, 240};
        Viewport.Fit fit = Viewport.fit(mapBox, 156, 46, 1080, 1600, 60);
        check("小图按上限居中", fit != null && fit.scale == Viewport.MAX_SCALE);
        Viewport.Fit wide = Viewport.fit(new double[]{0, 0, 4000, 2000}, 156, 46, 1080, 1600, 60);
        check("大图缩到最小比例", wide.scale == Viewport.MIN_SCALE);
        check("视图没测量不出结果", Viewport.fit(mapBox, 156, 46, 0, 0, 60) == null);
        double bw = mapBox[2] + 156 - mapBox[0];
        double bh = mapBox[3] + 46 - mapBox[1];
        float left = (float) (mapBox[0] * fit.scale + fit.panX);
        float top = (float) (mapBox[1] * fit.scale + fit.panY);
        check("适配后整幅图在可视区内", left >= 0 && top >= 0
                && left + bw * fit.scale <= 1080 && top + bh * fit.scale <= 1600);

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


        // G19 首页搜索：标题命中优先 / 正文片段 / 忽略大小写 / 空查询
        Map<String, String> searchBodies = new LinkedHashMap<String, String>();
        searchBodies.put("数学/错题.md", "正文里也有三角形");
        searchBodies.put("三角形面积.md", "无关正文");
        List<Search.Hit> hits = Search.search(searchBodies, "三角形");
        check("搜索：命中两条", hits.size() == 2);
        check("搜索：标题命中排在前", hits.get(0).titleMatch && "三角形面积.md".equals(hits.get(0).path));
        check("搜索：正文片段带上下文", Search.snippetAround("前面的话，这里有勾股定理，后面的话", "勾股定理", 18).contains("勾股定理"));
        check("搜索：忽略大小写", Search.search(mapOf("a.md", "Hello FSRS"), "fsrs").size() == 1);
        check("搜索：空查询返回空", Search.search(mapOf("a.md", "x"), "   ").isEmpty());
        check("搜索：父目录", "语文".equals(Search.parentOf("语文/静夜思.md"))
                && "".equals(Search.parentOf("根.md")));

        // G20 最近打开：解析 / 写回 / 记账保留顺序
        Map<String, Long> times = Recent.parse("{\"a.md\":100,\"b.md\":200}");
        check("最近：解析两条", times.size() == 2 && times.get("b.md") == 200L);
        check("最近：写回可再解析", Recent.parse(Recent.toJson(times)).get("a.md") == 100L);
        Map<String, Long> touched = Recent.touch(times, "c.md", 300L, 2);
        check("最近：最新在最前", "c.md".equals(touched.keySet().iterator().next()));
        check("最近：最多保留 N 条", touched.size() == 2);

        // G21 文档版本：PRD 读「当前版本」，计划读一级标题
        check("版本：PRD", "v1.12".equals(DocVersion.prd("> 当前版本：v1.12　·　状态：正式\n\n## 1. 目标")));
        check("版本：计划", "v1.12".equals(DocVersion.plan("# NoteCode 开发计划（v1.12）\n\n## 1. 计划")));
        check("版本：读不到返回 null", DocVersion.prd("没有版本号") == null && DocVersion.plan("# 开发计划") == null);

        // G22 首页条目：真机布局的表格文件夹也拆成一行
        try {
            java.io.File tmp = java.io.File.createTempFile("notecode-home", "");
            tmp.delete();
            tmp.mkdirs();
            new java.io.File(tmp, "Databases/读书清单").mkdirs();
            writeFile(new java.io.File(tmp, "Databases/读书清单/_schema.md"), "---\nname: 读书清单\n---\n");
            new java.io.File(tmp, "Mindmaps").mkdirs();
            writeFile(new java.io.File(tmp, "Mindmaps/思路.md"), "# 思路");
            writeFile(new java.io.File(tmp, "笔记.md"), "正文");
            FileNoteRepository repo = new FileNoteRepository(tmp);
            List<Entry> home = repo.homeEntries();
            boolean hasDb = false;
            boolean hasMap = false;
            boolean hasNote = false;
            for (Entry e : home) {
                if (e.isDatabase() && "读书清单".equals(e.title)) hasDb = true;
                if (e.isMindmap() && "思路".equals(e.title)) hasMap = true;
                if ("笔记.md".equals(e.path)) hasNote = true;
            }
            check("首页：表格文件夹拆成一行", hasDb);
            check("首页：导图拆成一行", hasMap);
            check("首页：笔记原样保留", hasNote);
            check("首页：不再出现 Databases 文件夹", !hasByName(home, "Databases"));
        } catch (Exception e) {
            check("首页条目用例跑通（" + e + "）", false);
        }


        // G23 卡面：问答卡存在 anchor（正面|||背面），填空卡存在 anchor（==挖空==）
        check("问答卡：拼接与拆分", "面|||背".equals(CardFace.joinBasic("面", "背"))
                && "背".equals(CardFace.splitBasic("面|||背")[1]));
        CardInfo basic = new CardInfo();
        basic.type = "basic";
        basic.anchor = CardFace.joinBasic("1+1=?", "2");
        check("问答卡：正面", "1+1=?".equals(CardFace.front(basic, "")));
        check("问答卡：背面", "2".equals(CardFace.back(basic, "")));
        CardInfo cloze = new CardInfo();
        cloze.type = "cloze";
        cloze.anchor = "太阳从==东边==升起";
        check("填空卡：正面挖空", !CardFace.front(cloze, "").contains("东边"));
        check("填空卡：背面有答案", CardFace.back(cloze, "").contains("东边"));
        CardInfo legacy = new CardInfo();
        legacy.type = "cloze";
        legacy.source = "笔记.md";
        check("老卡片：仍从来源笔记取", CardFace.front(legacy, "# 标题\n正文").contains("标题"));

        // G24 顺序：解析 / 写回 / 应用 / 上移下移
        java.util.List<String> order = Order.parse("[\"b.md\",\"a.md\"]");
        check("顺序：解析两条", order.size() == 2 && "b.md".equals(order.get(0)));
        check("顺序：写回可再解析", "b.md".equals(Order.parse(Order.toJson(order)).get(0)));
        List<String> paths = new ArrayList<String>();
        paths.add("a.md");
        paths.add("c.md");
        paths.add("b.md");
        List<String> sorted = Order.apply(paths, order, new Order.KeyOf<String>() {
            @Override
            public String of(String item) {
                return item;
            }
        });
        check("顺序：按手动顺序排", "b.md".equals(sorted.get(0)) && "a.md".equals(sorted.get(1)));
        check("顺序：未登记的跟在后面", "c.md".equals(sorted.get(2)));
        check("顺序：上移", "c.md".equals(Order.move(paths, "c.md", -1).get(0)));

        // G38 首页分组：文件夹永远在笔记 / 导图 / 多维表上面（组内顺序不变）
        List<String> mixed = new ArrayList<String>();
        mixed.add("a.md");
        mixed.add("Databases/表格");
        mixed.add("文件夹");
        mixed.add("Mindmaps/导图.md");
        List<String> grouped = Order.groupFirst(mixed, new Order.Match<String>() {
            @Override
            public boolean test(String item) {
                return "文件夹".equals(item);
            }
        });
        check("分组：文件夹排最前", "文件夹".equals(grouped.get(0)));
        check("分组：文件相对顺序不变", "a.md".equals(grouped.get(1))
                && "Databases/表格".equals(grouped.get(2))
                && "Mindmaps/导图.md".equals(grouped.get(3)));
        check("分组：不丢条目", grouped.size() == mixed.size());
        List<String> allFolders = new ArrayList<String>();
        allFolders.add("甲");
        allFolders.add("乙");
        List<String> kept = Order.groupFirst(allFolders, new Order.Match<String>() {
            @Override
            public boolean test(String item) {
                return true;
            }
        });
        check("分组：全是文件夹时原样", kept.size() == 2 && "甲".equals(kept.get(0)));

        // G25 老 Notes/ 迁移到根目录
        try {
            java.io.File tmp2 = java.io.File.createTempFile("notecode-mig", "");
            tmp2.delete();
            tmp2.mkdirs();
            new java.io.File(tmp2, "Notes").mkdirs();
            writeFile(new java.io.File(tmp2, "Notes/老笔记.md"), "旧内容");
            writeFile(new java.io.File(tmp2, "老笔记.md"), "已有同名");
            FileNoteRepository repo2 = new FileNoteRepository(tmp2);
            check("迁移：搬到根目录", new java.io.File(tmp2, "老笔记 (2).md").exists()
                    && !new java.io.File(tmp2, "Notes/老笔记.md").exists());
            check("迁移：原同名文件不动", "已有同名".equals(repo2.read("老笔记.md")));
            check("迁移：Notes 目录清空后删掉", !new java.io.File(tmp2, "Notes").exists());
        } catch (Exception e) {
            check("迁移用例跑通（" + e + "）", false);
        }

        // G26 复习参数：期望回忆率越高，间隔越短
        double low = Fsrs.intervalForRetention(0.85, 10);
        double high = Fsrs.intervalForRetention(0.95, 10);
        check("复习参数：越高越短", high < low);
        check("复习参数：默认 90%", Math.abs(Fsrs.desiredRetention - 0.9) < 1e-9);


        // G27 块级改源文：预览就地编辑 / 上下移（保留中间空行）
        String src = "# 标题\n\n第一段\n\n第二段\n";
        List<String> raws27 = MdBlocks.raws(src);
        check("块：切出 3 块", raws27.size() == 3 && "# 标题".equals(raws27.get(0)));
        String replaced = MdBlocks.replace(src, 1, "改过的段落");
        check("块：替换只动那一块", replaced.contains("改过的段落")
                && replaced.contains("# 标题") && replaced.contains("第二段"));
        String moved = MdBlocks.move(src, 0, 1);
        check("块：上移下移交换顺序", moved.indexOf("第一段") < moved.indexOf("# 标题"));
        check("块：越界不动", MdBlocks.move(src, 0, -1).equals(src));
        String codeSrc = "```\ncode();\n```\n\n后面";
        check("块：代码块原文带围栏", MdBlocks.raws(codeSrc).get(0).startsWith("```"));
        check("块：移动后其余块还在", MdBlocks.move(src, 2, -1).contains("# 标题"));


        // G28 媒体侧车：宽度与 Live 配对两块都要写回，不能互相洗掉
        Map<String, Double> widths = new LinkedHashMap<String, Double>();
        widths.put("Attachments/a.jpg", 0.5);
        Map<String, String> live = new LinkedHashMap<String, String>();
        live.put("Attachments/a.jpg", "Attachments/a.mp4");
        String mediaJson = MediaJson.toJson(widths, live);
        check("媒体侧车：宽度写回", Math.abs(MediaJson.parseWidths(mediaJson).get("Attachments/a.jpg") - 0.5) < 1e-9);
        check("媒体侧车：Live 配对写回",
                "Attachments/a.mp4".equals(MediaJson.parseLive(mediaJson).get("Attachments/a.jpg")));
        check("媒体侧车：读坏数据不抛错", MediaJson.parseWidths("不是 json").isEmpty());

        // G29 视频书签：解析 / 追加去重按时间排 / 删除改名 / 时间文案
        Map<String, List<BookmarkJson.Item>> byUrl = BookmarkJson.parse(
                "{\"v.mp4\":[{\"timeMs\":9000,\"name\":\"结尾\"},{\"timeMs\":1000,\"name\":\"开场\"}]}");
        check("书签：解析两条", byUrl.get("v.mp4").size() == 2);
        check("书签：写回可再解析",
                BookmarkJson.parse(BookmarkJson.toJson(byUrl)).get("v.mp4").size() == 2);
        List<BookmarkJson.Item> list = BookmarkJson.add(byUrl.get("v.mp4"),
                new BookmarkJson.Item(5000, "中间"));
        check("书签：按时间升序", list.get(1).timeMs == 5000L);
        List<BookmarkJson.Item> dedup = BookmarkJson.add(list, new BookmarkJson.Item(5000, "改名"));
        check("书签：同一时间点只留一个", dedup.size() == 3 && "改名".equals(dedup.get(1).name));
        check("书签：删除", BookmarkJson.removeAt(list, 0).size() == 2);
        check("书签：改名", "开场白".equals(BookmarkJson.rename(list, 0, "开场白").get(0).name));
        check("书签：时间文案", "1:23".equals(new BookmarkJson.Item(83000, "x").label()));


        // G30 更新记录：按版本切节、条目、最新版本、未读判断
        String changeMd = "# 标题\n\n## 1.7.0 · 2026-12-05\n- 更新记录页\n- 未读红点\n\n## 1.6.0 · 2026-12-05\n- 写字笔\n";
        List<Changelog.Entry> versions = Changelog.parse(changeMd);
        check("更新记录：切出两版", versions.size() == 2);
        check("更新记录：版本与日期", "1.7.0".equals(versions.get(0).version)
                && "2026-12-05".equals(versions.get(0).date));
        check("更新记录：条目数", versions.get(0).items.size() == 2);
        check("更新记录：最新版本", "1.7.0".equals(Changelog.latest(versions)));
        check("更新记录：没看过算未读", Changelog.hasUnread(versions, null));
        check("更新记录：看过最新版不算未读", !Changelog.hasUnread(versions, "1.7.0"));
        check("更新记录：看过旧版仍算未读", Changelog.hasUnread(versions, "1.6.0"));
        check("更新记录：空内容不炸", Changelog.parse("").isEmpty() && !Changelog.hasUnread(Changelog.parse(""), null));

        // G35 文档表格：整块竖线才算表格、跳过分隔行、列宽按内容分
        String tableMd = "| 版本 | 日期 | 摘要 |\n|---|---|---|\n| v0.06 | 2026-12-05 | 淡入不闪屏 |";
        check("表格：整块竖线认成表格", MdTable.isTable(tableMd));
        check("表格：普通段落不误判", !MdTable.isTable("普通段落\n第二行"));
        check("表格：分隔行被跳过且拆出两行", MdTable.rows(tableMd).size() == 2);
        check("表格：单元格去掉首尾竖线与粗体标记",
                "v0.06".equals(MdTable.rows(tableMd).get(1)[0])
                        && "加粗".equals(MdTable.cells("| **加粗** | 普通 |")[0])
                        && "普通".equals(MdTable.cells("| **加粗** | 普通 |")[1]));
        int[] got = MdTable.distribute(new int[] {40, 300, 60}, 400, 50);
        int total = 0;
        for (int w : got) total += w;
        check("表格列宽：放得下就正好铺满可用宽度", total == 400);
        int[] tight = MdTable.distribute(new int[] {80, 600, 80}, 400, 44);
        int sum = 0;
        for (int w : tight) sum += w;
        check("表格列宽：放不下时只收最宽的列，短列不破保底",
                sum == 400 && tight[0] >= 44 && tight[2] >= 44 && tight[1] > tight[0]);
        int[] tiny = MdTable.distribute(new int[] {60, 60}, 400, 44);
        check("表格列宽：总宽小于可用时按比例放大", tiny[0] + tiny[1] == 400);

        check("表格：列宽按最长内容、下限 2",
                MdTable.weights(MdTable.rows(tableMd), 3)[2] >= 2);

        // G34 更新公告：每版挂 PRD / 开发计划，旧格式仍然兼容
        String docsMd = "## 0.02 · 2026-12-06\n@prd v0.02/PRD.md\n@plan v0.02/plan.md\n- 挂资料\n\n"
                + "## 0.01 · 2026-12-05\n- 老格式\n";
        List<Changelog.Entry> docEntries = Changelog.parse(docsMd);
        check("公告：本版挂上 PRD 与开发计划", "v0.02/PRD.md".equals(docEntries.get(0).prd)
                && "v0.02/plan.md".equals(docEntries.get(0).plan)
                && docEntries.get(0).hasDocs());
        check("公告：旧格式（没有文档标记）仍然兼容",
                docEntries.get(1).items.size() == 1 && !docEntries.get(1).hasDocs()
                        && docEntries.get(1).prd.isEmpty());
        check("公告：@prd/@plan 不算正文条目", docEntries.get(0).items.size() == 1);


        // G31 OSS 签名（V1）：Base64 / Content-MD5 / Date / StringToSign / HMAC-SHA1
        check("Base64：补齐", "YQ==".equals(Base64Codec.encode(new byte[] {'a'}))
                && "YWI=".equals(Base64Codec.encode(new byte[] {'a', 'b'})));
        try {
            check("Base64：整段", "YW55IGNhcm5hbCBwbGVhc3VyZS4=".equals(
                    Base64Codec.encode("any carnal pleasure.".getBytes("UTF-8"))));
            check("Content-MD5", "XUFAKrxLKna5cZ2REBfFkg==".equals(
                    OssSign.contentMd5("hello".getBytes("UTF-8"))));
        } catch (Exception e) {
            check("Base64/MD5 用例跑通（" + e + "）", false);
        }
        check("日期 RFC1123", "Thu, 01 Jan 1970 00:00:00 GMT".equals(OssSign.dateRfc1123(0)));
        check("资源路径", "/mybucket/notecode/backup.zip".equals(
                OssSign.canonicalResource("mybucket", "notecode/backup.zip")));
        check("待签字符串", "PUT\n\napplication/zip\nThu, 05 Dec 2026 09:00:00 GMT"
                        .equals(OssSign.stringToSign("PUT", "", "application/zip",
                                "Thu, 05 Dec 2026 09:00:00 GMT", "mybucket", "notecode/backup.zip")
                                .split("\n/")[0]));
        check("签名向量", "OSS ak:YU3gcdZgEzr+OJbd8jGpak2RkP8=".equals(
                OssSign.authorization("ak", "testsecret", "PUT", "", "application/zip",
                        "Thu, 05 Dec 2026 09:00:00 GMT", "mybucket", "notecode/backup.zip")));

        // G32 备份范围与 zip：默认不带附件、能原样解开、对象名带时间
        List<String> backupAll = new ArrayList<String>();
        backupAll.add("笔记.md");
        backupAll.add("语文/诗.md");
        backupAll.add(".notecode/cards.json");
        backupAll.add("Attachments/a.jpg");
        List<String> plain = BackupPlan.pick(backupAll, false);
        check("备份：默认只带笔记与元数据", plain.size() == 3 && !plain.contains("Attachments/a.jpg"));
        check("备份：勾了附件才带", BackupPlan.pick(backupAll, true).size() == 4);
        try {
            Map<String, byte[]> files = new LinkedHashMap<String, byte[]>();
            files.put("笔记.md", "正文".getBytes("UTF-8"));
            files.put(".notecode/cards.json", "{\"cards\":[]}".getBytes("UTF-8"));
            byte[] zip = Zipper.zip(files);
            Map<String, byte[]> unzipped = Zipper.unzip(zip);
            check("备份：zip 往返", unzipped.size() == 2
                    && "正文".equals(new String(unzipped.get("笔记.md"), "UTF-8")));
        } catch (Exception e) {
            check("备份：zip 用例跑通（" + e + "）", false);
        }
        check("备份：对象名按时间", Zipper.objectKey("notecode-backup", 0L).startsWith("notecode-backup/notecode-"));
        check("备份：空前缀不带斜杠", !Zipper.objectKey("", 0L).startsWith("/"));


        // G33 看板分组：按列值分组、空值放最后、单选列识别
        List<TestRow> boardRows = new ArrayList<TestRow>();
        boardRows.add(new TestRow("一", "进行中"));
        boardRows.add(new TestRow("二", "完成"));
        boardRows.add(new TestRow("三", "进行中"));
        boardRows.add(new TestRow("四", ""));
        List<Board.Group<TestRow>> groups = Board.groupBy(boardRows, "状态", "（未分组）");
        check("看板：切出三组", groups.size() == 3);
        check("看板：同值归一组", groups.get(0).rows.size() == 2);
        check("看板：未分组在最后", "（未分组）".equals(groups.get(2).name));
        check("看板：空行也算组内", groups.get(2).rows.size() == 1);
        check("看板：组名为列值", "进行中".equals(groups.get(0).name));
        List<String[]> cols = new ArrayList<String[]>();
        cols.add(new String[] {"标题", "title"});
        cols.add(new String[] {"状态", "select"});
        cols.add(new String[] {"标签", "multiSelect"});
        check("看板：默认取第一个单选列", "状态".equals(Board.firstSelectColumn(cols)));
        List<String[]> noSelect = new ArrayList<String[]>();
        noSelect.add(new String[] {"标题", "title"});
        check("看板：没有单选列返回空", "".equals(Board.firstSelectColumn(noSelect)));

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

    private static void writeFile(java.io.File f, String text) throws Exception {
        java.io.OutputStreamWriter w = new java.io.OutputStreamWriter(
                new java.io.FileOutputStream(f), "UTF-8");
        try {
            w.write(text);
        } finally {
            w.close();
        }
    }

    private static boolean hasByName(List<Entry> rows, String name) {
        for (Entry e : rows) {
            if (e.title != null && e.title.equals(name)) return true;
        }
        return false;
    }

    /** 看板测试用的行（只实现 RowLike）。 */
    private static final class TestRow implements com.notecode.util.DbQuery.RowLike {
        private final String title;
        private final Map<String, String> values = new LinkedHashMap<String, String>();

        TestRow(String title, String status) {
            this.title = title;
            values.put("状态", status);
        }

        @Override
        public String title() {
            return title;
        }

        @Override
        public Map<String, String> values() {
            return values;
        }
    }
}
