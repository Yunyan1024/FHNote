package com.notecode.util;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * `.notecode/recent.json` 的读写（对齐 Flutter 版 F-105，两边共用一个文件）。
 * 格式是扁平的 { "相对路径": 毫秒时间戳 }，所以不引 JSON 库，直接扫。
 */
public final class Recent {
    private Recent() {}

    /** 解析 {"路径": 123} → 路径 → 时间。坏数据跳过。 */
    public static Map<String, Long> parse(String json) {
        Map<String, Long> out = new LinkedHashMap<String, Long>();
        if (json == null) return out;
        int i = 0;
        int n = json.length();
        while (i < n) {
            int k0 = json.indexOf('"', i);
            if (k0 < 0) break;
            StringBuilder key = new StringBuilder();
            int k = k0 + 1;
            while (k < n && json.charAt(k) != '"') {
                char c = json.charAt(k);
                if (c == '\\' && k + 1 < n) {
                    k++;
                    key.append(json.charAt(k));
                } else {
                    key.append(c);
                }
                k++;
            }
            int colon = json.indexOf(':', k);
            if (colon < 0) break;
            int v = colon + 1;
            while (v < n && (json.charAt(v) == ' ' || json.charAt(v) == '\n')) v++;
            int v0 = v;
            while (v < n && (Character.isDigit(json.charAt(v)) || json.charAt(v) == '-')) v++;
            if (v > v0) {
                try {
                    out.put(key.toString(), Long.parseLong(json.substring(v0, v)));
                } catch (NumberFormatException ignored) {
                }
            }
            i = v + 1;
        }
        return out;
    }

    /** 写回 {"路径": 123}（按时间倒序）。 */
    public static String toJson(Map<String, Long> times) {
        StringBuilder sb = new StringBuilder("{");
        boolean first = true;
        for (Map.Entry<String, Long> e : times.entrySet()) {
            if (!first) sb.append(',');
            first = false;
            sb.append(Json.quote(e.getKey())).append(':').append(e.getValue());
        }
        return sb.append('}').toString();
    }

    /** 摸一下时间（打开笔记时记账），保留最近 [keep] 条。 */
    public static Map<String, Long> touch(Map<String, Long> times, String path, long now, int keep) {
        Map<String, Long> out = new LinkedHashMap<String, Long>();
        out.put(path, now);
        for (Map.Entry<String, Long> e : times.entrySet()) {
            if (e.getKey().equals(path)) continue;
            if (out.size() >= keep) break;
            out.put(e.getKey(), e.getValue());
        }
        return out;
    }
}
