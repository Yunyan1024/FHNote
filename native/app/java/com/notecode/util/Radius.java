package com.notecode.util;

/**
 * 圆角档位（纯逻辑，可自测）：全 App 的圆角只从这里取，页面不再自己写魔法数字。
 *
 * 取档原则：越大的面用越大的圆角（弹层 &gt; 卡片 &gt; 输入框 &gt; 胶囊按行高算），
 * 这样一屏里几个圆角看起来是同一套，而不是各写各的。
 */
public final class Radius {
    /** 卡片 / 分组底。 */
    public static final float CARD = 18f;
    /** 搜索框、输入框、单元格。 */
    public static final float FIELD = 16f;
    /** 底部弹层。 */
    public static final float SHEET = 22f;
    /** 首页列表行（比卡片再圆一点，一行一行像卡片）。 */
    public static final float ROW = 20f;
    /** 小标签 / chip。 */
    public static final float CHIP = 18f;
    /** 上限：再大就不是圆角而是药丸了。 */
    public static final float MAX = 26f;

    private Radius() {}

    /** 夹到 0–MAX：调用方写多大都不会把控件变成不该有的形状。 */
    public static float of(float requested) {
        if (requested < 0f) return 0f;
        return requested > MAX ? MAX : requested;
    }

    /** 胶囊：高度的一半（48dp 的行 → 24dp）。 */
    public static float pill(int heightDp) {
        return Math.max(0, heightDp) / 2f;
    }
}
