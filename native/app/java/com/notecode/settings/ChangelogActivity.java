package com.notecode.settings;

import android.app.Activity;
import android.content.Intent;
import android.os.Bundle;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import com.notecode.app.R;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.util.Changelog;
import com.notecode.util.Radius;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.util.List;

/**
 * 更新记录：按版本倒序列出公告，每版下面挂着这一版自己的 PRD 与开发计划；
 * 被替换掉的老资料（旧更新记录 / 旧 PRD / 旧开发计划）统一收在最下面的折叠块里。
 * 打开即记为已读（设置页的红点消失）。
 */
public class ChangelogActivity extends Activity {
    static final String ASSET = "docs/changelog.md";
    static final String SEEN_KEY = "changelog_seen";

    /** 折叠块里的历史资料：assets/docs 下的路径 ↔ 显示名。 */
    private static final String[] HISTORY_ASSETS = {
            "history/changelog-0.x.md",
            "history/PRD-flutter-v1.5.md",
            "history/plan-flutter.md",
    };
    private static final int[] HISTORY_LABELS = {
            R.string.ne_history_changelog,
            R.string.ne_history_prd,
            R.string.ne_history_plan,
    };

    private LinearLayout historyList;
    private TextView historyArrow;
    private boolean historyOpen;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        List<Changelog.Entry> entries = Changelog.parse(asset(ASSET));

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.background(root.getContext()));
        root.addView(Design.topBar(this, getString(R.string.ne_changelog)),
                Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                        ViewGroup.LayoutParams.WRAP_CONTENT));

        ScrollView sv = new ScrollView(this);
        LinearLayout list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        list.setPadding(Ui.dp(this, 12), Ui.dp(this, 12), Ui.dp(this, 12), Ui.dp(this, 32));
        for (Changelog.Entry e : entries) {
            list.addView(versionCard(e));
        }
        list.addView(historyBlock());
        sv.addView(list);
        root.addView(sv, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);

        // 打开就算已读
        getSharedPreferences(WorkspacePaths.PREFS, MODE_PRIVATE).edit()
                .putString(SEEN_KEY, Changelog.latest(entries)).apply();
    }

    // ── 一版公告 ─────────────────────────────────
    private LinearLayout versionCard(Changelog.Entry e) {
        LinearLayout box = Design.card(this);
        box.setPadding(Ui.dp(this, 14), Ui.dp(this, 12), Ui.dp(this, 14), Ui.dp(this, 14));

        TextView title = Ui.primary(this);
        title.setText("v" + e.version + (e.date.isEmpty() ? "" : "  ·  " + e.date));
        box.addView(title);
        for (String item : e.items) {
            TextView line = Ui.secondary(this);
            line.setText("· " + item);
            line.setSingleLine(false);
            line.setPadding(0, Ui.dp(this, 6), 0, 0);
            box.addView(line);
        }
        if (e.hasDocs()) box.addView(docLinks(e));

        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = Ui.dp(this, 10);
        box.setLayoutParams(lp);
        return box;
    }

    /** 这一版对应的 PRD / 开发计划入口。 */
    private LinearLayout docLinks(Changelog.Entry e) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setPadding(0, Ui.dp(this, 12), 0, 0);
        if (!e.prd.isEmpty()) row.addView(assetChip(getString(R.string.ne_doc_prd), e.prd));
        if (!e.plan.isEmpty()) {
            row.addView(assetChip(getString(R.string.ne_doc_plan), e.plan));
        }
        return row;
    }

    private TextView assetChip(String label, final String asset) {
        TextView t = new TextView(this);
        t.setText(label + " \u203A");
        t.setTextSize(12.5f);
        t.setTextColor(Ui.ACCENT);
        t.setBackground(Ui.roundBorder(this, Ui.ELEV, Radius.FIELD));
        t.setPadding(Ui.dp(this, 12), Ui.dp(this, 7), Ui.dp(this, 12), Ui.dp(this, 7));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.rightMargin = Ui.dp(this, 8);
        t.setLayoutParams(lp);
        t.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                openDoc(asset);
            }
        });
        return t;
    }

    // ── 历史资料（默认折叠）─────────────────────
    private LinearLayout historyBlock() {
        LinearLayout wrap = new LinearLayout(this);
        wrap.setOrientation(LinearLayout.VERTICAL);
        wrap.setPadding(0, Ui.dp(this, 22), 0, 0);

        LinearLayout header = Ui.row(this);
        TextView title = Ui.primary(this);
        title.setText(R.string.ne_history);
        header.addView(title, Ui.lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        historyArrow = Ui.iconButton(this, "\u25B8", Ui.TEXT3);
        header.addView(historyArrow);
        header.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                toggleHistory();
            }
        });
        wrap.addView(header);

        TextView hint = Ui.secondary(this);
        hint.setText(R.string.ne_history_hint);
        hint.setPadding(Ui.dp(this, 16), 0, 0, Ui.dp(this, 6));
        wrap.addView(hint);

        historyList = new LinearLayout(this);
        historyList.setOrientation(LinearLayout.VERTICAL);
        historyList.setVisibility(View.GONE);
        for (int i = 0; i < HISTORY_ASSETS.length; i++) {
            historyList.addView(historyRow(getString(HISTORY_LABELS[i]),
                    HISTORY_ASSETS[i]));
            historyList.addView(Ui.divider(this));
        }
        wrap.addView(historyList);
        return wrap;
    }

    private void toggleHistory() {
        historyOpen = !historyOpen;
        historyList.setVisibility(historyOpen ? View.VISIBLE : View.GONE);
        historyArrow.setText(historyOpen ? "\u25BE" : "\u25B8");
    }

    private LinearLayout historyRow(String label, final String asset) {
        LinearLayout row = Ui.row(this);
        TextView title = Ui.primary(this);
        title.setText(label);
        row.addView(title, Ui.lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        row.addView(Ui.iconButton(this, "\u203A", Ui.TEXT3));
        row.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                openDoc(asset);
            }
        });
        return row;
    }

    private void openDoc(String asset) {
        Intent i = new Intent(this, DocViewerActivity.class);
        i.putExtra(DocViewerActivity.EXTRA_ASSET, asset);
        i.putExtra(DocViewerActivity.EXTRA_TITLE, titleOf(asset));
        startActivity(i);
    }

    /** 顶栏标题：`v0.01/PRD.md` → `v0.01/PRD`。 */
    private String titleOf(String asset) {
        String t = asset.endsWith(".md") ? asset.substring(0, asset.length() - 3) : asset;
        return t;
    }

    static String asset(Activity activity, String name) {
        InputStream in = null;
        try {
            in = activity.getAssets().open(name);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buf = new byte[4096];
            int n;
            while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
            return new String(out.toByteArray(), "UTF-8");
        } catch (Exception e) {
            return "";
        } finally {
            if (in != null) {
                try {
                    in.close();
                } catch (Exception ignored) {
                }
            }
        }
    }

    private String asset(String name) {
        return asset(this, name);
    }
}
