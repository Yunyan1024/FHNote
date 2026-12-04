package com.notecode.util;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** Markdown frontmatter（`---` 包住的 key: value）解析与生成，纯 JDK。 */
public final class FrontMatter {
    private FrontMatter() {}

    /** 解析文件开头 frontmatter，返回 key → value；没有则空表。 */
    public static Map<String, String> parse(String text) {
        Map<String, String> out = new LinkedHashMap<String, String>();
        String inner = innerBlock(text);
        if (inner == null) return out;
        for (String raw : inner.split("\n")) {
            putLine(out, raw);
        }
        return out;
    }

    /** frontmatter 内部文本（不含 `---`）；没有则 null。 */
    private static String innerBlock(String text) {
        if (text == null) return null;
        String normalized = text.replace("\r\n", "\n");
        if (!normalized.startsWith("---\n")) return null;
        int end = normalized.indexOf("\n---", 4);
        return end < 0 ? null : normalized.substring(4, end);
    }

    private static void putLine(Map<String, String> out, String raw) {
        String line = raw.trim();
        if (line.isEmpty() || line.startsWith("#")) return;
        int idx = line.indexOf(':');
        if (idx <= 0) return;
        out.put(line.substring(0, idx).trim(), unquote(line.substring(idx + 1).trim()));
    }

    /** 去掉 frontmatter，返回正文。 */
    public static String body(String text) {
        if (text == null) return "";
        String normalized = text.replace("\r\n", "\n");
        if (!normalized.startsWith("---\n")) return normalized;
        int end = normalized.indexOf("\n---", 4);
        if (end < 0) return normalized;
        int after = normalized.indexOf('\n', end + 4);
        return after < 0 ? "" : normalized.substring(after + 1);
    }

    /** 生成 frontmatter（值为 null 的键跳过）。 */
    public static String build(Map<String, String> props) {
        StringBuilder sb = new StringBuilder("---\n");
        for (Map.Entry<String, String> e : props.entrySet()) {
            if (e.getValue() == null) continue;
            sb.append(e.getKey()).append(": ").append(quote(e.getValue())).append('\n');
        }
        sb.append("---\n");
        return sb.toString();
    }

    /** 拼一整篇文件（frontmatter + 正文）。 */
    public static String file(Map<String, String> props, String body) {
        return build(props) + (body == null ? "" : body);
    }

    public static String unquote(String s) {
        if (s == null) return "";
        String t = s.trim();
        if (t.length() >= 2
                && ((t.startsWith("\"") && t.endsWith("\""))
                || (t.startsWith("'") && t.endsWith("'")))) {
            return t.substring(1, t.length() - 1);
        }
        return t;
    }

    public static String quote(String s) {
        if (s == null) return "\"\"";
        if (s.isEmpty() || s.contains(":") || s.contains("#") || s.contains("{")
                || s.contains("}") || s.contains(",") || s.contains(" ")) {
            return "\"" + s.replace("\"", "\\\"") + "\"";
        }
        return s;
    }

    /** 解析 `[a, b]` 形式的字符串列表。 */
    public static List<String> list(String raw) {
        List<String> out = new ArrayList<String>();
        if (raw == null) return out;
        String t = raw.trim();
        if (t.startsWith("[")) t = t.substring(1);
        if (t.endsWith("]")) t = t.substring(0, t.length() - 1);
        if (t.trim().isEmpty()) return out;
        for (String part : t.split(",")) {
            String v = unquote(part.trim());
            if (!v.isEmpty()) out.add(v);
        }
        return out;
    }
}
