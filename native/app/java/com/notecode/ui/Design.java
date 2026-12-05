package com.notecode.ui;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.drawable.GradientDrawable;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.notecode.app.R;
import com.notecode.util.Radius;

/**
 * 设计系统：Anki 那种「打开就能用」的样子 —— 顶部一条标题栏、
 * 列表用 1px 线分隔、底部三个纯文字标签、右下角一个蓝色 ＋。
 *
 * 一条规矩：页面不要再自己拼颜色/字号/内边距，全部走这里，这样各页才一致。
 */
public final class Design {
    /** 顶栏高度。 */
    public static final int TOP_BAR = 52;
    /** 底部导航高度。 */
    public static final int NAV_BAR = 58;

    private Design() {}

    // ── 顶栏 ─────────────────────────────────────
    public static LinearLayout topBar(Context c, String title) {
        LinearLayout bar = topBarBare(c);
        bar.addView(Ui.titleText(c, title), new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        return bar;
    }

    /** 空顶栏：不塞标题，留给调用方自己放（首页把搜索框直接放进来）。 */
    public static LinearLayout topBarBare(Context c) {
        LinearLayout bar = new LinearLayout(c);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setBackground(Ui.barBackground(c));
        bar.setPadding(Ui.dp(c, 16), 0, Ui.dp(c, 6), 0);
        bar.setLayoutParams(new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, Ui.dp(c, TOP_BAR)));
        return bar;
    }

    /** 顶栏上的图标按钮（返回 / ⋮ / 激光…）。 */
    public static TextView iconAction(Context c, String glyph) {
        TextView t = new TextView(c);
        t.setText(glyph);
        t.setTextSize(18);
        t.setTextColor(Ui.TEXT);
        t.setGravity(Gravity.CENTER);
        t.setPadding(Ui.dp(c, 10), Ui.dp(c, 8), Ui.dp(c, 10), Ui.dp(c, 8));
        t.setBackground(Ui.ripple(c, Ui.SIDE));
        return t;
    }

    /** 顶栏文字按钮（强调色）。 */
    public static TextView textAction(Context c, String label) {
        TextView t = new TextView(c);
        t.setText(label);
        t.setTextSize(14);
        t.setTextColor(Ui.ACCENT);
        t.setGravity(Gravity.CENTER);
        t.setPadding(Ui.dp(c, 10), Ui.dp(c, 8), Ui.dp(c, 10), Ui.dp(c, 8));
        t.setBackground(Ui.ripple(c, Ui.SIDE));
        return t;
    }

    // ── 底部导航（三个标签，纯图标 + 文字，无药丸）────
    public static LinearLayout bottomNav(final Activity act, int selected) {
        LinearLayout bar = new LinearLayout(act);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setBackground(Ui.tabBackground(act));
        bar.setPadding(Ui.dp(act, 4), Ui.dp(act, 5), Ui.dp(act, 4), Ui.dp(act, 7));
        bar.setLayoutParams(new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, Ui.dp(act, NAV_BAR)));

