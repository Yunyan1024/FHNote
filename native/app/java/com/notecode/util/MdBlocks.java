package com.notecode.util;

import java.util.ArrayList;
import java.util.List;

/**
 * 按「块」改 Markdown 源文（对齐 Flutter 版预览就地编辑 / 拖动排序）：
 * 用 Markdown.parse 的 block.raw 定位每一块在原文里的区间，只替换或交换这一段的文本，
 * 其余空行、缩进原样不动。
 */
public final class MdBlocks {
    private MdBlocks() {}

    /** 每一块的原文（按出现顺序）。 */
    public static List<String> raws(String markdown) {
        List<String> out = new ArrayList<String>();
        if (markdown == null) return out;
        for (Markdown.Block b : Markdown.parse(markdown)) out.add(b.raw);
        return out;
    }

    /** 每块在原文中的 [start, end) 区间；找不到就顺延（保证不重叠）。 */
    static int[][] spans(String markdown, List<String> raws) {
        int[][] spans = new int[raws.size()][2];
        int cursor = 0;
        for (int i = 0; i < raws.size(); i++) {
            String raw = raws.get(i);
            int start = raw.isEmpty() ? cursor : markdown.indexOf(raw, cursor);
            if (start < 0) start = cursor;
            int end = Math.min(markdown.length(), start + raw.length());
            spans[i][0] = start;
            spans[i][1] = end;
            cursor = end;
        }
        return spans;
    }

    /** 改第 [index] 块：换成 [newRaw]，其余不动。 */
    public static String replace(String markdown, int index, String newRaw) {
        List<String> raws = raws(markdown);
        if (index < 0 || index >= raws.size()) return markdown;
        int[][] spans = spans(markdown, raws);
        return markdown.substring(0, spans[index][0]) + newRaw + markdown.substring(spans[index][1]);
    }

    /** 把第 [index] 块上移/下移一格：只交换两块的位置，中间的空行留在原地。 */
    public static String move(String markdown, int index, int delta) {
        List<String> raws = raws(markdown);
        int target = index + delta;
        if (index < 0 || index >= raws.size() || target < 0 || target >= raws.size()) return markdown;
        int[][] spans = spans(markdown, raws);
        List<String> chunks = new ArrayList<String>();
        int cursor = 0;
        for (int i = 0; i < raws.size(); i++) {
            chunks.add(markdown.substring(cursor, spans[i][0]));
            chunks.add(markdown.substring(spans[i][0], spans[i][1]));
            cursor = spans[i][1];
        }
        chunks.add(markdown.substring(cursor));
        // chunks 的结构是 [前置, raw0, 间隔1, raw1, …]，raw 在下标 1, 3, 5…
        int a = 1 + index * 2;
        int b = 1 + target * 2;
        String tmp = chunks.get(a);
        chunks.set(a, chunks.get(b));
        chunks.set(b, tmp);
        StringBuilder sb = new StringBuilder();
        for (String c : chunks) sb.append(c);
        return sb.toString();
    }
}
