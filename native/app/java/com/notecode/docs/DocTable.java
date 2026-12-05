package com.notecode.docs;

import android.content.Context;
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
 * 解析与拆分在纯逻辑 `MdTable` 里（有断言守着），这里只负责摆页面：
 * 列宽按内容分权重、表头加粗、行与行之间 1px 分隔线。
 */
final class DocTable extends LinearLayout {
    DocTable(Context c, String raw) {
        super(c);
        setOrientation(VERTICAL);
        List<String[]> rows = MdTable.rows(raw);
        if (rows.isEmpty()) return;
        int cols = 0;
        for (String[] r : rows) cols = Math.max(cols, r.length);
        int[] weights = MdTable.weights(rows, cols);
        for (int i = 0; i < rows.size(); i++) {
            addView(row(c, rows.get(i), weights, cols, i == 0));
            addView(line(c));
        }
    }

    private View row(Context c, String[] cells, int[] weights, int cols, boolean header) {
        LinearLayout row = new LinearLayout(c);
        row.setOrientation(HORIZONTAL);
        row.setGravity(Gravity.TOP);
        for (int i = 0; i < cols; i++) {
            TextView cell = new TextView(c);
            cell.setText(i < cells.length ? cells[i] : "");
            cell.setTextSize(12f);
            cell.setTextColor(header ? Ui.TEXT : Ui.TEXT2);
            if (header) cell.setTypeface(Ui.font(c, 700));
            cell.setLineSpacing(Ui.dp(c, 1), 1f);
            cell.setPadding(Ui.dp(c, 6), Ui.dp(c, 5), Ui.dp(c, 6), Ui.dp(c, 5));
            row.addView(cell, new LinearLayout.LayoutParams(0,
                    LayoutParams.WRAP_CONTENT, weights[i]));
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
