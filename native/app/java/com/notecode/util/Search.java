package com.notecode.util;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;
import java.util.Map;

/**
 * 首页全文搜索（纯 JDK，对齐 Flutter 版 F-103）：标题命中优先，正文命中给带上下文的片段。
 * 只做「包含 + 忽略大小写」，不做分词 —— 自用笔记命中率够。
 */
public final class Search {
    private Search() {}

    /** 一条搜索结果。 */
    public static final class Hit {
        public final String path;
        public final boolean titleMatch;
        public final String snippet;

        Hit(String path, boolean titleMatch, String snippet) {
            this.path = path;
            this.titleMatch = titleMatch;
            this.snippet = snippet;
        }
    }

    /** 在 [bodies]（路径 → 正文）里搜 [query]；空查询返回空列表。 */
    public static List<Hit> search(Map<String, String> bodies, String query) {
        List<Hit> hits = new ArrayList<Hit>();
        String q = query == null ? "" : query.trim();
        if (q.isEmpty() || bodies == null) return hits;
        String lower = q.toLowerCase();
        for (Map.Entry<String, String> e : bodies.entrySet()) {
            String title = Texts.titleOf(e.getKey()).toLowerCase();
            boolean titleMatch = title.contains(lower);
            String snippet = snippetAround(e.getValue(), q, 18);
            if (!titleMatch && snippet.isEmpty()) continue;
            hits.add(new Hit(e.getKey(), titleMatch, snippet));
        }
        Collections.sort(hits, new Comparator<Hit>() {
            @Override
            public int compare(Hit a, Hit b) {
                if (a.titleMatch != b.titleMatch) return a.titleMatch ? -1 : 1;
                return a.path.compareTo(b.path);
            }
        });
        return hits;
    }

    /** 正文里包含 [query] 的一段上下文（前后各 [context] 字），首尾加省略号。 */
    public static String snippetAround(String body, String query, int context) {
        if (body == null || body.isEmpty() || query == null || query.isEmpty()) return "";
        String lower = body.toLowerCase();
        int idx = lower.indexOf(query.toLowerCase());
        if (idx < 0) return "";
        int start = Math.max(0, idx - context);
        int end = Math.min(body.length(), idx + query.length() + context);
        String text = body.substring(start, end).replace('\n', ' ').trim();
        if (start > 0) text = "…" + text;
        if (end < body.length()) text = text + "…";
        return text;
    }

    /** 路径的父目录（根目录返回空串）。 */
    public static String parentOf(String path) {
        if (path == null) return "";
        int i = path.lastIndexOf('/');
        return i < 0 ? "" : path.substring(0, i);
    }
}
