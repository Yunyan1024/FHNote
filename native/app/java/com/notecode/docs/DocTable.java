package com.notecode.docs;

import android.content.Context;
import android.graphics.Paint;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.notecode.ui.Ui;
import com.notecode.util.MdTable;

import java.util.List;

/**
 * 文档里的 Markdown 表格视图。
 *
 * 解析在纯逻辑 `MdTable` 里（有断言守着）；这里只负责量宽度和摆页面。
 * 列宽 = 按 12sp 真实文字宽度量出来的自然宽度，再交给 `MdTable.distribute`
 * 收放：放得下就铺满，放不下只从最宽的列里收，每列保底 44dp —— 保证
 * 「日期」「类型」这种短列不会被挤成一个字一行的竖排。
 */
final class DocTable extends LinearLayout {
    private static final float TEXT_SP = 12f;

    DocTable(Context c, String raw) {
        super(c);
        setOrientation(VERTICAL);
        List<String[]> rows = MdTable.rows(raw);
        if (rows.isEmpty()) return;
        int cols = 0;
        for (String[] r : rows) cols = Math.max(cols, r.length);
        int[] widths = widths(c, rows, cols);
        for (int i = 0; i < rows.size(); i++) {
            addView(row(c, rows.get(i), widths, cols, i == 0));
            addView(line(c));
        }
    }

    /** 量出每列自然宽度，再按可用宽度分配。 */
    private int[] widths(Context c, List<String[]> rows, int cols) {
        Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        paint.setTextSize(TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP,
                TEXT_SP, c.getResources().getDisplayMetrics()));
        int pad = Ui.dp(c, 12);
        int cap = Ui.dp(c, 240);
        int[] natural = new int[cols];
        for (String[] r : rows) {
            for (int i = 0; i < cols && i < r.length; i++) {
                int w = (int) Math.ceil(paint.measureText(r[i])) + pad;
                natural[i] = Math.max(natural[i], Math.min(w, cap));
            }
        }
        int available = c.getResources().getDisplayMetrics().widthPixels - Ui.dp(c, 32);
        return MdTable.distribute(natural, Math.max(available, Ui.dp(c, 200)), Ui.dp(c, 44));
    }

    private View row(Context c, String[] cells, int[] widths, int cols, boolean header) {
        LinearLayout row = new LinearLayout(c);
        row.setOrientation(HORIZONTAL);
        row.setGravity(Gravity.TOP);
        for (int i = 0; i < cols; i++) {
            TextView cell = new TextView(c);
            cell.setText(i < cells.length ? cells[i] : "");
            cell.setTextSize(TEXT_SP);
            cell.setTextColor(header ? Ui.TEXT : Ui.TEXT2);
            if (header) cell.setTypeface(Ui.font(c, 700));
            cell.setLineSpacing(Ui.dp(c, 1), 1f);
            cell.setPadding(Ui.dp(c, 6), Ui.dp(c, 5), Ui.dp(c, 6), Ui.dp(c, 5));
            row.addView(cell, new LinearLayout.LayoutParams(widths[i],
                    LayoutParams.WRAP_CONTENT));
        }
        return row;
    }

    private View line(Context c) {
        View v = new View(c);
        v.setBackgroundColor(Ui.BORDER);
        v.setLayoutParams(new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, Math.max(1, Ui.dp(c, 1))));
        return v;
    }
}
