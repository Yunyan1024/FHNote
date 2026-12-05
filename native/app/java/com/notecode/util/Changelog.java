package com.notecode.util;

import java.util.ArrayList;
import java.util.List;

/**
 * 更新记录（`assets/docs/changelog.md`）解析：`## 0.01 · 2026-12-05` 开一节，
 * 下面 `- ` 开头的是这一版的内容，`@prd 路径` / `@plan 路径` 挂上这一版对应的
 * PRD 与开发计划（点进去是随包冻结的快照）。纯 JDK，方便在 JVM 上跑断言。
 */
public final class Changelog {
    private Changelog() {}

    /** 一版公告。 */
    public static final class Entry {
        public final String version;
        public final String date;
        public final List<String> items = new ArrayList<String>();
        /** 这一版的 PRD / 开发计划（assets/docs 下的相对路径，空串表示没有）。 */
        public String prd = "";
        public String plan = "";

        Entry(String version, String date) {
            this.version = version;
            this.date = date;
        }

        public boolean hasDocs() {
            return !prd.isEmpty() || !plan.isEmpty();
        }
    }

    public static List<Entry> parse(String markdown) {
        List<Entry> out = new ArrayList<Entry>();
        if (markdown == null) return out;
        Entry current = null;
        for (String raw : markdown.split("\n")) {
            String line = raw.trim();
            if (line.startsWith("## ")) {
                String rest = line.substring(3).trim();
                String version = rest;
                String date = "";
                int dot = rest.indexOf('·');
                if (dot > 0) {
                    version = rest.substring(0, dot).trim();
                    date = rest.substring(dot + 1).trim();
                }
                current = new Entry(version, date);
                out.add(current);
            } else if (current == null) {
                continue;
            } else if (line.startsWith("@prd ")) {
                current.prd = line.substring(5).trim();
            } else if (line.startsWith("@plan ")) {
                current.plan = line.substring(6).trim();
            } else if (line.startsWith("- ") || line.startsWith("* ")) {
                current.items.add(line.substring(2).trim());
            }
        }
        return out;
    }

    /** 最新一版的版本号（没有返回空串）。 */
    public static String latest(List<Entry> entries) {
        return entries.isEmpty() ? "" : entries.get(0).version;
    }

    /** 看到的版本不是最新的，就算有未读。 */
    public static boolean hasUnread(List<Entry> entries, String seenVersion) {
        String latest = latest(entries);
        if (latest.isEmpty()) return false;
        return seenVersion == null || !seenVersion.trim().equals(latest);
    }
}
