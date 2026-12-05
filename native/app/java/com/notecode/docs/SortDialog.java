package com.notecode.docs;

import android.app.Activity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import com.notecode.app.R;
import com.notecode.data.Entry;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;

import java.util.ArrayList;
import java.util.List;

/**
 * 首页排序模式（对齐 Flutter F-97，交互改成 ↑↓ 按钮而不是拖动 —— 原生不引第三方库，
 * 自己写长按拖动容易在真机上打架）。保存后写 `.notecode/order.json`。
 */
final class SortDialog {

    interface OnSave {
        void saved(List<String> paths);
    }

    private SortDialog() {}

    static void show(Activity activity, List<Entry> rows, final OnSave onSave) {
        final List<Entry> items = new ArrayList<Entry>(rows);
        final List<String> paths = new ArrayList<String>();
        for (Entry e : items) paths.add(e.path);

        final LinearLayout box = new LinearLayout(activity);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setPadding(Ui.dp(activity, 12), Ui.dp(activity, 8),
                Ui.dp(activity, 12), Ui.dp(activity, 8));

        ScrollView sv = new ScrollView(activity);
        sv.addView(box);
        final android.app.AlertDialog dialog = new android.app.AlertDialog.Builder(activity)
                .setTitle(R.string.ne_sort_title)
                .setView(sv)
                .setPositiveButton(R.string.ne_save, null)
                .setNegativeButton(R.string.ne_cancel, null)
                .create();
        dialog.show();

        final Runnable repaint = new Runnable() {
            @Override
            public void run() {
                box.removeAllViews();
                for (int i = 0; i < paths.size(); i++) {
                    box.addView(row(activity, items, paths, i, this));
                }
            }
        };
        repaint.run();

        dialog.getButton(android.app.AlertDialog.BUTTON_POSITIVE)
                .setOnClickListener(new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        dialog.dismiss();
                        onSave.saved(new ArrayList<String>(paths));
                    }
                });
    }

    private static View row(final Activity activity, final List<Entry> items,
            final List<String> paths, final int index, final Runnable repaint) {
        final String path = paths.get(index);
        LinearLayout row = Ui.row(activity);
        LinearLayout col = Ui.textColumn(activity);
        TextView title = Ui.primary(activity);
        title.setText(titleOf(items, path));
        col.addView(title);
        row.addView(col, Ui.lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        row.addView(arrow(activity, "↑", index > 0, new Runnable() {
            @Override
            public void run() {
                swap(paths, index, index - 1);
                repaint.run();
            }
        }));
        row.addView(arrow(activity, "↓", index < paths.size() - 1, new Runnable() {
            @Override
            public void run() {
                swap(paths, index, index + 1);
                repaint.run();
            }
        }));
        row.setPadding(0, Ui.dp(activity, 6), 0, Ui.dp(activity, 6));
        return row;
    }

    private static void swap(List<String> paths, int a, int b) {
        String tmp = paths.get(a);
        paths.set(a, paths.get(b));
        paths.set(b, tmp);
    }

    private static TextView arrow(Activity activity, String glyph, boolean enabled,
            final Runnable onClick) {
        TextView t = Design.iconAction(activity, glyph);
        t.setAlpha(enabled ? 1f : 0.3f);
        if (enabled) {
            t.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    onClick.run();
                }
            });
        }
        return t;
    }

    private static String titleOf(List<Entry> items, String path) {
        for (Entry e : items) {
            if (e.path.equals(path)) return e.title;
        }
        return path;
    }
}
