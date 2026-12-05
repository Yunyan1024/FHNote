package com.notecode.util;

import java.util.ArrayList;
import java.util.List;

/**
 * 极简 Markdown 块解析（纯 JDK，无 android 依赖）。
 *
 * 只认 NoteCode 实际用到的语法，够预览用：标题 / 段落 / 列表 / 待办 / 引用 /
 * 代码块 / 分割线 / 媒体（`![](url)` 与 `![[url|宽]]`）。
 */
public final class Markdown {
    public enum Kind { HEADING, PARAGRAPH, LIST, TODO, QUOTE, CODE, HR, MEDIA }

    public static final class Block {
        public final Kind kind;
        public final int level;
        public final String text;
        public final boolean checked;
        public final String url;
        public final boolean video;
        /** 这个块在源码里对应的原始行（含行首缩进、代码块含围栏）。预览就地编辑 / 重排用。 */
        public String raw = "";

        Block(Kind kind, int level, String text, boolean checked, String url, boolean video) {
            this.kind = kind;
            this.level = level;
            this.text = text;
            this.checked = checked;
            this.url = url;
            this.video = video;
        }

        @Override
        public String toString() {
            return kind + "(" + level + "):" + text;
        }
    }

    private Markdown() {}

    public static List<Block> parse(String source) {
        List<Block> out = new ArrayList<Block>();
        if (source == null) return out;
        String[] lines = source.replace("\r\n", "\n").split("\n", -1);
        int i = 0;
        while (i < lines.length) {
            String t = lines[i].trim();
            if (t.isEmpty()) {
                i++;
                continue;
            }
            int next = handleBlock(out, lines, i, t);
            i = next > i ? next : i + 1;
        }
        return out;
    }

    /** 处理一个块，返回下一行下标；认不出返回 -1（按段落处理）。 */
    private static int handleBlock(List<Block> out, String[] lines, int i, String t) {
        if (t.startsWith("```")) return codeBlock(out, lines, i);
        Block heading = heading(t);
        if (heading != null) {
            heading.raw = lines[i];
            out.add(heading);
            return i + 1;
        }
        if (t.matches("-{3,}|\\*{3,}|_{3,}")) {
            out.add(withRaw(new Block(Kind.HR, 0, "", false, null, false), lines, i, i + 1));
            return i + 1;
        }
        String embed = embedUrl(t);
        if (embed != null) {
            out.add(withRaw(new Block(Kind.MEDIA, 0, embed, false, embed, false), lines, i, i + 1));
            return i + 1;
        }
        if (t.startsWith(">")) return quote(out, lines, i);
        if (t.matches("^[-*+]\\s+\\[[ xX]\\].*")) return todo(out, lines, t, i);
        if (t.matches("^([-*+]|\\d+\\.)\\s+.*")) return listItem(out, lines, t, i);
        return paragraph(out, lines, i, t);
    }

    private static int codeBlock(List<Block> out, String[] lines, int i) {
        StringBuilder sb = new StringBuilder();
        int j = i + 1;
        while (j < lines.length && !lines[j].trim().startsWith("```")) {
            sb.append(lines[j]);
            if (j + 1 < lines.length) sb.append('\n');
            j++;
        }
        int end = j < lines.length ? j + 1 : j;
        out.add(withRaw(new Block(Kind.CODE, 0, sb.toString(), false, null, false), lines, i, end));
        return end;
    }

    private static Block heading(String t) {
        int hashes = 0;
        while (hashes < t.length() && t.charAt(hashes) == '#') hashes++;
        if (hashes < 1 || hashes > 6) return null;
        if (hashes >= t.length() || t.charAt(hashes) != ' ') return null;
        return new Block(Kind.HEADING, hashes, t.substring(hashes + 1).trim(), false, null, false);
    }

    private static int quote(List<Block> out, String[] lines, int i) {
        StringBuilder sb = new StringBuilder();
        int j = i;
        while (j < lines.length && lines[j].trim().startsWith(">")) {
            String q = lines[j].trim().substring(1).trim();
            if (sb.length() > 0) sb.append(' ');
            sb.append(q);
            j++;
        }
        out.add(withRaw(new Block(Kind.QUOTE, 0, sb.toString(), false, null, false), lines, i, j));
        return j;
    }

    private static int todo(List<Block> out, String[] lines, String t, int i) {
        boolean checked = t.matches("^[-*+]\\s+\\[[xX]\\].*");
        String body = t.replaceFirst("^[-*+]\\s+\\[[ xX]\\]\\s*", "");
        out.add(withRaw(new Block(Kind.TODO, 0, body, checked, null, false), lines, i, i + 1));
        return i + 1;
    }

    private static int listItem(List<Block> out, String[] lines, String t, int i) {
        String body = t.replaceFirst("^([-*+]|\\d+\\.)\\s+", "");
        out.add(withRaw(new Block(Kind.LIST, 0, body, false, null, false), lines, i, i + 1));
        return i + 1;
    }

    private static int paragraph(List<Block> out, String[] lines, int i, String t) {
        StringBuilder sb = new StringBuilder(t);
        int j = i + 1;
        while (j < lines.length) {
            String next = lines[j].trim();
            if (next.isEmpty() || startsBlock(next)) break;
            sb.append(' ').append(next);
            j++;
        }
        out.add(withRaw(new Block(Kind.PARAGRAPH, 0, sb.toString(), false, null, false), lines, i, j));
        return j;
    }

    /** 把 [from, to) 行拼回原始文本塞进 block.raw。 */
    private static Block withRaw(Block b, String[] lines, int from, int to) {
        StringBuilder sb = new StringBuilder();
        for (int k = from; k < to && k < lines.length; k++) {
            if (k > from) sb.append('\n');
            sb.append(lines[k]);
        }
        b.raw = sb.toString();
        return b;
    }

    private static boolean startsBlock(String t) {
        return t.startsWith("#") || t.startsWith("```") || t.startsWith(">")
                || t.matches("-{3,}|\\*{3,}|_{3,}")
                || t.matches("^([-*+]|\\d+\\.)\\s+.*")
                || embedUrl(t) != null;
    }

    /** `![[路径|宽]]` 或 `![](路径)` → 路径；不是媒体行返回 null。 */
    static String embedUrl(String t) {
        if (t.startsWith("![[") && t.endsWith("]]")) {
            String inner = t.substring(3, t.length() - 2);
            int bar = inner.indexOf('|');
            String url = (bar < 0 ? inner : inner.substring(0, bar)).trim();
            return url.isEmpty() ? null : url;
        }
        if (t.startsWith("![") && t.contains("](") && t.endsWith(")")) {
            int open = t.indexOf("](");
            String url = t.substring(open + 2, t.length() - 1).trim();
            return url.isEmpty() ? null : url;
        }
        return null;
    }
}
