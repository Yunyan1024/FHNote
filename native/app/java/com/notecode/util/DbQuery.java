package com.notecode.util;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;
import java.util.Map;

/** 多维表格的查询（纯逻辑）：按关键字过滤 + 按某列排序。 */
public final class DbQuery {
    private DbQuery() {}

    /** 行数据的最小抽象（避免 util 依赖 data 层）。 */
    public interface RowLike {
        String title();

        Map<String, String> values();
    }

    /** 关键字是否命中（任意列包含即算，忽略大小写）。 */
    public static boolean matches(RowLike row, String query) {
        if (query == null || query.trim().isEmpty()) return true;
        String q = query.trim().toLowerCase(java.util.Locale.US);
        if (row.title() != null && row.title().toLowerCase(java.util.Locale.US).contains(q)) {
            return true;
        }
        for (String v : row.values().values()) {
            if (v != null && v.toLowerCase(java.util.Locale.US).contains(q)) return true;
        }
        return false;
    }

    /** 过滤（保持原顺序）。 */
    public static <T extends RowLike> List<T> filter(List<T> rows, String query) {
        List<T> out = new ArrayList<T>();
        for (T r : rows) {
            if (matches(r, query)) out.add(r);
        }
        return out;
    }

    /**
     * 按某列排序。[descending] 为真时大的在前。
     * 数字列按数值比，其余按文本比（忽略大小写）。
     */
    public static <T extends RowLike> List<T> sortBy(final List<T> rows,
                                                     final String column,
                                                     final boolean numeric,
                                                     final boolean descending) {
        List<T> out = new ArrayList<T>(rows);
        Collections.sort(out, new Comparator<T>() {
            @Override
            public int compare(T a, T b) {
                String va = a.values().get(column);
                String vb = b.values().get(column);
                int cmp;
                if (numeric) {
                    cmp = Double.compare(parse(va), parse(vb));
                } else {
                    cmp = safe(va).compareToIgnoreCase(safe(vb));
                }
                return descending ? -cmp : cmp;
            }
        });
        return out;
    }

    private static double parse(String v) {
        if (v == null || v.trim().isEmpty()) return 0;
        try {
            return Double.parseDouble(v.trim());
        } catch (NumberFormatException e) {
            return 0;
        }
    }

    private static String safe(String s) {
        return s == null ? "" : s;
    }

    /** 列类型是否按数值排序。 */
    public static boolean isNumeric(String columnType) {
        return "number".equals(columnType);
    }
}
