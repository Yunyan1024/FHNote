package com.notecode.util;

/** 图片宽度比例（纯逻辑）：夹在 0.2–1.0，百分比文案换算。 */
public final class Widths {
    public static final double MIN = 0.2;
    public static final double MAX = 1.0;

    private Widths() {}

    /** 夹紧到合法区间。 */
    public static double clamp(double ratio) {
        if (Double.isNaN(ratio)) return MAX;
        return Math.max(MIN, Math.min(MAX, ratio));
    }

    /** 0.5 → "50%" */
    public static String percent(double ratio) {
        return Math.round(clamp(ratio) * 100) + "%";
    }

    /** "50%" or "0.5" → 0.5（解析失败返回 1.0）。 */
    public static double parse(String text) {
        if (text == null) return MAX;
        String t = text.trim();
        if (t.endsWith("%")) {
            t = t.substring(0, t.length() - 1);
        }
        try {
            double v = Double.parseDouble(t);
            if (v > 1.5) v = v / 100.0;   // 允许写 50 表示 50%
            return clamp(v);
        } catch (NumberFormatException e) {
            return MAX;
        }
    }
}
