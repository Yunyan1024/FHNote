package com.notecode.util;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 看板分组（对齐 Flutter `groupRowsByColumn`）：按某个列的值把行分组，
 * 组顺序按「值第一次出现的顺序」，空值那组固定放最后。纯逻辑，能在 JVM 上跑断言。
 */
public final class Board {
    private Board() {}

    /** 一组（列值 + 该组下的行）。 */
    public static final class Group<T> {
        public final String name;
        public final List<T> rows = new ArrayList<T>();

        public Group(String name) {
            this.name = name;
        }
    }

    public static <T extends DbQuery.RowLike> List<Group<T>> groupBy(List<T> rows, String column,
            String ungroupedLabel) {
        Map<String, Group<T>> groups = new LinkedHashMap<String, Group<T>>();
        Group<T> ungrouped = null;
        for (T row : rows) {
            Map<String, String> values = row.values();
            String raw = values == null ? null : values.get(column);
            String key = raw == null ? "" : raw.trim();
            if (key.isEmpty()) {
                if (ungrouped == null) {
                    ungrouped = new Group<T>(ungroupedLabel);
                    groups.put("\u0000", ungrouped);
                }
                ungrouped.rows.add(row);
                continue;
            }
            Group<T> g = groups.get(key);
            if (g == null) {
                g = new Group<T>(key);
                groups.put(key, g);
            }
            g.rows.add(row);
        }
        List<Group<T>> out = new ArrayList<Group<T>>();
        for (Group<T> g : groups.values()) {
            if (g != ungrouped) out.add(g);
        }
        if (ungrouped != null) out.add(ungrouped);
        return out;
    }

    /** 第一个单选列的列名（看板默认按它分组）；没有返回空串。 */
    public static String firstSelectColumn(List<String[]> columns) {
        for (String[] c : columns) {
            if (c.length > 1 && ("select".equals(c[1]) || "multiSelect".equals(c[1]))) return c[0];
        }
        return "";
    }
}
