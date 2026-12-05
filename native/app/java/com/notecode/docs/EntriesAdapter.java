package com.notecode.docs;

import android.content.Context;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.BaseAdapter;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.notecode.data.Entry;
import com.notecode.ui.Ui;
import com.notecode.util.Radius;
import com.notecode.util.Texts;

import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Set;

/** 文档列表的适配器：文件夹（›）/ 笔记（标题 + 时间 + 预览）+ 右侧 ⋮。 */
final class EntriesAdapter extends BaseAdapter {
    private final Context ctx;
    private final List<Entry> items = new ArrayList<Entry>();
    private Set<String> selected;
    private boolean selecting;
    private final View.OnClickListener moreClick;

    EntriesAdapter(Context ctx, View.OnClickListener moreClick) {
        this.ctx = ctx;
        this.moreClick = moreClick;
    }

    void setData(List<Entry> data) {
        items.clear();
        items.addAll(data);
        notifyDataSetChanged();
    }

    void setSelecting(boolean on, Set<String> selected) {
        this.selecting = on;
        this.selected = selected;
        notifyDataSetChanged();
    }

    @Override
    public int getCount() {
        return items.size();
    }

    @Override
    public Entry getItem(int position) {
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
        LinearLayout col = (LinearLayout) row.findViewWithTag("col");
        TextView title = (TextView) col.findViewWithTag("title");
        TextView sub = (TextView) col.findViewWithTag("sub");
        TextView chevron = (TextView) row.findViewWithTag("chevron");
        TextView more = (TextView) row.findViewWithTag("more");

        Entry e = items.get(position);
        boolean picked = selecting && selected != null && selected.contains(e.path);
        String prefix = e.folder ? (picked ? "☑ " : "☐ ") : "";
        if (!selecting) prefix = e.folder ? "📁 " : "";
        title.setText(prefix + e.title);
        title.setTextColor(picked ? Ui.ACCENT2 : Ui.TEXT);

        if (e.folder) {
            sub.setVisibility(View.GONE);
            chevron.setVisibility(View.VISIBLE);
        } else {
            String preview = e.preview == null ? "" : e.preview;
            if (preview.length() > 32) preview = preview.substring(0, 32) + "\u2026";
            sub.setVisibility(View.VISIBLE);
            sub.setText(Texts.dateTime(new Date(e.modified))
                    + (preview.isEmpty() ? "" : "   " + preview));
            chevron.setVisibility(View.GONE);
        }
        more.setVisibility(selecting ? View.GONE : View.VISIBLE);
        // 注意：不能用 more.setTag(path) —— 那会把查视图用的 "more" tag 覆盖掉，
        // 列表回收复用时就 findViewWithTag("more") 拿到 null → 空指针闪退（1.12.0 的 bug）。
        more.setTag(com.notecode.app.R.id.tag_path, e.path);
        more.setOnClickListener(moreClick);
        return row;
    }

    private LinearLayout build() {
        LinearLayout row = new LinearLayout(ctx);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        // 圆角卡片行：左右留边、行间留缝，四角才看得出来（分隔线在页面里换成透明间距）
        row.setPadding(Ui.dp(ctx, 14), Ui.dp(ctx, 12), Ui.dp(ctx, 8), Ui.dp(ctx, 12));
        row.setBackground(Ui.pressableRounded(ctx, Radius.ROW));
        LinearLayout col = Ui.textColumn(ctx);
        col.setTag("col");
        TextView title = Ui.primary(ctx);
        title.setTag("title");
        col.addView(title);
        TextView sub = Ui.secondary(ctx);
        sub.setTag("sub");
        col.addView(sub);
        row.addView(col, Ui.lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));

        TextView chevron = Ui.iconButton(ctx, "›", Ui.TEXT3);
        chevron.setTag("chevron");
        chevron.setTextSize(16);
        row.addView(chevron);
        TextView more = Ui.iconButton(ctx, "⋮", Ui.TEXT3);
        more.setTag("more");
        more.setTextSize(18);
        row.addView(more);
        return row;
    }
}
