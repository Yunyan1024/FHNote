package com.notecode.util;

/** Markdown 编辑操作（纯逻辑，可单测）：包裹选区 / 行前缀 / 插入文本。 */
public final class MdEdit {
    /** 编辑结果：新文本 + 新的选区（光标在 start==end 处）。 */
    public static final class Result {
        public final String text;
        public final int start;
        public final int end;

        Result(String text, int start, int end) {
            this.text = text;
            this.start = start;
            this.end = end;
        }
    }

    private MdEdit() {}

    private static int clamp(int v, int max) {
        return Math.max(0, Math.min(v, max));
    }

    /** 用 open/close 包住选区；没选区时插入一对标记并把光标放中间。 */
    public static Result wrap(String text, int selStart, int selEnd, String open, String close) {
        String src = text == null ? "" : text;
        int a = clamp(Math.min(selStart, selEnd), src.length());
        int b = clamp(Math.max(selStart, selEnd), src.length());
        String selected = src.substring(a, b);
        String out = src.substring(0, a) + open + selected + close + src.substring(b);
        int cursor = a == b ? a + open.length() : a + open.length() + selected.length();
        return new Result(out, cursor, a == b ? cursor : cursor + close.length());
    }

    /** 给光标所在行加前缀（已在开头则去掉，做到可切换）。 */
    public static Result linePrefix(String text, int cursor, String prefix) {
        String src = text == null ? "" : text;
        int c = clamp(cursor, src.length());
        int lineStart = src.lastIndexOf('\n', Math.max(0, c - 1)) + 1;
        String line = src.substring(lineStart, src.indexOf('\n', lineStart) < 0
                ? src.length() : src.indexOf('\n', lineStart));
        String out;
        if (line.startsWith(prefix)) {
            out = src.substring(0, lineStart) + line.substring(prefix.length()) + src.substring(lineStart + line.length());
        } else {
            out = src.substring(0, lineStart) + prefix + line + src.substring(lineStart + line.length());
        }
        return new Result(out, c, c);
    }

    /** 在光标处插入文本。 */
    public static Result insert(String text, int cursor, String ins) {
        String src = text == null ? "" : text;
        int c = clamp(cursor, src.length());
        String out = src.substring(0, c) + ins + src.substring(c);
        return new Result(out, c + ins.length(), c + ins.length());
    }

    /** 第 n 个标题前缀（`## ` 这种）；n<=0 返回空串。 */
    public static String heading(int level) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < level; i++) sb.append('#');
        return sb.length() == 0 ? "" : sb.append(' ').toString();
    }
}
