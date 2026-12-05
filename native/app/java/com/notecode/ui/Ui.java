package com.notecode.ui;

import android.content.Context;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.notecode.util.Radius;

/**
 * 通用 UI：白底、1px 分隔线、圆角卡片、蓝色强调色。
 *
 * 刻意不做渐变 / 磨砂 / 光晕 —— 上一版那套「玻璃 + 光晕」看着像设计稿，
 * 打开一看不是那么回事。这里只留能对得上内容的东西。
 *
 * 圆角一律走 {@link Radius}：这一版把原来「一律方角」的钳制放开了，
 * 页面里传的 8/10/20 才真的画得出来。
 */
public final class Ui {
    private static final float MAX_RADIUS = Radius.MAX;

    // 调色板：值在 apply(context) 里按「跟随系统 / 深色 / 浅色」重赋。
    public static int BG = Color.parseColor("#FFFFFF");
    public static int SIDE = Color.parseColor("#FFFFFF");
    public static int ELEV = Color.parseColor("#FFFFFF");
    public static int BORDER = Color.parseColor("#E0E0E0");
    public static int TEXT = Color.parseColor("#212121");
    public static int TEXT2 = Color.parseColor("#5F6368");
    public static int TEXT3 = Color.parseColor("#9AA0A6");
    public static int ACCENT = Color.parseColor("#1976D2");
    public static int ACCENT2 = Color.parseColor("#1565C0");
    public static int BAD = Color.parseColor("#D32F2F");
    /** 主色的 12% 透明版本（选中底色 / 浅强调块）。 */
    public static int ACCENT_SOFT = Color.parseColor("#1F1976D2");
    /** 计数三色：新卡蓝 / 学习中橙 / 待复习绿（Anki 的约定）。 */
    public static int COUNT_NEW = Color.parseColor("#1976D2");
    public static int COUNT_LEARN = Color.parseColor("#EF6C00");
    public static int COUNT_DUE = Color.parseColor("#2E7D32");

    private static boolean dark = false;

    public static boolean isDark() {
        return dark;
    }

    /** 切页效果：fade（淡入淡出）/ none（无效果，直接换页）。 */
    public static final String TRANSITION_FADE = "fade";
    public static final String TRANSITION_NONE = "none";

    public static String transitionPref(Context c) {
        String v = c.getSharedPreferences("notecode", Context.MODE_PRIVATE)
                .getString("transition", TRANSITION_FADE);
        return v == null ? TRANSITION_FADE : v;
    }

    public static void setTransitionPref(Context c, String value) {
        c.getSharedPreferences("notecode", Context.MODE_PRIVATE)
                .edit().putString("transition", value).apply();
    }

    public static boolean fadeEnabled(Context c) {
        return TRANSITION_FADE.equals(transitionPref(c));
    }

    public static String transitionLabel(Context c) {
        return fadeEnabled(c) ? c.getString(com.notecode.app.R.string.ne_transition_fade)
                : c.getString(com.notecode.app.R.string.ne_transition_none);
    }

    /** 主题偏好：system / dark / light（与 Flutter 版 prefs 里的 theme 取值一致）。 */
    public static String themePref(Context c) {
        String v = c.getSharedPreferences("notecode", Context.MODE_PRIVATE)
                .getString("theme", "system");
        return v == null ? "system" : v;
    }

    public static void setThemePref(Context c, String value) {
        c.getSharedPreferences("notecode", Context.MODE_PRIVATE)
                .edit().putString("theme", value).apply();
    }

    public static String themeLabel(Context c) {
        String v = themePref(c);
        if ("dark".equals(v)) return c.getString(com.notecode.app.R.string.ne_theme_dark);
        if ("light".equals(v)) return c.getString(com.notecode.app.R.string.ne_theme_light);
        return c.getString(com.notecode.app.R.string.ne_theme_system);
    }

    // ── 字体（MiSans，裁到常用字，见 app/assets/fonts）──────────
    private static final String FONT_LIGHT = "fonts/misans-light.ttf";
    private static final String FONT_REGULAR = "fonts/misans-regular.ttf";
    private static final String FONT_BOLD = "fonts/misans-bold.ttf";
    private static final java.util.Map<Integer, Typeface> FONTS =
            new java.util.HashMap<Integer, Typeface>();

