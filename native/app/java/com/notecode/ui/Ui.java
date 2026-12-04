package com.notecode.ui;

import android.content.Context;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

/** 自绘通用 UI：色值与 Flutter 版 theme.dart 对齐，不用 Material Components。 */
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

    /** 顶栏：左侧标题 + 右侧留给调用方加按钮。 */
    public static LinearLayout topBar(Context c, String title) {
        LinearLayout bar = new LinearLayout(c);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setBackgroundColor(SIDE);
        bar.setPadding(dp(c, 16), dp(c, 6), dp(c, 8), dp(c, 6));

        TextView t = new TextView(c);
        t.setText(title);
        t.setTextSize(17);
        t.setTextColor(TEXT);
        bar.addView(t, new LinearLayout.LayoutParams(0,
                LinearLayout.LayoutParams.WRAP_CONTENT, 1f));
        return bar;
    }

    public static TextView action(Context c, String label) {
        TextView t = new TextView(c);
        t.setText(label);
        t.setTextSize(15);
        t.setTextColor(ACCENT2);
        t.setGravity(Gravity.CENTER);
        t.setPadding(dp(c, 14), dp(c, 8), dp(c, 14), dp(c, 8));
        t.setBackground(round(c, ELEV, 6));
        return t;
    }

    public static LinearLayout.LayoutParams lp(int w, int h) {
        return new LinearLayout.LayoutParams(w, h);
    }
}
