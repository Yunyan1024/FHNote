package com.notecode.util;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * 多维表格 schema 解析（与 Flutter 版 `_schema.md` 的 frontmatter 格式一致）：
 *
 *   ---
 *   type: database
 *   name: 读书清单
 *   columns:
 *     - { name: 书名, type: title }
 *   ---
 */
public final class DbSchema {
    /** 一列。 */
    public static final class Col {
        public final String name;
        public final String type;
        public final List<String> options;

        public Col(String name, String type, List<String> options) {
            this.name = name;
            this.type = type;
            this.options = options;
        }
    }

    /** 一张表。 */
    public static final class Table {
        public final String name;
        public final List<Col> columns;

        public Table(String name, List<Col> columns) {
            this.name = name;
            this.columns = columns;
        }

        public String titleColumn() {
            for (Col c : columns) {
                if ("title".equals(c.type)) return c.name;
            }
            return columns.isEmpty() ? "\u540d\u79f0" : columns.get(0).name;
        }
    }

    private DbSchema() {}

    /** 解析 `_schema.md` 全文。 */
    public static Table parse(String fileText) {
        Map<String, String> fm = FrontMatter.parse(fileText);
        String name = fm.containsKey("name") ? fm.get("name") : "\u672a\u547d\u540d\u8868\u683c";
        List<Col> cols = new ArrayList<Col>();
        for (Map<String, String> item : inlineList(fileText)) {
            if (!item.containsKey("name")) continue;
            cols.add(new Col(item.get("name"), item.get("type"),
                    FrontMatter.list(item.get("options"))));
        }
        if (cols.isEmpty()) {
            List<String> none = new ArrayList<String>();
            cols.add(new Col("\u540d\u79f0", "title", none));
        }
        return new Table(name, cols);
    }

    /** 解析 `- { k: v, k2: v2 }` 行。 */
    public static List<Map<String, String>> inlineList(String text) {
        List<Map<String, String>> out = new ArrayList<Map<String, String>>();
        String normalized = text == null ? "" : text.replace("\r\n", "\n");
        for (String raw : normalized.split("\n")) {
            String line = raw.trim();
            if (!line.startsWith("-")) continue;
            String body = line.substring(1).trim();
            if (body.startsWith("{")) body = body.substring(1);
            if (body.endsWith("}")) body = body.substring(0, body.length() - 1);
            out.add(inlineMap(body));
        }
        return out;
    }

    /** `k: v, k2: v2` → map（按引号外的逗号切分）。 */
    public static Map<String, String> inlineMap(String body) {
        Map<String, String> result = new LinkedHashMap<String, String>();
        for (String part : splitTopLevel(body)) {
            int idx = part.indexOf(':');
            if (idx <= 0) continue;
            result.put(part.substring(0, idx).trim(),
                    FrontMatter.unquote(part.substring(idx + 1).trim()));
        }
        return result;
    }

    /** 在引号与方括号外的逗号处切分。 */
    public static List<String> splitTopLevel(String body) {
        List<String> out = new ArrayList<String>();
        StringBuilder cur = new StringBuilder();
        boolean inQuote = false;
        boolean inBracket = false;
        for (int i = 0; i < body.length(); i++) {
            char c = body.charAt(i);
            if (c == '"') inQuote = !inQuote;
            if (!inQuote && c == '[') inBracket = true;
            if (!inQuote && c == ']') inBracket = false;
            if (c == ',' && !inQuote && !inBracket) {
                out.add(cur.toString());
                cur.setLength(0);
                continue;
            }
            cur.append(c);
        }
        if (cur.length() > 0) out.add(cur.toString());
        return out;
    }
}
