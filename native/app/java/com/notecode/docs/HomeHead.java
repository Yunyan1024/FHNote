package com.notecode.docs;

import android.app.Activity;
import android.text.Editable;
import android.text.TextWatcher;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.notecode.app.R;
import com.notecode.data.Entry;
import com.notecode.ui.Ui;
import com.notecode.util.Radius;

import java.util.ArrayList;
import java.util.List;

/**
 * 首页头部：一个搜索框 + 搜不到时的一句提示。
 *
 * 「全部 / 笔记 / 表格 / 导图」筛选和「最近打开」横排都已删掉 ——
 * 这是笔记软件的首页，不是检索工具，列表里有什么就看什么。
 */
final class HomeHead {
    interface Listener {
        void onQueryChanged(String query);
    }

    private final Activity activity;
    private final Listener listener;
    private final LinearLayout holder;
    private final EditText field;
    private final TextView hint;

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
        field.setBackground(Ui.glass(activity, Radius.pill(44)));
        field.setPadding(Ui.dp(activity, 12), Ui.dp(activity, 6),
                Ui.dp(activity, 12), Ui.dp(activity, 6));
        LinearLayout.LayoutParams flp = Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT);
        flp.leftMargin = Ui.dp(activity, 12);
        flp.rightMargin = Ui.dp(activity, 12);
        flp.topMargin = Ui.dp(activity, 8);
        flp.bottomMargin = Ui.dp(activity, 4);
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

        hint = new TextView(activity);
        hint.setTextSize(13f);
        hint.setTextColor(Ui.TEXT3);
        hint.setPadding(Ui.dp(activity, 16), Ui.dp(activity, 6), 0, Ui.dp(activity, 6));
        hint.setVisibility(View.GONE);
        holder.addView(hint);
    }

    LinearLayout view() {
        return holder;
    }

    /** 搜索结果为空时给一句人话提示。 */
    void showEmptyHint(String query, boolean on) {
        if (!on) {
            hint.setVisibility(View.GONE);
            return;
        }
        hint.setText(activity.getString(R.string.ne_search_empty, query));
        hint.setVisibility(View.VISIBLE);
    }

    /** 按类型过一遍（筛选 UI 已删，逻辑留着给搜索复用）。 */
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
