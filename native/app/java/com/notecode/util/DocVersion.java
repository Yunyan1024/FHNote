package com.notecode.util;

import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * 从项目文档正文里读版本号（对齐 Flutter 版 F-109）：
 * PRD 取 `> 当前版本：v1.12`，开发计划取一级标题 `# …（v1.12）`。读不到返回 null。
 */
public final class DocVersion {
    private static final Pattern CURRENT =
            Pattern.compile("当前版本[:：]\\s*v?([0-9]+(?:\\.[0-9]+)*)");
    private static final Pattern HEADING =
            Pattern.compile("^#\\s.*?v([0-9]+(?:\\.[0-9]+){1,2})");

    private DocVersion() {}

    public static String prd(String markdown) {
        String fromLine = first(CURRENT, markdown);
        return fromLine != null ? fromLine : heading(markdown);
    }

    public static String plan(String markdown) {
        return heading(markdown);
    }

    private static String heading(String markdown) {
        if (markdown == null) return null;
        for (String line : markdown.split("\n")) {
            if (!line.startsWith("# ")) continue;
            return first(HEADING, line);
        }
        return null;
    }

    private static String first(Pattern p, String text) {
        if (text == null) return null;
        Matcher m = p.matcher(text);
        return m.find() ? "v" + m.group(1) : null;
    }
}
