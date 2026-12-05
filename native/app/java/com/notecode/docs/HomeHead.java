package com.notecode.docs;

import android.app.Activity;
import android.text.Editable;
import android.text.TextWatcher;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.HorizontalScrollView;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.notecode.app.R;
import com.notecode.data.Entry;
import com.notecode.ui.Ui;

import java.util.ArrayList;
import java.util.List;

/**
 * 首页头部（对齐 Flutter v0.7.1）：搜索框 + 类型 chips + 「最近打开」横排。
 * 只管画和回调，过滤逻辑在 DocsActivity。
 */
final class HomeHead {
    interface Listener {
        void onQueryChanged(String query);

        void onFilterChanged(String type);

        void onOpenRecent(Entry row);
    }

    private static final String[] TYPES = {
            "all", "note", "db", "map"
    };

    private final Activity activity;
    private final Listener listener;
    private final LinearLayout holder;
    private final EditText field;
    private final LinearLayout chips;
    private final HorizontalScrollView recentWrap;
    private final LinearLayout recentRow;
    private String filter = "all";

    HomeHead(Activity activity, Listener listener) {
        this.activity = activity;
        this.listener = listener;
        this.holder = new LinearLayout(activity);
        holder.setOrientation(LinearLayout.VERTICAL);

        field = new EditText(activity);
        field.setHint(R.string.ne_search_hint);
        field.setSingleLine(true);
        field.setTextSize(13.5f);
        field.setTextColor(Ui.TEXT);
        field.setHintTextColor(Ui.TEXT3);
        field.setBackground(Ui.glass(activity, 30));
        field.setPadding(Ui.dp(activity, 12), Ui.dp(activity, 6),
                Ui.dp(activity, 12), Ui.dp(activity, 6));
        LinearLayout.LayoutParams flp = Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT);
        flp.leftMargin = Ui.dp(activity, 12);
        flp.rightMargin = Ui.dp(activity, 12);
        flp.topMargin = Ui.dp(activity, 8);
        holder.addView(field, flp);
        field.addTextChangedListener(new TextWatcher() {
            @Override
            public void beforeTextChanged(CharSequence s, int a, int b, int c) {}

            @Override
            public void onTextChanged(CharSequence s, int a, int b, int c) {}

            @Override
            public void afterTextChanged(Editable s) {
                listener.onQueryChanged(s.toString());
            }
        });

        chips = new LinearLayout(activity);
        chips.setOrientation(LinearLayout.HORIZONTAL);
        chips.setPadding(Ui.dp(activity, 12), Ui.dp(activity, 6), Ui.dp(activity, 12), 0);
        for (String type : TYPES) {
            chips.addView(chip(type));
        }
        holder.addView(chips, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        recentWrap = new HorizontalScrollView(activity);
        recentWrap.setHorizontalScrollBarEnabled(false);
        recentRow = new LinearLayout(activity);
        recentRow.setOrientation(LinearLayout.HORIZONTAL);
        recentRow.setPadding(Ui.dp(activity, 12), Ui.dp(activity, 4),
                Ui.dp(activity, 12), Ui.dp(activity, 4));
        recentWrap.addView(recentRow, Ui.lp(ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
        holder.addView(recentWrap, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
    }

    LinearLayout view() {
        return holder;
    }

    private TextView chip(final String type) {
        TextView t = new TextView(activity);
        t.setText(labelOf(type));
        t.setTextSize(12f);
        t.setGravity(Gravity.CENTER);
        t.setPadding(Ui.dp(activity, 11), Ui.dp(activity, 5),
                Ui.dp(activity, 11), Ui.dp(activity, 5));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.rightMargin = Ui.dp(activity, 8);
        t.setLayoutParams(lp);
        t.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                filter = type;
                paintChips();
                listener.onFilterChanged(type);
            }
        });
        return t;
    }

    private void paintChips() {
        for (int i = 0; i < chips.getChildCount() && i < TYPES.length; i++) {
            TextView t = (TextView) chips.getChildAt(i);
            boolean on = TYPES[i].equals(filter);
            t.setTextColor(on ? Ui.ACCENT2 : Ui.TEXT2);
            t.setBackground(on ? Ui.round(activity, Ui.ACCENT_SOFT, 999) : Ui.glass(activity, 999));
        }
    }

    private int labelOf(String type) {
        if ("note".equals(type)) return R.string.ne_filter_note;
        if ("db".equals(type)) return R.string.ne_filter_db;
        if ("map".equals(type)) return R.string.ne_filter_map;
        return R.string.ne_filter_all;
    }

    /** 「最近打开」横排：最多 [max] 条，点一下直接进。传空列表就整块隐藏。 */
    void setRecent(List<Entry> rows, int max) {
        recentRow.removeAllViews();
        if (rows.isEmpty()) {
            recentWrap.setVisibility(View.GONE);
            return;
        }
        recentWrap.setVisibility(View.VISIBLE);
        TextView title = new TextView(activity);
        title.setText(R.string.ne_recent);
        title.setTextSize(12f);
        title.setTextColor(Ui.TEXT3);
        LinearLayout.LayoutParams tlp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        tlp.rightMargin = Ui.dp(activity, 8);
        title.setLayoutParams(tlp);
        recentRow.addView(title);
        int n = 0;
        for (final Entry e : rows) {
            if (n++ >= max) break;
            TextView card = new TextView(activity);
            card.setText("↩ " + e.title);
            card.setTextSize(12.5f);
            card.setTextColor(Ui.TEXT);
            card.setBackground(Ui.glass(activity, 999));
            card.setPadding(Ui.dp(activity, 11), Ui.dp(activity, 7),
                    Ui.dp(activity, 11), Ui.dp(activity, 7));
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            lp.rightMargin = Ui.dp(activity, 8);
            card.setLayoutParams(lp);
            card.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    listener.onOpenRecent(e);
                }
            });
            recentRow.addView(card);
        }
    }

    /** 搜索结果为空时给一句人话提示。 */
    void showEmptyHint(String query, boolean on) {
        TextView hint = findHint();
        if (!on) {
            if (hint != null) recentRow.removeView(hint);
            return;
        }
        if (hint == null) {
            hint = new TextView(activity);
            hint.setTextSize(13f);
            hint.setTextColor(Ui.TEXT3);
            hint.setPadding(Ui.dp(activity, 4), Ui.dp(activity, 6), 0, Ui.dp(activity, 6));
            hint.setTag("empty-hint");
            recentRow.addView(hint);
        }
        hint.setText(activity.getString(R.string.ne_search_empty, query));
        recentWrap.setVisibility(View.VISIBLE);
    }

    private TextView findHint() {
        for (int i = 0; i < recentRow.getChildCount(); i++) {
            View v = recentRow.getChildAt(i);
            if ("empty-hint".equals(String.valueOf(v.getTag()))) return (TextView) v;
        }
        return null;
    }

    /** 按当前筛选把条目过一遍（搜索用同一条规则）。 */
    static boolean passes(String filter, String kind) {
        if ("all".equals(filter)) return true;
        if ("note".equals(filter)) return "note".equals(kind);
        if ("db".equals(filter)) return "database".equals(kind);
        return "mindmap".equals(kind);
    }

    static List<Entry> filter(List<Entry> rows, String filter) {
        List<Entry> out = new ArrayList<Entry>();
        for (Entry e : rows) {
            if (passes(filter, e.kind)) out.add(e);
        }
        return out;
    }
}
