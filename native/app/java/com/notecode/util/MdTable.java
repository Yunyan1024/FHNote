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

    /**
     * 按「自然宽度」分配列宽。
     *
     * 以前直接用内容长度当权重，4 列时「类型」只分到十几个像素，字被挤成竖排 ——
     * 这就是 PRD 变更记录在手机上没法读的原因。这里改成：
     * 内容放得下就按比例铺满；放不下就从**最宽的列**里收，每列保底 [floorPx]。
     *
     * @param natural 每列自然宽度（像素）
     * @param available 可用宽度（像素）
     * @param floorPx 每列保底宽度（像素）
     */
    public static int[] distribute(int[] natural, int available, int floorPx) {
        if (natural == null || natural.length == 0) return new int[0];
        int[] out = natural.clone();
        int sum = 0;
        for (int w : out) sum += Math.max(w, 0);
        if (sum <= 0) {
            for (int i = 0; i < out.length; i++) out[i] = available / out.length;
            return out;
        }
        if (sum < available) {
            int given = 0;
            for (int i = 0; i < out.length; i++) {
                int w = (int) ((long) Math.max(out[i], 0) * available / sum);
                out[i] = w;
                given += w;
            }
            out[out.length - 1] += available - given;
            return out;
        }
        int excess = sum - available;
        int reducible = 0;
        for (int w : out) reducible += Math.max(0, w - floorPx);
        if (reducible <= 0) return out;
        int cut = Math.min(excess, reducible);
        for (int i = 0; i < out.length; i++) {
            int room = Math.max(0, out[i] - floorPx);
            if (room > 0) out[i] -= (int) ((long) room * cut / reducible);
        }
        int diff = 0;
        for (int w : out) diff += w;
        diff -= available;
        for (int i = 0; i < out.length && diff > 0; i++) {
            int room = out[i] - floorPx;
            if (room <= 0) continue;
            int take = Math.min(room, diff);
            out[i] -= take;
            diff -= take;
        }
        return out;
    }
}
