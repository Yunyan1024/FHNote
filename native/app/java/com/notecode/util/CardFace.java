package com.notecode.util;

import com.notecode.data.CardInfo;

/**
 * 卡面取数（对齐 Flutter 版）：
 * - 问答卡（basic）：正面/背面存在 anchor 里，用 `|||` 分隔
 * - 填空卡（cloze）：内容在 anchor 里，用 `==文字==` 标挖空
 * - 老卡片：anchor 为空，内容来自来源笔记正文
 */
public final class CardFace {
    public static final String SEP = "|||";

    private CardFace() {}

    public static String joinBasic(String front, String back) {
        return (front == null ? "" : front.trim()) + SEP + (back == null ? "" : back.trim());
    }

    public static String[] splitBasic(String anchor) {
        if (anchor == null) return new String[] {"", ""};
        int i = anchor.indexOf(SEP);
        if (i < 0) return new String[] {anchor, ""};
        return new String[] {anchor.substring(0, i).trim(), anchor.substring(i + SEP.length()).trim()};
    }

    /** 正面（问题 / 挖空句）。 */
    public static String front(CardInfo c, String noteText) {
        if ("basic".equals(c.type) && c.anchor != null && !c.anchor.isEmpty()) {
            return splitBasic(c.anchor)[0];
        }
        String text = source(c, noteText);
        return Cloze.hasCloze(text) ? Cloze.front(firstBlock(text)) : firstBlock(text);
    }

    /** 背面（答案 / 补全句）。 */
    public static String back(CardInfo c, String noteText) {
        if ("basic".equals(c.type) && c.anchor != null && !c.anchor.isEmpty()) {
            return splitBasic(c.anchor)[1];
        }
        String text = source(c, noteText);
        return Cloze.hasCloze(text) ? Cloze.back(firstBlock(text)) : firstBlock(text);
    }

    /** 卡片正文来源：手动添加的看 anchor，老卡片看来源笔记。 */
    public static String source(CardInfo c, String noteText) {
        if (c.anchor != null && !c.anchor.isEmpty() && "cloze".equals(c.type)) {
            return c.anchor;
        }
        return noteText == null ? "" : noteText;
    }

    /** 正文第一段（跳过空行与 frontmatter）。 */
    public static String firstBlock(String text) {
        if (text == null) return "";
        for (String line : text.split("\n")) {
            String t = line.trim();
            if (t.isEmpty()) continue;
            if (t.equals("---") || t.startsWith(":::")) continue;
            if (t.contains(":") && !t.contains(" ") && t.endsWith(":")) continue;
            return t;
        }
        return "";
    }
}
