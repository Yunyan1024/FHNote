package com.notecode.ui;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.notecode.app.R;

/**
 * 设计系统：把 Flutter 版（theme.dart + NavigationBar + FAB + BottomSheet）的观感搬过来。
 *
 * 一条规矩：页面不要再自己拼颜色/字号/内边距，全部走这里，这样各页才一致。
 */
public final class Design {
    /** 顶栏高度（Flutter AppBar 默认 56dp）。 */
    public static final int TOP_BAR = 56;
    /** 底部导航高度（M3 NavigationBar 约 80dp）。 */
    public static final int NAV_BAR = 80;

    private Design() {}

    // ── 顶栏 ─────────────────────────────────────
    public static LinearLayout topBar(Context c, String title) {
        LinearLayout bar = new LinearLayout(c);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setBackgroundColor(Ui.BG);
        bar.setPadding(Ui.dp(c, 16), 0, Ui.dp(c, 8), 0);
        bar.setLayoutParams(new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, Ui.dp(c, TOP_BAR)));

        TextView t = new TextView(c);
        t.setText(title);
        t.setTextSize(15);
        t.setTypeface(Typeface.DEFAULT, Typeface.BOLD);
        t.setTextColor(Ui.TEXT);
        t.setSingleLine(true);
        t.setEllipsize(android.text.TextUtils.TruncateAt.END);
        bar.addView(t, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        return bar;
    }

    /** 顶栏上的图标按钮（返回 / ⋮ / 激光…）。 */
    public static TextView iconAction(Context c, String glyph) {
        TextView t = new TextView(c);
        t.setText(glyph);
        t.setTextSize(18);
        t.setTextColor(Ui.TEXT);
        t.setGravity(Gravity.CENTER);
        t.setBackground(Ui.ripple(c, Ui.SIDE));
        t.setPadding(Ui.dp(c, 10), Ui.dp(c, 8), Ui.dp(c, 10), Ui.dp(c, 8));
        return t;
    }

    /** 顶栏文字按钮（强调色）。 */
    public static TextView textAction(Context c, String label) {
        TextView t = new TextView(c);
        t.setText(label);
        t.setTextSize(14);
        t.setTextColor(Ui.ACCENT2);
        t.setGravity(Gravity.CENTER);
        t.setPadding(Ui.dp(c, 10), Ui.dp(c, 8), Ui.dp(c, 10), Ui.dp(c, 8));
        return t;
    }

    // ── 底部导航（三个 Tab，和高亮药丸）──────────
    public static LinearLayout bottomNav(final Activity act, int selected) {
        LinearLayout bar = new LinearLayout(act);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setBackgroundColor(Ui.SIDE);
        bar.setPadding(Ui.dp(act, 8), Ui.dp(act, 6), Ui.dp(act, 8), Ui.dp(act, 6));
        bar.setLayoutParams(new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, Ui.dp(act, NAV_BAR)));

        String[] labels = {act.getString(R.string.ne_docs_tab),
                act.getString(R.string.ne_cards), act.getString(R.string.ne_settings)};
        String[] icons = {"▤", "▦", "⚙"};
        Class<?>[] targets = {com.notecode.docs.DocsActivity.class,
                com.notecode.cards.CardsActivity.class,
                com.notecode.settings.SettingsActivity.class};

