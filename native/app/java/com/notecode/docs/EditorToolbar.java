package com.notecode.docs;

import android.content.Context;
import android.view.ViewGroup;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.notecode.ui.Ui;

/** 底部编辑工具栏：可横向滚动，按钮回调到 Activity 执行 Markdown 操作。 */
final class EditorToolbar extends HorizontalScrollView {
    interface OnAction {
        void onAction(String key);
    }

    private static final String[][] ITEMS = {
            {"undo", "↶"}, {"redo", "↷"},
            {"h1", "H1"}, {"h2", "H2"}, {"bold", "B"}, {"italic", "I"},
            {"strike", "S"}, {"highlight", "=="}, {"code", "`"},
            {"quote", "❝"}, {"ul", "•"}, {"todo", "☑"},
            {"hr", "—"}, {"image", "🖼"},
    };

    EditorToolbar(Context c, final OnAction onAction) {
        super(c);
        LinearLayout bar = new LinearLayout(c);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setBackgroundColor(Ui.SIDE);
        bar.setPadding(Ui.dp(c, 6), Ui.dp(c, 6), Ui.dp(c, 6), Ui.dp(c, 6));
        for (String[] item : ITEMS) {
            bar.addView(button(c, item[0], item[1], onAction));
        }
        addView(bar, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        setBackgroundColor(Ui.SIDE);
    }

    private TextView button(Context c, final String key, String label, final OnAction onAction) {
        TextView t = new TextView(c);
        t.setText(label);
        t.setTextSize(14);
        t.setTextColor(Ui.TEXT2);
        t.setMinWidth(Ui.dp(c, 38));
        t.setPadding(Ui.dp(c, 8), Ui.dp(c, 7), Ui.dp(c, 8), Ui.dp(c, 7));
        t.setGravity(android.view.Gravity.CENTER);
        t.setBackground(Ui.round(c, Ui.ELEV, 13));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.rightMargin = Ui.dp(c, 5);
        t.setLayoutParams(lp);
        t.setOnClickListener(new OnClickListener() {
            @Override
            public void onClick(android.view.View v) {
                onAction.onAction(key);
            }
        });
        return t;
    }
}
