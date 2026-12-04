package com.notecode.util;

import java.util.ArrayList;
import java.util.List;

/** 挖空逻辑（纯 JDK）：正文里 `==被挖空的内容==` 就是答案。 */
public final class Cloze {
    private Cloze() {}

    /** 取出所有 `==...==` 片段（按出现顺序）。 */
    public static List<String> answers(String text) {
        List<String> out = new ArrayList<String>();
        if (text == null) return out;
        int i = 0;
        while (true) {
            int a = text.indexOf("==", i);
            if (a < 0) break;
            int b = text.indexOf("==", a + 2);
            if (b < 0) break;
            String inner = text.substring(a + 2, b);
            if (!inner.trim().isEmpty()) out.add(inner);
            i = b + 2;
        }
        return out;
    }

    /** 正面：把 `==答案==` 换成 ▢▢▢（长度跟随答案，长答案不铺满屏）。 */
    public static String front(String text) {
        if (text == null) return "";
        StringBuilder sb = new StringBuilder();
        int i = 0;
        while (true) {
            int a = text.indexOf("==", i);
            if (a < 0) break;
            int b = text.indexOf("==", a + 2);
            if (b < 0) break;
            sb.append(text, i, a);
            int len = Math.max(3, Math.min(6, b - a - 2));
            for (int k = 0; k < len; k++) sb.append('▢');
            i = b + 2;
        }
        sb.append(text.substring(i));
        return sb.toString();
    }

    /** 背面：去掉 `==` 标记的完整文本。 */
    public static String back(String text) {
        return text == null ? "" : text.replace("==", "");
    }

    /** 有没有挖空。 */
    public static boolean hasCloze(String text) {
        return !answers(text).isEmpty();
    }
}