        for (int i = 0; i < labels.length; i++) {
            bar.addView(tab(act, labels[i], icons[i], i == selected, targets[i], i, selected));
        }
        return bar;
    }

    private static View tab(final Activity act, String label, String icon, boolean active,
                            final Class<?> target, final int index, final int selected) {
        LinearLayout col = new LinearLayout(act);
        col.setOrientation(LinearLayout.VERTICAL);
        col.setGravity(Gravity.CENTER);
        if (active) {
            GradientDrawable bg = Ui.round(act, (Ui.ACCENT2 & 0x00FFFFFF) | (0x3A << 24), 16);
            col.setBackground(bg);
        }
        TextView ic = new TextView(act);
        ic.setText(icon);
        ic.setTextSize(22);
        ic.setGravity(Gravity.CENTER);
        ic.setTextColor(active ? Ui.ACCENT2 : Ui.TEXT3);
        col.addView(ic);
        TextView tx = new TextView(act);
        tx.setText(label);
        tx.setTextSize(12);
        tx.setPadding(0, Ui.dp(act, 2), 0, 0);
        tx.setTextColor(active ? Ui.ACCENT2 : Ui.TEXT3);
        tx.setTypeface(Typeface.DEFAULT, active ? Typeface.BOLD : Typeface.NORMAL);
        col.addView(tx);
        col.setPadding(Ui.dp(act, 10), Ui.dp(act, 4), Ui.dp(act, 10), Ui.dp(act, 4));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp.setMargins(Ui.dp(act, 6), 0, Ui.dp(act, 6), 0);
        col.setLayoutParams(lp);
        col.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                if (index == selected) return;
                Intent i = new Intent(act, target);
                i.addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION);
                act.startActivity(i);
                act.finish();
            }
        });
        return col;
    }

    // ── 悬浮 ＋ ──────────────────────────────────
    /** 右下角 FAB，浮在内容之上（56dp，圆角 16，带阴影）。 */
    public static TextView fab(final Context c, View.OnClickListener onClick) {
        TextView t = new TextView(c);
        t.setText("＋");
        t.setTextSize(24);
        t.setTextColor(Color.WHITE);
        t.setGravity(Gravity.CENTER);
        GradientDrawable bg = new GradientDrawable();
        bg.setColor(Ui.ACCENT);
        bg.setCornerRadius(Ui.dp(c, 16));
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

    /** 从底部弹出的菜单，观感对齐 Flutter 的 showModalBottomSheet + ListTile。 */
    public static void sheet(Activity act, String title, String[] items, final OnPick onPick) {
        final android.app.Dialog dialog = new android.app.Dialog(act,
                android.R.style.Theme_Translucent_NoTitleBar);
        WindowSetup.apply(dialog);
        LinearLayout root = new LinearLayout(act);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.sheetBackground(act));
        root.setPadding(0, Ui.dp(act, 12), 0, Ui.dp(act, 16));

        if (title != null && !title.isEmpty()) {
            TextView t = new TextView(act);
            t.setText(title);
            t.setTextSize(14);
            t.setTextColor(Ui.TEXT2);
            t.setPadding(Ui.dp(act, 20), Ui.dp(act, 8), Ui.dp(act, 20), Ui.dp(act, 10));
            root.addView(t);
        }
        for (int i = 0; i < items.length; i++) {
            final int index = i;
            TextView row = new TextView(act);
            row.setText(items[i]);
            row.setTextSize(16);
            row.setTextColor(Ui.TEXT);
            row.setGravity(Gravity.CENTER_VERTICAL);
            row.setPadding(Ui.dp(act, 20), Ui.dp(act, 15), Ui.dp(act, 20), Ui.dp(act, 15));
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

    /** 确认弹层：对齐 Flutter 的 AlertDialog（居中、圆角 28、右下两个文字按钮）。 */
    public static void confirm(Activity act, String title, String message, final Runnable onOk) {
        final android.app.Dialog dialog = new android.app.Dialog(act,
                android.R.style.Theme_Translucent_NoTitleBar);
        WindowSetup.apply(dialog);
        LinearLayout root = new LinearLayout(act);
        root.setOrientation(LinearLayout.VERTICAL);
        GradientDrawable bg = Ui.round(act, Ui.ELEV, 28);
        root.setBackground(bg);
        root.setPadding(Ui.dp(act, 24), Ui.dp(act, 20), Ui.dp(act, 16), Ui.dp(act, 12));

        TextView t = new TextView(act);
        t.setText(title);
        t.setTextSize(18);
        t.setTextColor(Ui.TEXT);
        t.setTypeface(Typeface.DEFAULT, Typeface.BOLD);
        root.addView(t);

        TextView m = new TextView(act);
        m.setText(message);
        m.setTextSize(14);
        m.setTextColor(Ui.TEXT2);
        m.setLineSpacing(Ui.dp(act, 2), 1f);
        m.setPadding(0, Ui.dp(act, 12), 0, Ui.dp(act, 16));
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
        t.setTextSize(13);
        t.setTextColor(Ui.TEXT2);
        t.setPadding(Ui.dp(c, 4), Ui.dp(c, 16), 0, Ui.dp(c, 8));
        return t;
    }

    /** 圆角卡片底色（设置分组）。 */
    public static LinearLayout card(Context c) {
        LinearLayout box = new LinearLayout(c);
        box.setOrientation(LinearLayout.VERTICAL);
        GradientDrawable bg = Ui.round(c, Ui.ELEV, 8);
        bg.setStroke(Ui.dp(c, 1), Ui.BORDER);
        box.setBackground(bg);
        box.setPadding(0, Ui.dp(c, 4), 0, Ui.dp(c, 4));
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
        t.setTextSize(14.5f);
        t.setTextColor(Ui.TEXT);
        t.setSingleLine(true);
        t.setEllipsize(android.text.TextUtils.TruncateAt.END);
        col.addView(t);
        if (subtitle != null && !subtitle.isEmpty()) {
            TextView s = new TextView(c);
            s.setText(subtitle);
            s.setTextSize(12);
            s.setTextColor(Ui.TEXT3);
            s.setPadding(0, Ui.dp(c, 3), 0, 0);
            s.setSingleLine(true);
            s.setEllipsize(android.text.TextUtils.TruncateAt.END);
            col.addView(s);
        }
        return col;
    }

    /** 空状态：图标 + 主文案 + 副文案 + 主按钮（对齐 Flutter 空首页）。 */
    public static LinearLayout emptyState(Context c, String icon, String title, String subtitle,
                                          String button, View.OnClickListener onClick) {
        LinearLayout box = new LinearLayout(c);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setGravity(Gravity.CENTER_HORIZONTAL);
        box.setPadding(Ui.dp(c, 24), Ui.dp(c, 80), Ui.dp(c, 24), Ui.dp(c, 24));

        TextView ic = new TextView(c);
        ic.setText(icon);
        ic.setTextSize(34);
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
            s.setTextSize(12);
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
            b.setPadding(Ui.dp(c, 20), Ui.dp(c, 10), Ui.dp(c, 20), Ui.dp(c, 10));
            GradientDrawable bg = Ui.round(c, Ui.ACCENT, 10);
            b.setBackground(bg);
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
