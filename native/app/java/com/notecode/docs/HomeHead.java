package com.notecode.docs;

import android.app.Activity;
import android.text.Editable;
import android.text.TextWatcher;
import android.view.Gravity;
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
 * v0.15 起搜索框不再单独占一行 —— 它顶上原来的「方恒笔记」标题位置去了
 * （`DocsActivity` 把它塞进顶栏），所以这里只负责造框、造提示，放哪儿由页面决定。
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
    private final EditText field;
    private final LinearLayout hintRow;
    private final TextView hint;

    HomeHead(Activity activity, Listener listener) {
        this.activity = activity;
        this.listener = listener;
        this.field = buildField();
        this.hintRow = new LinearLayout(activity);
        hintRow.setOrientation(LinearLayout.VERTICAL);
        this.hint = new TextView(activity);
        hint.setTextSize(13f);
        hint.setTextColor(Ui.TEXT3);
        hint.setPadding(Ui.dp(activity, 16), Ui.dp(activity, 6), 0, Ui.dp(activity, 6));
        hint.setVisibility(View.GONE);
        hintRow.addView(hint);
    }

    /** 搜索框本体：顶栏里直接放它，同一个实例换页面复用（文字不丢）。 */
    EditText field() {
        return field;
    }

    /** 搜不到时的那句提示：平时高度为 0，不吃版面。 */
    View hintView() {
        return hintRow;
    }

    private EditText buildField() {
        EditText f = new EditText(activity);
        f.setHint(R.string.ne_search_hint);
        f.setSingleLine(true);
        f.setTextSize(13.5f);
        f.setTextColor(Ui.TEXT);
        f.setHintTextColor(Ui.TEXT3);
        f.setGravity(Gravity.CENTER_VERTICAL);
        f.setBackground(Ui.glass(activity, Radius.FIELD));
        f.setPadding(Ui.dp(activity, 12), 0, Ui.dp(activity, 12), 0);
        f.addTextChangedListener(new TextWatcher() {
            @Override
            public void beforeTextChanged(CharSequence s, int a, int b, int c) {}

            @Override
            public void onTextChanged(CharSequence s, int a, int b, int c) {}

            @Override
            public void afterTextChanged(Editable s) {
                listener.onQueryChanged(s.toString());
            }
        });
        return f;
    }

    /** 搜索框在一行里占满剩下的宽度（高度固定，顶栏 52dp 里放得下）。 */
    ViewGroup.LayoutParams fieldParams(int heightDp) {
        return Ui.lp(0, Ui.dp(activity, heightDp), 1);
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