    /** 按字重取字体（400 常规 / 700 粗体 / 300 细体）；读不到就回退系统字体。 */
    public static Typeface font(Context c, int weight) {
        Integer key = weight >= 700 ? 700 : (weight <= 300 ? 300 : 400);
        Typeface cached = FONTS.get(key);
        if (cached != null) return cached;
        Typeface tf = null;
        try {
            String path = key == 700 ? FONT_BOLD : (key == 300 ? FONT_LIGHT : FONT_REGULAR);
            tf = Typeface.createFromAsset(c.getAssets(), path);
        } catch (Throwable ignored) {
            tf = null;
        }
        if (tf == null) tf = Typeface.DEFAULT;
        FONTS.put(key, tf);
        return tf;
    }

    /** 把整棵视图树的中文字体换成 MiSans：粗体用 700，其余用 400。 */
    public static void decorate(android.view.View root) {
        if (root == null) return;
        if (root instanceof TextView) {
            TextView t = (TextView) root;
            Typeface tf = t.getTypeface();
            boolean bold = tf != null && tf.isBold();
            t.setTypeface(font(t.getContext(), bold ? 700 : 400));
        }
        if (root instanceof android.view.ViewGroup) {
            android.view.ViewGroup g = (android.view.ViewGroup) root;
            for (int i = 0; i < g.getChildCount(); i++) decorate(g.getChildAt(i));
        }
    }

    /** 每个页面 onCreate 第一件事调用：按偏好与系统设置套调色板。 */
    public static void apply(Context c) {
        String pref = themePref(c);
        boolean systemDark = (c.getResources().getConfiguration().uiMode
                & android.content.res.Configuration.UI_MODE_NIGHT_MASK)
                == android.content.res.Configuration.UI_MODE_NIGHT_YES;
        dark = "dark".equals(pref) || ("system".equals(pref) && systemDark);
        if (dark) {
            // AnkiDroid 夜间：深灰底 + 稍亮的分隔线，不加任何彩色底
            BG = Color.parseColor("#303030");
            SIDE = Color.parseColor("#212121");
            ELEV = Color.parseColor("#3C3C3C");
            BORDER = Color.parseColor("#4A4A4A");
            TEXT = Color.parseColor("#EDEDED");
            TEXT2 = Color.parseColor("#BDBDBD");
            TEXT3 = Color.parseColor("#8C8C8C");
            ACCENT = Color.parseColor("#64B5F6");
            ACCENT2 = Color.parseColor("#90CAF9");
            BAD = Color.parseColor("#EF9A9A");
            COUNT_NEW = Color.parseColor("#64B5F6");
            COUNT_LEARN = Color.parseColor("#FFB74D");
            COUNT_DUE = Color.parseColor("#81C784");
        } else {
            // 白天：纯白底 + 灰分隔线 + 蓝色强调
            BG = Color.parseColor("#FFFFFF");
            SIDE = Color.parseColor("#FFFFFF");
            ELEV = Color.parseColor("#FFFFFF");
            BORDER = Color.parseColor("#E0E0E0");
            TEXT = Color.parseColor("#212121");
            TEXT2 = Color.parseColor("#5F6368");
            TEXT3 = Color.parseColor("#9AA0A6");
            ACCENT = Color.parseColor("#1976D2");
            ACCENT2 = Color.parseColor("#1565C0");
            BAD = Color.parseColor("#D32F2F");
            COUNT_NEW = Color.parseColor("#1976D2");
            COUNT_LEARN = Color.parseColor("#EF6C00");
            COUNT_DUE = Color.parseColor("#2E7D32");
        }
        ACCENT_SOFT = (ACCENT & 0x00FFFFFF) | (0x1F << 24);
        if (c instanceof android.app.Activity) {
            final android.app.Activity act = (android.app.Activity) c;
            act.getWindow().getDecorView().post(new Runnable() {
                @Override
                public void run() {
                    decorate(act.getWindow().getDecorView());
                }
            });
            android.view.Window w = act.getWindow();
            // 窗口底色先按当前主题刷一遍：切换页面时那一帧就不会闪出主题默认的白/黑
            w.setBackgroundDrawable(new android.graphics.drawable.ColorDrawable(BG));
            w.setStatusBarColor(dark ? Color.parseColor("#212121") : Color.parseColor("#FFFFFF"));
            w.setNavigationBarColor(dark ? Color.parseColor("#212121") : Color.parseColor("#FFFFFF"));
            w.getDecorView().setSystemUiVisibility(dark ? 0
                    : android.view.View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR);
        }
    }

