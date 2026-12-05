package com.notecode.util;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 首页手动顺序 `.notecode/order.json`（对齐 Flutter F-97：JSON 字符串数组）。
 * 没有库，就手扫一遍；解析失败当空顺序（回退到默认排序）。
 */
public final class Order {
    private Order() {}

    /** `["a.md","语文/b.md"]` → 列表（顺序保留，重复去掉）。 */
    public static List<String> parse(String json) {
        List<String> out = new ArrayList<String>();
        if (json == null) return out;
        int i = 0;
        int n = json.length();
        while (i < n) {
            int q = json.indexOf('"', i);
            if (q < 0) break;
            StringBuilder sb = new StringBuilder();
            int k = q + 1;
            while (k < n && json.charAt(k) != '"') {
                char c = json.charAt(k);
                if (c == '\\' && k + 1 < n) {
                    k++;
                    c = json.charAt(k);
                }
                sb.append(c);
                k++;
            }
            String path = sb.toString();
            if (!path.isEmpty() && !out.contains(path)) out.add(path);
            i = k + 1;
        }
        return out;
    }

    /** 列表 → `["a.md","b.md"]`。 */
    public static String toJson(List<String> paths) {
        StringBuilder sb = new StringBuilder("[");
        for (int i = 0; i < paths.size(); i++) {
            if (i > 0) sb.append(',');
            sb.append(Json.quote(paths.get(i)));
        }
        return sb.append(']').toString();
    }

    /**
     * 按 [order] 重排：列表里出现过的按 order 排前面，没出现过的按原来的相对顺序跟在后面。
     * [order] 为空时原样返回。
     */
    public static <T> List<T> apply(List<T> rows, List<String> order, KeyOf<T> key) {
        if (order == null || order.isEmpty()) return rows;
        Map<String, Integer> rank = new LinkedHashMap<String, Integer>();
        for (int i = 0; i < order.size(); i++) rank.put(order.get(i), i);
        List<T> known = new ArrayList<T>();
        List<T> rest = new ArrayList<T>();
        for (T row : rows) {
            if (rank.containsKey(key.of(row))) known.add(row);
            else rest.add(row);
        }
        java.util.Collections.sort(known, new java.util.Comparator<T>() {
            @Override
            public int compare(T a, T b) {
                return Integer.compare(rank.get(key.of(a)), rank.get(key.of(b)));
            }
        });
        List<T> out = new ArrayList<T>(known);
        out.addAll(rest);
        return out;
    }

    /**
     * 稳定分组：满足 [first] 的排前面，其余按原有相对顺序跟在后面。
     * 首页用它把文件夹永远顶在笔记 / 导图 / 多维表上面（组内顺序不变）。
     */
    public static <T> List<T> groupFirst(List<T> rows, Match<T> first) {
        List<T> head = new ArrayList<T>();
        List<T> tail = new ArrayList<T>();
        for (T row : rows) {
            if (first.test(row)) head.add(row);
            else tail.add(row);
        }
        head.addAll(tail);
        return head;
    }

    /** 取路径的小接口（避免 util 依赖 data 包）。 */
    public interface KeyOf<T> {
        String of(T item);
    }

    /** 分组判断的小接口（同样避免 util 依赖 data 包）。 */
    public interface Match<T> {
        boolean test(T item);
    }

    /** 把 [path] 上移/下移一格，返回新顺序。 */
    public static List<String> move(List<String> paths, String path, int delta) {
        List<String> out = new ArrayList<String>(paths);
        int i = out.indexOf(path);
        if (i < 0) return out;
        int j = i + delta;
        if (j < 0 || j >= out.size()) return out;
        out.remove(i);
        out.add(j, path);
        return out;
    }
}
