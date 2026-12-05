package com.notecode.cards;

import android.content.Context;
import android.view.View;
import android.view.ViewGroup;
import android.widget.BaseAdapter;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.notecode.data.CardInfo;
import com.notecode.ui.Ui;
import com.notecode.util.CardQuery;
import com.notecode.util.Texts;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;

/** 卡片管理器的行：来源标题 + 卡组/状态 + 到期 + ⋮。 */
final class CardRows extends BaseAdapter {
    interface Host {
        void onMore(CardInfo card);
    }

    private final Context ctx;
    private final Host host;
    private final List<CardInfo> items = new ArrayList<CardInfo>();
    private boolean selecting;
    private Set<String> selected;

    CardRows(Context ctx, Host host) {
        this.ctx = ctx;
        this.host = host;
    }

    void setData(List<CardInfo> data, boolean selecting, Set<String> selected) {
        items.clear();
        items.addAll(data);
        this.selecting = selecting;
        this.selected = selected;
        notifyDataSetChanged();
    }

    @Override
    public int getCount() {
        return items.size();
    }

    @Override
    public CardInfo getItem(int position) {
        return items.get(position);
    }

    @Override
    public long getItemId(int position) {
        return position;
    }

    @Override
    public View getView(int position, View convertView, ViewGroup parent) {
        LinearLayout row = convertView instanceof LinearLayout
                ? (LinearLayout) convertView : build();
        TextView title = (TextView) row.findViewWithTag("title");
        TextView sub = (TextView) row.findViewWithTag("sub");
        TextView more = (TextView) row.findViewWithTag("more");
        CardInfo c = items.get(position);
        boolean picked = selecting && selected != null && selected.contains(c.id);
        String prefix = selecting ? (picked ? "☑ " : "☐ ") : "";
        title.setText(prefix + Texts.titleOf(c.source));
        title.setTextColor(picked ? Ui.ACCENT2 : Ui.TEXT);
        String due = c.due == null || c.due.isEmpty() ? "-" : c.due.replace("T", " ");
        if (due.length() > 16) due = due.substring(0, 16);
        sub.setText(c.deck + " · " + CardQuery.label(c.state)
                + (c.suspended ? " · " + ctx.getString(com.notecode.app.R.string.ne_paused)
                : "") + " · " + due);
        more.setVisibility(selecting ? View.GONE : View.VISIBLE);
        // 同样不能用主 tag 存位置（会覆盖查找用的 "more" tag，回收复用时空指针）
        more.setTag(com.notecode.app.R.id.tag_pos, position);
        more.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                Object tag = v.getTag(com.notecode.app.R.id.tag_pos);
                if (tag instanceof Integer) host.onMore(items.get((Integer) tag));
            }
        });
        return row;
    }

    private LinearLayout build() {
        LinearLayout row = Ui.row(ctx);
        LinearLayout col = Ui.textColumn(ctx);
        TextView title = Ui.primary(ctx);
        title.setTag("title");
        col.addView(title);
        TextView sub = Ui.secondary(ctx);
        sub.setTag("sub");
        col.addView(sub);
        row.addView(col, Ui.lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        TextView more = Ui.iconButton(ctx, "⋮", Ui.TEXT3);
        more.setTag("more");
        row.addView(more);
        return row;
    }
}