    /**
     * 进页面：内容从透明淡入（220ms）。
     *
     * 为什么不给窗口加转场动画：`overridePendingTransition` 是**窗口级**动画，
     * 前一页先消失、新页从全透明淡上来，中间那几帧能看到桌面 —— 那就是「闪屏」。
     * 这里窗口一直不透明（底色就是页面底色），只有内容在透明度上动，所以不会闪。
     */
    public static void fadeIn(android.view.View root) {
        if (root == null) return;
        if (!fadeEnabled(root.getContext())) {
            root.setAlpha(1f);
            return;
        }
        root.setAlpha(0f);
        root.animate().alpha(1f).setDuration(220)
                .setInterpolator(new android.view.animation.DecelerateInterpolator())
                .start();
    }

    /**
     * 离开页面：内容淡出（110ms）后再执行 [then]（切换 Activity）。
     * 淡出时窗口底色露出来，和下一页的底色是同一块颜色，所以接得上、不会闪。
     */
    public static void fadeOut(android.view.View root, final Runnable then) {
        if (root == null) {
            then.run();
            return;
        }
        root.animate().alpha(0f).setDuration(110)
                .setInterpolator(new android.view.animation.AccelerateInterpolator())
                .withEndAction(then).start();
    }

    private Ui() {}

    public static int dp(Context c, float v) {
        return Math.round(TypedValue.applyDimension(
                TypedValue.COMPLEX_UNIT_DIP, v, c.getResources().getDisplayMetrics()));
    }

