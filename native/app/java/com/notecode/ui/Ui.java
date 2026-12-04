package com.notecode.ui;

import android.content.Context;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

/** 通用 UI：色值与 Flutter 版 theme.dart 对齐，纯代码搭视图（不用 Material Components）。 */
public final class Ui {
    public static final int BG = Color.parseColor("#1E1E1E");
    public static final int SIDE = Color.parseColor("#161616");
    public static final int ELEV = Color.parseColor("#262626");
    public static final int BORDER = Color.parseColor("#3C3C3C");
    public static final int TEXT = Color.parseColor("#DCDCDC");
    public static final int TEXT2 = Color.parseColor("#A6A6A6");
    public static final int TEXT3 = Color.parseColor("#7A7A7A");
    public static final int ACCENT = Color.parseColor("#8B5CF6");
    public static final int ACCENT2 = Color.parseColor("#A78BFA");
    public static final int BAD = Color.parseColor("#E06C6C");

    private Ui() {}

    public static int dp(Context c, float v) {
        return Math.round(TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_DIP, v, c.getResources().getDisplayMetrics()));
    }

    public static GradientDrawable round(Context c, int color, float radiusDp) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(color);
        d.setCornerRadius(dp(c, radiusDp));
        return d;
    }

    /** 圆角 + 细边框（输入框、卡片用）。 */
    public static GradientDrawable roundBorder(Context c, int color, float radiusDp) {
        GradientDrawable d = round(c, color, radiusDp);
        d.setStroke(dp(c, 1), BORDER);
        return d;
    }

    /** 点击水波纹（Flutter 的 InkWell 观感）。 */
    public static android.graphics.drawable.Drawable ripple(Context c, int baseColor) {
        android.content.res.ColorStateList tint = android.content.res.ColorStateList
                .valueOf(Color.argb(40, 255, 255, 255));
        return new android.graphics.drawable.RippleDrawable(tint,
                new android.graphics.drawable.ColorDrawable(baseColor), null);
    }

    /** 系统可点击背景（列表行 / 弹层项）。 */
    public static android.graphics.drawable.Drawable pressable(Context c) {
        android.util.TypedValue tv = new android.util.TypedValue();
        c.getTheme().resolveAttribute(android.R.attr.selectableItemBackground, tv, true);
        return c.getResources().getDrawable(tv.resourceId, c.getTheme());
    }

    /** 底部弹层背景：上圆角、elev 底色。 */
    public static GradientDrawable sheetBackground(Context c) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(ELEV);
        float r = dp(c, 18);
        d.setCornerRadii(new float[]{r, r, r, r, 0, 0, 0, 0});
        return d;
    }

    public static LinearLayout.LayoutParams lp(int w, int h) {
        return new LinearLayout.LayoutParams(w, h);
    }

    public static LinearLayout.LayoutParams lp(int w, int h, int weight) {
        LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(w, h);
        p.weight = weight;
        return p;
    }

    /** 顶栏：左侧标题（weight 1），右侧留给调用方加按钮。 */
    public static LinearLayout topBar(Context c, String title) {
        LinearLayout bar = new LinearLayout(c);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setBackgroundColor(SIDE);
        bar.setPadding(dp(c, 12), dp(c, 6), dp(c, 8), dp(c, 6));
        bar.addView(titleText(c, title), lp(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1));
        return bar;
    }

    public static TextView titleText(Context c, String title) {
        TextView t = new TextView(c);
        t.setText(title);
        t.setTextSize(17);
        t.setTextColor(TEXT);
        t.setSingleLine(true);
        t.setEllipsize(android.text.TextUtils.TruncateAt.END);
        return t;
    }

    /** 顶栏右侧文字按钮（圆角浅底）。 */
    public static TextView action(Context c, String label) {
        TextView t = new TextView(c);
        t.setText(label);
        t.setTextSize(14);
        t.setTextColor(ACCENT2);
        t.setGravity(Gravity.CENTER);
        t.setPadding(dp(c, 12), dp(c, 7), dp(c, 12), dp(c, 7));
        t.setBackground(round(c, ELEV, 6));
        return t;
    }

    /** 纯文字图标按钮（返回 / ⋮）。 */
    public static TextView iconButton(Context c, String glyph, int color) {
        TextView t = new TextView(c);
        t.setText(glyph);
        t.setTextSize(18);
        t.setTextColor(color);
        t.setGravity(Gravity.CENTER);
        t.setPadding(dp(c, 12), dp(c, 6), dp(c, 12), dp(c, 6));
        return t;
    }

    /** 右下角悬浮 ＋ 按钮。 */
    public static TextView fab(Context c) {
        TextView t = new TextView(c);
        t.setText("\uFF0B");
        t.setTextSize(22);
        t.setTextColor(Color.WHITE);
        t.setGravity(Gravity.CENTER);
        t.setBackground(round(c, ACCENT, 28));
        t.setElevation(dp(c, 6));
        return t;
    }

    /** 列表行：标题 + 副标题 + 右侧 ⋮。返回容器，内部 tag 供复用查找。 */
    public static LinearLayout row(Context c) {
        LinearLayout row = new LinearLayout(c);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(dp(c, 16), dp(c, 10), dp(c, 8), dp(c, 10));
        return row;
    }

    public static LinearLayout textColumn(Context c) {
        LinearLayout col = new LinearLayout(c);
        col.setOrientation(LinearLayout.VERTICAL);
        return col;
    }

    public static TextView primary(Context c) {
        TextView t = new TextView(c);
        t.setTextSize(14.5f);
        t.setTextColor(TEXT);
        t.setSingleLine(true);
        t.setEllipsize(android.text.TextUtils.TruncateAt.END);
        return t;
    }

    public static TextView secondary(Context c) {
        TextView t = new TextView(c);
        t.setTextSize(12);
        t.setTextColor(TEXT3);
        t.setSingleLine(true);
        t.setEllipsize(android.text.TextUtils.TruncateAt.END);
        t.setPadding(0, dp(c, 3), 0, 0);
        return t;
    }

    public static View divider(Context c) {
        View v = new View(c);
        v.setBackgroundColor(BORDER);
        v.setLayoutParams(new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, 1));
        return v;
    }
}
