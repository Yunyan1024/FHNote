package com.notecode.util;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** 附件扫描（纯逻辑）：谁在用、谁是孤儿、占用多大。与 Flutter 版 scanAttachments 同规则。 */
public final class Attachments {
    /** 一条附件的统计。 */
    public static final class Stat {
        public final String rel;
        public final long size;
        public final List<String> referencedBy;

        public Stat(String rel, long size, List<String> referencedBy) {
            this.rel = rel;
            this.size = size;
            this.referencedBy = referencedBy;
        }

        public boolean isOrphan() {
            return referencedBy.isEmpty();
        }
    }

    private Attachments() {}

    /**
     * 扫描附件引用。
     *
     * @param attachments 附件相对路径集合（如 `Attachments/a.png`）
     * @param noteBodies  笔记相对路径 → 正文
     * @param sizes       附件相对路径 → 字节数
     */
    public static List<Stat> scan(Set<String> attachments,
                                  Map<String, String> noteBodies,
                                  Map<String, Long> sizes) {
        List<Stat> out = new ArrayList<Stat>();
        for (String rel : attachments) {
            List<String> refs = new ArrayList<String>();
            String name = Paths.name(rel);
            for (Map.Entry<String, String> e : noteBodies.entrySet()) {
                String body = e.getValue() == null ? "" : e.getValue();
                if (body.contains(rel) || body.contains(name)) refs.add(e.getKey());
            }
            Long size = sizes.get(rel);
            out.add(new Stat(rel, size == null ? 0 : size, refs));
        }
        Collections.sort(out, new Comparator<Stat>() {
            @Override
            public int compare(Stat a, Stat b) {
                return a.rel.compareToIgnoreCase(b.rel);
            }
        });
        return out;
    }

    /** 孤儿附件（没有任何笔记引用）。 */
    public static List<Stat> orphans(List<Stat> stats) {
        List<Stat> out = new ArrayList<Stat>();
        for (Stat s : stats) {
            if (s.isOrphan()) out.add(s);
        }
        return out;
    }

    /** 总占用字节。 */
    public static long totalBytes(List<Stat> stats) {
        long sum = 0;
        for (Stat s : stats) sum += s.size;
        return sum;
    }

    /** 人类可读大小（1.2 MB / 340 KB / 12 B）。 */
    public static String humanSize(long bytes) {
        if (bytes < 1024) return bytes + " B";
        double kb = bytes / 1024.0;
        if (kb < 1024) return String.format(java.util.Locale.US, "%.0f KB", kb);
        double mb = kb / 1024.0;
        if (mb < 1024) return String.format(java.util.Locale.US, "%.1f MB", mb);
        return String.format(java.util.Locale.US, "%.2f GB", mb / 1024.0);
    }

    /** 正文里出现的附件相对路径（去重，按出现顺序）。 */
    public static Set<String> referencedIn(String body) {
        Set<String> out = new LinkedHashSet<String>();
        if (body == null) return out;
        int i = 0;
        while (true) {
            int start = body.indexOf("Attachments/", i);
            if (start < 0) break;
            int end = start;
            while (end < body.length() && !isDelimiter(body.charAt(end))) end++;
            out.add(body.substring(start, end));
            i = end;
        }
        return out;
    }

    private static boolean isDelimiter(char c) {
        return c == ')' || c == ']' || c == '"' || c == '\'' || c == ' ' || c == '\n';
    }
}
