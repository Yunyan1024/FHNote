package com.notecode.data;

/** 一张闪卡（字段与 Flutter 版 cards.json 对齐，未知字段写入时保留由 Store 负责）。 */
public final class CardInfo {
    public String id = "";
    public String type = "basic";
    public String deck = "默认";
    public String source = "";
    public String anchor = "";
    public String state = "newCard";
    public double stability;
    public double difficulty;
    public String due = "";
    public int reps;
    public int lapses;
    public boolean suspended;
    public String image = "";
    public String occlusion = "";

    public boolean isDue(long nowMs) {
        if (suspended) return false;
        if (due == null || due.isEmpty()) return true;
        Long t = parseIso(due);
        return t == null || t <= nowMs;
    }

    /** ISO8601（`2026-12-05T06:00:00.000` 或带 Z）→ 毫秒。 */
    public static Long parseIso(String iso) {
        if (iso == null || iso.isEmpty()) return null;
        String s = iso.replace("T", " ").replace("Z", "").trim();
        if (s.length() > 23) s = s.substring(0, 23);
        try {
            java.text.SimpleDateFormat f = new java.text.SimpleDateFormat(
                    s.length() > 16 ? "yyyy-MM-dd HH:mm:ss.SSS" : "yyyy-MM-dd HH:mm:ss",
                    java.util.Locale.US);
            return f.parse(s).getTime();
        } catch (Exception e) {
            try {
                java.text.SimpleDateFormat f = new java.text.SimpleDateFormat(
                        "yyyy-MM-dd HH:mm:ss", java.util.Locale.US);
                return f.parse(s.length() >= 19 ? s.substring(0, 19) : s).getTime();
            } catch (Exception e2) {
                return null;
            }
        }
    }
}
