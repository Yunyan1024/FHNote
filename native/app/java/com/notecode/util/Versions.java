package com.notecode.util;

/** 版本号比较（纯逻辑）：`0.9.9` < `0.10.0`，`1.0` == `1.0.0`。 */
public final class Versions {
    private Versions() {}

    /** 去掉前缀 v 与 `+build` 后缀。 */
    public static String normalize(String v) {
        if (v == null) return "";
        String t = v.trim();
        if (t.startsWith("v") || t.startsWith("V")) t = t.substring(1);
        int plus = t.indexOf('+');
        if (plus > 0) t = t.substring(0, plus);
        return t;
    }

    /** 比较两个版本：<0 表示 a 旧，0 相同，>0 表示 a 新。 */
    public static int compare(String a, String b) {
        int[] pa = parts(normalize(a));
        int[] pb = parts(normalize(b));
        int n = Math.max(pa.length, pb.length);
        for (int i = 0; i < n; i++) {
            int va = i < pa.length ? pa[i] : 0;
            int vb = i < pb.length ? pb[i] : 0;
            if (va != vb) return va < vb ? -1 : 1;
        }
        return 0;
    }

    private static int[] parts(String v) {
        if (v.isEmpty()) return new int[0];
        String[] raw = v.split("\\.");
        int[] out = new int[raw.length];
        for (int i = 0; i < raw.length; i++) {
            try {
                out[i] = Integer.parseInt(raw[i].replaceAll("[^0-9]", ""));
            } catch (NumberFormatException e) {
                out[i] = 0;
            }
        }
        return out;
    }
}
