package com.notecode.util;

import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** 纯文本工具：时间格式按融合约定 §4 冻结（yyyy-MM-dd / yyyy-MM-dd HH:mm）。 */
public final class Texts {
    private Texts() {}

    public static String date(Date d) {
        return new SimpleDateFormat("yyyy-MM-dd", Locale.US).format(d);
    }

    public static String dateTime(Date d) {
        return new SimpleDateFormat("yyyy-MM-dd HH:mm", Locale.US).format(d);
    }

    /** 解析 yyyy-MM-dd；非法返回 null。 */
    public static Date parseDate(String text) {
        if (text == null) return null;
        if (!text.matches("\\d{4}-\\d{2}-\\d{2}")) return null;
        try {
            return new SimpleDateFormat("yyyy-MM-dd", Locale.US).parse(text);
        } catch (Exception e) {
            return null;
        }
    }

    /** 相对路径 → 显示标题（去掉 .md）。 */
    public static String titleOf(String relativePath) {
        if (relativePath == null) return "";
        String name = relativePath;
        int slash = name.lastIndexOf('/');
        if (slash >= 0) name = name.substring(slash + 1);
        if (name.endsWith(".md")) name = name.substring(0, name.length() - 3);
        return name;
    }

    /** 正文里第一个一级标题（没有则第一行非空文本），列表当副标题用。 */
    public static String firstLine(String body) {
        if (body == null) return "";
        String[] lines = body.split("\n");
        for (String raw : lines) {
            String line = raw.trim();
            if (line.isEmpty()) continue;
            if (line.startsWith("#")) {
                int i = 0;
                while (i < line.length() && line.charAt(i) == '#') i++;
                return line.substring(i).trim();
            }
            return line;
        }
        return "";
    }
}
