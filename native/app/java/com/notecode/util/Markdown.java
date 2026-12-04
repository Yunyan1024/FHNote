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
            String raw = lines[i];
            String t = raw.trim();
            if (t.isEmpty()) {
                i++;
                continue;
            }

            // 代码块
            if (t.startsWith("```")) {
                StringBuilder sb = new StringBuilder();
                i++;
                while (i < lines.length && !lines[i].trim().startsWith("```")) {
                    sb.append(lines[i]);
                    if (i + 1 < lines.length) sb.append('\n');
                    i++;
                }
                if (i < lines.length) i++;
                out.add(new Block(Kind.CODE, 0, sb.toString(), false, null, false));
                continue;
            }

            // 标题
            int hashes = 0;
            while (hashes < t.length() && t.charAt(hashes) == '#') hashes++;
            if (hashes >= 1 && hashes <= 6 && hashes < t.length() && t.charAt(hashes) == ' ') {
                out.add(new Block(Kind.HEADING, hashes, t.substring(hashes + 1).trim(),
                        false, null, false));
                i++;
                continue;
            }

            // 分割线
            if (t.matches("-{3,}|\\*{3,}|_{3,}")) {
                out.add(new Block(Kind.HR, 0, "", false, null, false));
                i++;
                continue;
            }

            // Obsidian 嵌入 / 普通图片
            String embed = embedUrl(t);
            if (embed != null) {
                out.add(new Block(Kind.MEDIA, 0, embed, false, embed, false));
                i++;
                continue;
            }

            // 引用
            if (t.startsWith(">")) {
                StringBuilder sb = new StringBuilder();
                while (i < lines.length && lines[i].trim().startsWith(">")) {
                    String q = lines[i].trim().substring(1).trim();
                    if (sb.length() > 0) sb.append(' ');
                    sb.append(q);
                    i++;
                }
                out.add(new Block(Kind.QUOTE, 0, sb.toString(), false, null, false));
                continue;
            }

            // 待办
            if (t.matches("^[-*+]\\s+\\[[ xX]\\].*")) {
                boolean checked = t.matches("^[-*+]\\s+\\[[xX]\\].*");
                String body = t.replaceFirst("^[-*+]\\s+\\[[ xX]\\]\\s*", "");
                out.add(new Block(Kind.TODO, 0, body, checked, null, false));
                i++;
                continue;
            }

            // 列表
            if (t.matches("^([-*+]|\\d+\\.)\\s+.*")) {
                String body = t.replaceFirst("^([-*+]|\\d+\\.)\\s+", "");
                out.add(new Block(Kind.LIST, 0, body, false, null, false));
                i++;
                continue;
            }

            // 段落：吃到空行或另一个块开头
            StringBuilder sb = new StringBuilder(t);
            i++;
            while (i < lines.length) {
                String next = lines[i].trim();
                if (next.isEmpty() || startsBlock(next)) break;
                sb.append(' ').append(next);
                i++;
            }
            out.add(new Block(Kind.PARAGRAPH, 0, sb.toString(), false, null, false));
        }
        return out;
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
