package com.notecode.docs;

import com.notecode.data.Entry;
import com.notecode.data.NoteRef;
import com.notecode.data.NoteRepository;
import com.notecode.util.Order;
import com.notecode.util.Search;
import com.notecode.util.Texts;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** 首页取数：手动顺序 / 全文搜索结果 / 最近打开（把逻辑从 Activity 里挪出来，保持文件行数）。 */
final class HomeData {
    private HomeData() {}

    /** 首页条目：先扁平化，再按 `order.json` 的手动顺序重排。 */
    static List<Entry> homeRows(NoteRepository repo) {
        List<Entry> rows = Order.apply(repo.homeEntries(), repo.order(),
                new Order.KeyOf<Entry>() {
                    @Override
                    public String of(Entry item) {
                        return item.path;
                    }
                });
        return HomeHead.filter(rows, "all") == rows ? rows : rows;
    }

    /** 目录或首页条目（带类型筛选）。 */
    static List<Entry> rows(NoteRepository repo, String dir, String filter) {
        List<Entry> base = dir.isEmpty() ? repo.homeEntries() : repo.entries(dir);
        if (dir.isEmpty()) {
            base = Order.apply(base, repo.order(), new Order.KeyOf<Entry>() {
                @Override
                public String of(Entry item) {
                    return item.path;
                }
            });
            // 首页规矩：不管手动顺序怎么排，文件夹永远在笔记 / 导图 / 多维表上面
            base = Order.groupFirst(base, FOLDERS_FIRST);
        }
        return HomeHead.filter(base, filter);
    }

    /** 文件夹优先（v0.15 用户要求：文件夹永远在最上面）。 */
    private static final Order.Match<Entry> FOLDERS_FIRST = new Order.Match<Entry>() {
        @Override
        public boolean test(Entry e) {
            return e.folder;
        }
    };

    /** 全文搜索：正文只读一次，之后复用。 */
    static List<Entry> searchRows(NoteRepository repo, Map<String, String> bodies,
            String query, String filter) {
        List<Entry> out = new ArrayList<Entry>();
        for (Search.Hit h : Search.search(bodies, query)) {
            if (!HomeHead.passes(filter, Entry.kindOf(h.path))) continue;
            out.add(Entry.hit(h.path, Texts.titleOf(h.path), h.snippet, 0L));
        }
        return out;
    }

    /** 第一次搜索才把全库正文读进内存。 */
    static Map<String, String> bodies(NoteRepository repo) {
        Map<String, String> out = new LinkedHashMap<String, String>();
        for (NoteRef r : repo.list()) {
            if (r.path.startsWith("Databases/") || r.path.startsWith("Mindmaps/")) continue;
            out.put(r.path, repo.read(r.path));
        }
        return out;
    }

    /** 最近打开：按 recent.json 时间倒序，最多 5 条，且必须是首页现有条目。 */
    static List<Entry> recentRows(NoteRepository repo) {
        final Map<String, Long> times = repo.recent();
        List<String> paths = new ArrayList<String>(times.keySet());
        Collections.sort(paths, new Comparator<String>() {
            @Override
            public int compare(String a, String b) {
                return Long.compare(times.get(b), times.get(a));
            }
        });
        Map<String, Entry> byPath = new LinkedHashMap<String, Entry>();
        for (Entry e : repo.homeEntries()) byPath.put(e.path, e);
        List<Entry> out = new ArrayList<Entry>();
        for (String p : paths) {
            Entry e = byPath.get(p);
            if (e != null) out.add(e);
            if (out.size() >= 5) break;
        }
        return out;
    }
}
