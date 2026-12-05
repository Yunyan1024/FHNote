package com.notecode.settings;

import android.app.Activity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.notecode.ui.Ui;
import com.notecode.util.Radius;

/**
 * 设置页的分组卡片：一个标题 + 若干行，行之间 1px 分隔线，最后一行不留线。
 *
 * 之前每个设置行各自是一张「浮起来的卡」，行和行之间空 8dp，看着像十几个碎片；
 * 现在按 Anki / Android 设置的习惯收成「分组 + 组内分隔线」。
 */
final class SettingGroup {
    private final Activity act;
    private final LinearLayout list;
    private LinearLayout card;
    private int rows;

    SettingGroup(Activity act, LinearLayout list) {
        this.act = act;
        this.list = list;
    }

    /** 分组标题（自带上方留白）。 */
    void title(int textRes) {
        card = null;
        rows = 0;
        TextView t = new TextView(act);
        t.setText(textRes);
        t.setTextSize(12f);
        t.setTextColor(Ui.TEXT3);
        t.setPadding(Ui.dp(act, 4), Ui.dp(act, 18), 0, Ui.dp(act, 6));
        list.addView(t);
    }

    /** 一行：标题 + 值（可选）+ 右侧 ›（点了才有）。 */
    void row(int titleRes, String value, View.OnClickListener onClick) {
        addRow(build(titleRes, value, false), onClick);
    }

    /** 可带未读红点的一行（更新记录用）。 */
    void rowMarked(int titleRes, String value, boolean mark, View.OnClickListener onClick) {
        addRow(build(titleRes, value, mark), onClick);
    }

    private void addRow(View row, View.OnClickListener onClick) {
        ensureCard();
        if (rows > 0) card.addView(Ui.divider(act));
        card.addView(row);
        rows++;
        if (onClick != null) row.setOnClickListener(onClick);
    }

    private void ensureCard() {
        if (card != null) return;
        card = new LinearLayout(act);
        card.setOrientation(LinearLayout.VERTICAL);
        card.setBackground(Ui.roundBorder(act, Ui.ELEV, Radius.CARD));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = Ui.dp(act, 4);
        card.setLayoutParams(lp);
        list.addView(card);
        rows = 0;
    }

    private LinearLayout build(int titleRes, String value, boolean mark) {
        LinearLayout row = Ui.row(act);
        LinearLayout col = Ui.textColumn(act);

        LinearLayout titleRow = new LinearLayout(act);
        titleRow.setOrientation(LinearLayout.HORIZONTAL);
        TextView t = Ui.primary(act);
        t.setText(titleRes);
        titleRow.addView(t);
        if (mark) {
            TextView dot = new TextView(act);
            dot.setText(" ●");
            dot.setTextColor(Ui.BAD);
            dot.setTextSize(9);
            titleRow.addView(dot);
        }
        col.addView(titleRow);

        if (value != null && !value.isEmpty()) {
            TextView sub = Ui.secondary(act);
            sub.setText(value);
            col.addView(sub);
        }
        row.addView(col, Ui.lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        row.addView(Ui.iconButton(act, "›", Ui.TEXT3));
        return row;
    }
}
