package com.notecode.util;

import java.util.ArrayList;
import java.util.List;

/**
 * Markdown 表格的纯逻辑（不依赖 Android，可在 JVM 上断言）。
 *
 * 解析器 `Markdown` 没有表格块：连续的 `|` 行会被并成一个普通段落，
 * 于是 PRD / 开发计划里的表格在文档页会糊成一片竖线。这里负责把这种段落
 * 认出来、拆成行列、算好每列该占多宽，再由 UI 层（`docs/DocTable`）摆出来。
 */
public final class MdTable {
    private MdTable() {}

    /** 整块都是 `|` 开头的行（≥2 行）才算表格。 */
    public static boolean isTable(String raw) {
        if (raw == null) return false;
        int rows = 0;
        for (String line : raw.split("\n")) {
            String t = line.trim();
            if (t.isEmpty()) continue;
            if (!t.startsWith("|")) return false;
            rows++;
        }
        return rows >= 2;
    }

    /** 拆成行（跳过 `|---|` 分隔行），单元格去掉行内标记。 */
    public static List<String[]> rows(String raw) {
        List<String[]> out = new ArrayList<String[]>();
        if (raw == null) return out;
        for (String line : raw.split("\n")) {
            String t = line.trim();
            if (t.isEmpty() || !t.startsWith("|")) continue;
            String[] cells = cells(t);
            if (isRule(cells)) continue;
            out.add(cells);
        }
        return out;
    }

    /** `| a | b |` → `["a", "b"]`；去掉首尾竖线，去掉 `**` 与反引号。 */
    public static String[] cells(String line) {
        String body = line.trim();
        if (body.startsWith("|")) body = body.substring(1);
        if (body.endsWith("|")) body = body.substring(0, body.length() - 1);
        String[] parts = body.split("\\|", -1);
        for (int i = 0; i < parts.length; i++) {
            parts[i] = clean(parts[i]);
        }
        return parts;
    }

    /** `|---|:---:|` 这种分隔行（所有单元格都是短横线，可带冒号）。 */
    public static boolean isRule(String[] cells) {
        if (cells == null || cells.length == 0) return false;
        for (String cell : cells) {
            if (!cell.matches(":?-{2,}:?")) return false;
        }
        return true;
    }

    /** 每列按最长内容分权重（下限 2、上限 40），避免窄列被拉得跟正文一样宽。 */
    public static int[] weights(List<String[]> rows, int cols) {
        int[] w = new int[Math.max(1, cols)];
        for (String[] r : rows) {
            for (int i = 0; i < cols && i < r.length; i++) {
                w[i] = Math.max(w[i], Math.min(r[i].length(), 40));
            }
        }
        for (int i = 0; i < w.length; i++) w[i] = Math.max(2, w[i]);
        return w;
    }

    private static String clean(String text) {
        return text.trim().replace("**", "").replace("`", "").replace("<br>", " ");
    }
}