    /** 圆角矩形（半径按 {@link Radius} 夹到 0–26dp）。 */
    public static GradientDrawable round(Context c, int color, float radiusDp) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(color);
        d.setCornerRadius(dp(c, Math.min(radiusDp, MAX_RADIUS)));
        return d;
    }

    /** 圆角 + 细边框（输入框、卡片用）。 */
    public static GradientDrawable roundBorder(Context c, int color, float radiusDp) {
        GradientDrawable d = round(c, color, radiusDp);
        d.setStroke(Math.max(1, dp(c, 1f)), BORDER);
        return d;
    }

    /** 点击水波纹（列表行 / 顶栏按钮）。 */
    public static android.graphics.drawable.Drawable ripple(Context c, int baseColor) {
        android.content.res.ColorStateList tint = android.content.res.ColorStateList
                .valueOf(Color.argb(40, 0, 0, 0));
        return new android.graphics.drawable.RippleDrawable(tint,
                new android.graphics.drawable.ColorDrawable(baseColor), null);
    }

    /** 圆角卡片上的水波纹：遮罩跟着卡片圆角走，波纹不会溢出四角。 */
    public static android.graphics.drawable.Drawable pressableRounded(Context c, float radiusDp) {
        android.content.res.ColorStateList tint = android.content.res.ColorStateList
                .valueOf(Color.argb(36, 0, 0, 0));
        GradientDrawable mask = round(c, Color.WHITE, radiusDp);
        GradientDrawable body = roundBorder(c, ELEV, radiusDp);
        return new android.graphics.drawable.RippleDrawable(tint, body, mask);
    }

    /** 系统可点击背景（列表行 / 弹层项）。 */
    public static android.graphics.drawable.Drawable pressable(Context c) {
        android.util.TypedValue tv = new android.util.TypedValue();
        c.getTheme().resolveAttribute(android.R.attr.selectableItemBackground, tv, true);
        return c.getResources().getDrawable(tv.resourceId, c.getTheme());
    }

    /** 底部弹层背景：一块圆角卡片 + 1px 边线。 */
    public static GradientDrawable sheetBackground(Context c) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(ELEV);
        d.setCornerRadius(dp(c, Radius.SHEET));
        d.setStroke(Math.max(1, dp(c, 1f)), BORDER);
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
        bar.setBackground(barBackground(c));
        bar.setPadding(dp(c, 16), dp(c, 6), dp(c, 8), dp(c, 6));
        bar.addView(titleText(c, title), lp(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1));
        return bar;
    }

    public static TextView titleText(Context c, String title) {
        TextView t = new TextView(c);
        t.setText(title);
        t.setTextSize(17f);
        t.setTypeface(font(c, 700));
        t.setTextColor(TEXT);
        t.setSingleLine(true);
        t.setEllipsize(android.text.TextUtils.TruncateAt.END);
        return t;
    }

    /** 顶栏右侧文字按钮（纯文字，Anki 式的低调按钮）。 */
    public static TextView action(Context c, String label) {
        TextView t = new TextView(c);
        t.setText(label);
        t.setTextSize(13.5f);
        t.setTextColor(ACCENT);
        t.setGravity(Gravity.CENTER);
        t.setPadding(dp(c, 10), dp(c, 6), dp(c, 10), dp(c, 6));
        t.setBackground(ripple(c, SIDE));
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

    /** 右下角悬浮 ＋ 按钮（圆形，蓝色）。 */
    public static TextView fab(Context c) {
        TextView t = new TextView(c);
        t.setText("\uFF0B");
        t.setTextSize(22);
        t.setTextColor(Color.WHITE);
        t.setGravity(Gravity.CENTER);
        GradientDrawable bg = new GradientDrawable();
        bg.setShape(GradientDrawable.OVAL);
        bg.setColor(ACCENT);
        t.setBackground(bg);
        t.setElevation(dp(c, 6));
        return t;
    }

    /** 列表行：标题 + 副标题 + 右侧 ⋮。 */
    public static LinearLayout row(Context c) {
        LinearLayout row = new LinearLayout(c);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(dp(c, 16), dp(c, 12), dp(c, 8), dp(c, 12));
        row.setBackground(pressable(c));
        return row;
    }

    public static LinearLayout textColumn(Context c) {
        LinearLayout col = new LinearLayout(c);
        col.setOrientation(LinearLayout.VERTICAL);
        return col;
    }

    public static TextView primary(Context c) {
        TextView t = new TextView(c);
        t.setTextSize(15.5f);
        t.setTextColor(TEXT);
        t.setTypeface(font(c, 400));
        t.setSingleLine(true);
        t.setEllipsize(android.text.TextUtils.TruncateAt.END);
        return t;
    }

    public static TextView secondary(Context c) {
        TextView t = new TextView(c);
        t.setTextSize(12.5f);
        t.setTextColor(TEXT3);
        t.setTypeface(font(c, 400));
        t.setSingleLine(true);
        t.setEllipsize(android.text.TextUtils.TruncateAt.END);
        t.setPadding(0, dp(c, 3), 0, 0);
        return t;
    }

    /** 1px 发丝线（比 divider 更浅，用在分组之间）。 */
    public static View hairline(Context c) {
        View v = new View(c);
        v.setBackgroundColor(BORDER);
        v.setLayoutParams(new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, Math.max(1, dp(c, 0.5f))));
        return v;
    }

    /** Anki 没有投影：保留方法名是为了不牵动几十处调用点。 */
    public static void lift(android.view.View v, float dp) {
        v.setElevation(0f);
    }

    /** 页面背景：纯色，没有渐变。 */
    public static android.graphics.drawable.Drawable background(Context c) {
        return new android.graphics.drawable.ColorDrawable(BG);
    }

    /** 输入框 / 筛选 chip 的底：白底 + 1px 边框，方角。 */
    public static GradientDrawable glass(Context c, float radiusDp) {
        return roundBorder(c, ELEV, radiusDp);
    }

    /** 列表卡的底：和 glass 一样是平的，只是名字留给旧调用点。 */
    public static GradientDrawable glassCard(Context c, float radiusDp) {
        return roundBorder(c, ELEV, radiusDp);
    }

    /** 顶栏背景：纯色 + 底部 1px 分隔线。 */
    public static android.graphics.drawable.Drawable barBackground(Context c) {
        return edgeLine(c, SIDE, Gravity.BOTTOM);
    }

    /** 底部导航背景：纯色 + 顶部 1px 分隔线。 */
    public static android.graphics.drawable.Drawable tabBackground(Context c) {
        return edgeLine(c, SIDE, Gravity.TOP);
    }

    /** 纯色 + 一条边上的 1px 分隔线（顶栏 / 标签栏共用）。 */
    private static android.graphics.drawable.Drawable edgeLine(Context c, int color, int edge) {
        GradientDrawable body = new GradientDrawable();
        body.setColor(color);
        GradientDrawable line = new GradientDrawable();
        line.setColor(BORDER);
        android.graphics.drawable.LayerDrawable ld =
                new android.graphics.drawable.LayerDrawable(
                        new android.graphics.drawable.Drawable[] {body, line});
        ld.setLayerGravity(1, edge | Gravity.FILL_HORIZONTAL);
        ld.setLayerHeight(1, Math.max(1, dp(c, 1f)));
        return ld;
    }

    public static View divider(Context c) {
        View v = new View(c);
        v.setBackgroundColor(BORDER);
        v.setLayoutParams(new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, Math.max(1, dp(c, 1f))));
        return v;
    }
}