        String[] labels = {act.getString(R.string.ne_docs_tab),
                act.getString(R.string.ne_cards), act.getString(R.string.ne_settings)};
        int[] icons = {Icons.SHELF, Icons.CARDS, Icons.GEAR};
        Class<?>[] targets = {com.notecode.docs.DocsActivity.class,
                com.notecode.cards.CardsActivity.class,
                com.notecode.settings.SettingsActivity.class};
        for (int i = 0; i < labels.length; i++) {
            bar.addView(tab(act, labels[i], icons[i], i == selected, targets[i], i, selected));
        }
        return bar;
    }

    private static View tab(final Activity act, String label, int icon, boolean active,
                            final Class<?> target, final int index, final int selected) {
        LinearLayout col = new LinearLayout(act);
        col.setOrientation(LinearLayout.VERTICAL);
        col.setGravity(Gravity.CENTER);
        int color = active ? Ui.ACCENT : Ui.TEXT3;

        // 图标固定装进 22dp 的方框里画，三个标签的框一样大，字才跟图标对齐
        col.addView(Icons.of(act, icon, color, 22));

        TextView tx = new TextView(act);
        tx.setText(label);
        tx.setTextSize(11f);
        // 关掉字体自带的行高留白（Android 默认 includeFontPadding=true），
        // 否则文字会被顶下去，看起来跟图标不在一条中轴上
        tx.setIncludeFontPadding(false);
        tx.setGravity(Gravity.CENTER);
        tx.setTextColor(color);
        tx.setTypeface(Ui.font(act, active ? 700 : 400));
        LinearLayout.LayoutParams tlp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        tlp.topMargin = Ui.dp(act, 2);
        tx.setLayoutParams(tlp);
        col.addView(tx);

        col.setLayoutParams(new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        col.setOnClickListener(new View.OnClickListener() {
            private boolean busy;

            @Override
            public void onClick(View v) {
                if (index == selected || busy) return;
                busy = true;
                if (!Ui.fadeEnabled(act)) {
                    // 设置里选了「无效果」：直接换页，窗口也不做转场
                    Intent plain = new Intent(act, target);
                    act.startActivity(plain);
                    act.finish();
                    act.overridePendingTransition(0, 0);
                    return;
                }
                // 真正的淡入淡出：当前页内容先淡出（110ms），再换页让新页淡入（220ms）。
                // 全程窗口不透明、底色一致，所以不会出现「先黑/先白一帧」的闪屏。
                final View content = act.findViewById(android.R.id.content);
                Ui.fadeOut(content, new Runnable() {
                    @Override
                    public void run() {
                        Intent i = new Intent(act, target);
                        act.startActivity(i);
                        act.finish();
                        act.overridePendingTransition(0, 0);
                    }
                });
            }
        });
        return col;
    }

    // ── 悬浮 ＋ ──────────────────────────────────
    /** 右下角 FAB（56dp，圆形，蓝色，带一点阴影好按到）。 */
    public static TextView fab(final Context c, View.OnClickListener onClick) {
        TextView t = new TextView(c);
        t.setText("＋");
        t.setTextSize(22);
        t.setTextColor(Color.WHITE);
        t.setGravity(Gravity.CENTER);
        GradientDrawable bg = new GradientDrawable();
        bg.setShape(GradientDrawable.OVAL);
        bg.setColor(Ui.ACCENT);
        t.setBackground(bg);
        t.setElevation(Ui.dp(c, 6));
        t.setOnClickListener(onClick);
        return t;
    }

    /** 把 FAB 放进容器右下角（16dp 边距）。 */
    public static void attachFab(FrameLayout stage, TextView fab) {
        FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(
                Ui.dp(stage.getContext(), 56), Ui.dp(stage.getContext(), 56),
                Gravity.BOTTOM | Gravity.END);
        lp.setMargins(0, 0, Ui.dp(stage.getContext(), 16), Ui.dp(stage.getContext(), 16));
        stage.addView(fab, lp);
    }

    // ── 底部弹层（替代 AlertDialog 的菜单）────────
    public interface OnPick {
        void onPick(int index);
    }

    /** 从底部弹出的菜单：一块纯色 + 1px 分隔线，每项 48dp 高。 */
    public static void sheet(Activity act, String title, String[] items, final OnPick onPick) {
        final android.app.Dialog dialog = new android.app.Dialog(act,
                android.R.style.Theme_Translucent_NoTitleBar);
        WindowSetup.apply(dialog);
        LinearLayout root = new LinearLayout(act);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.sheetBackground(act));
        root.setClipToOutline(true);
        root.setPadding(0, Ui.dp(act, 10), 0, Ui.dp(act, 16));

        if (title != null && !title.isEmpty()) {
            TextView t = new TextView(act);
            t.setText(title);
            t.setTextSize(13);
            t.setTextColor(Ui.TEXT2);
            t.setPadding(Ui.dp(act, 20), Ui.dp(act, 8), Ui.dp(act, 20), Ui.dp(act, 10));
            root.addView(t);
            root.addView(Ui.divider(act));
        }
        for (int i = 0; i < items.length; i++) {
            final int index = i;
            TextView row = new TextView(act);
            row.setText(items[i]);
            row.setTextSize(15.5f);
            row.setTextColor(Ui.TEXT);
            row.setGravity(Gravity.CENTER_VERTICAL);
            row.setPadding(Ui.dp(act, 20), Ui.dp(act, 14), Ui.dp(act, 20), Ui.dp(act, 14));
            row.setBackground(Ui.pressable(act));
            row.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    dialog.dismiss();
                    onPick.onPick(index);
                }
            });
            root.addView(row);
        }
        FrameLayout holder = new FrameLayout(act);
        holder.setPadding(Ui.dp(act, 8), 0, Ui.dp(act, 8), Ui.dp(act, 10));
        holder.addView(root, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM));
        holder.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                dialog.dismiss();
            }
        });
        dialog.setContentView(holder);
        dialog.show();
    }

    /** 确认弹层：居中、白底方角、右下两个文字按钮。 */
    public static void confirm(Activity act, String title, String message, final Runnable onOk) {
        final android.app.Dialog dialog = new android.app.Dialog(act,
                android.R.style.Theme_Translucent_NoTitleBar);
        WindowSetup.apply(dialog);
        LinearLayout root = new LinearLayout(act);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.roundBorder(act, Ui.ELEV, Radius.CARD));
        root.setPadding(Ui.dp(act, 20), Ui.dp(act, 18), Ui.dp(act, 12), Ui.dp(act, 10));

        TextView t = new TextView(act);
        t.setText(title);
        t.setTextSize(17);
        t.setTextColor(Ui.TEXT);
        t.setTypeface(Ui.font(act, 700));
        root.addView(t);

        TextView m = new TextView(act);
        m.setText(message);
        m.setTextSize(14);
        m.setTextColor(Ui.TEXT2);
        m.setLineSpacing(Ui.dp(act, 2), 1f);
        m.setPadding(0, Ui.dp(act, 12), 0, Ui.dp(act, 14));
        root.addView(m);

        LinearLayout row = new LinearLayout(act);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.END);
        TextView cancel = textAction(act, act.getString(R.string.ne_cancel));
        TextView ok = textAction(act, act.getString(R.string.ne_ok));
        cancel.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                dialog.dismiss();
            }
        });
        ok.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                dialog.dismiss();
                onOk.run();
            }
        });
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.leftMargin = Ui.dp(act, 8);
        row.addView(cancel, lp);
        row.addView(ok, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        root.addView(row);

        FrameLayout holder = new FrameLayout(act);
        int width = (int) (act.getResources().getDisplayMetrics().widthPixels * 0.86f);
        FrameLayout.LayoutParams rootLp = new FrameLayout.LayoutParams(
                width, ViewGroup.LayoutParams.WRAP_CONTENT, Gravity.CENTER);
        rootLp.setMargins(Ui.dp(act, 20), 0, Ui.dp(act, 20), 0);
        holder.addView(root, rootLp);
        dialog.setContentView(holder);
        dialog.show();
    }

    // ── 列表 / 区块 ───────────────────────────────
    /** 分段标题（设置页 / 首页都用）。 */
    public static TextView section(Context c, String text) {
        TextView t = new TextView(c);
        t.setText(text);
        t.setTextSize(12.5f);
        t.setTextColor(Ui.TEXT3);
        t.setPadding(Ui.dp(c, 16), Ui.dp(c, 16), 0, Ui.dp(c, 6));
        return t;
    }

    /** 分组底（设置页）：白底 + 1px 边框，方角。 */
    public static LinearLayout card(Context c) {
        LinearLayout box = new LinearLayout(c);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setBackground(Ui.roundBorder(c, Ui.ELEV, Radius.CARD));
        box.setPadding(0, Ui.dp(c, 2), 0, Ui.dp(c, 2));
        return box;
    }

    /** 列表行：主标题 + 副标题 + 右侧箭头/⋮。 */
    public static LinearLayout row(Context c) {
        LinearLayout row = new LinearLayout(c);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(Ui.dp(c, 16), Ui.dp(c, 12), Ui.dp(c, 12), Ui.dp(c, 12));
        row.setBackground(Ui.pressable(c));
        return row;
    }

    public static LinearLayout textColumn(Context c, String title, String subtitle) {
        LinearLayout col = new LinearLayout(c);
        col.setOrientation(LinearLayout.VERTICAL);
        TextView t = new TextView(c);
        t.setText(title);
        t.setTextSize(15.5f);
        t.setTextColor(Ui.TEXT);
        t.setSingleLine(true);
        t.setEllipsize(android.text.TextUtils.TruncateAt.END);
        col.addView(t);
        if (subtitle != null && !subtitle.isEmpty()) {
            TextView s = new TextView(c);
            s.setText(subtitle);
            s.setTextSize(12.5f);
            s.setTextColor(Ui.TEXT3);
            s.setPadding(0, Ui.dp(c, 3), 0, 0);
            s.setSingleLine(true);
            s.setEllipsize(android.text.TextUtils.TruncateAt.END);
            col.addView(s);
        }
        return col;
    }

    /** 空状态：图标 + 主文案 + 副文案 + 主按钮。 */
    public static LinearLayout emptyState(Context c, String icon, String title, String subtitle,
                                          String button, View.OnClickListener onClick) {
        LinearLayout box = new LinearLayout(c);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(Ui.dp(c, 24), Ui.dp(c, 80), Ui.dp(c, 24), Ui.dp(c, 24));

        TextView ic = new TextView(c);
        ic.setText(icon);
        ic.setTextSize(30);
        ic.setTextColor(Ui.TEXT3);
        box.addView(ic);
        TextView t = new TextView(c);
        t.setText(title);
        t.setTextSize(15);
        t.setTextColor(Ui.TEXT);
        t.setPadding(0, Ui.dp(c, 12), 0, 0);
        box.addView(t);
        if (subtitle != null && !subtitle.isEmpty()) {
            TextView s = new TextView(c);
            s.setText(subtitle);
            s.setTextSize(12.5f);
            s.setTextColor(Ui.TEXT2);
            s.setPadding(0, Ui.dp(c, 6), 0, 0);
            box.addView(s);
        }
        if (button != null) {
            TextView b = new TextView(c);
            b.setText(button);
            b.setTextSize(14);
            b.setTextColor(Color.WHITE);
            b.setGravity(Gravity.CENTER);
            b.setPadding(Ui.dp(c, 22), Ui.dp(c, 10), Ui.dp(c, 22), Ui.dp(c, 10));
            b.setBackground(Ui.round(c, Ui.ACCENT, Radius.pill(38)));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.topMargin = Ui.dp(c, 18);
            b.setLayoutParams(lp);
            if (onClick != null) b.setOnClickListener(onClick);
            box.addView(b);
        }
        return box;
    }
}
