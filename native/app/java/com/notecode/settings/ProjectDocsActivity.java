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
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.util.DocVersion;
import com.notecode.util.Radius;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;

/** 项目文档：PRD / 开发计划 / 融合约定，随 APK 打包（assets/docs）。 */
public class ProjectDocsActivity extends Activity {
    private static final String[][] DOCS = {
            {"PRD.md", "PRD 需求文档"},
            {"plan.md", "开发计划"},
            {"fusion.md", "融合约定"},
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.background(root.getContext()));
        root.addView(Design.topBar(this, getString(R.string.ne_project_docs)), Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        ScrollView sv = new ScrollView(this);
        LinearLayout list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        list.setPadding(Ui.dp(this, 12), Ui.dp(this, 8), Ui.dp(this, 12), Ui.dp(this, 24));
        list.addView(versionChips());
        for (String[] doc : DOCS) {
            list.addView(docRow(doc[0], doc[1]));
            list.addView(Ui.divider(this));
        }
        TextView tip = new TextView(this);
        tip.setText(R.string.ne_docs_tip);
        tip.setTextColor(Ui.TEXT3);
        tip.setTextSize(11.5f);
        tip.setPadding(0, Ui.dp(this, 12), 0, 0);
        list.addView(tip);
        sv.addView(list);
        root.addView(sv, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);
    }

    private LinearLayout docRow(final String asset, String label) {
        LinearLayout row = Ui.row(this);
        LinearLayout col = Ui.textColumn(this);
        TextView title = Ui.primary(this);
        title.setText(label);
        col.addView(title);
        TextView sub = Ui.secondary(this);
        sub.setText(asset);
        col.addView(sub);
        row.addView(col, Ui.lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        row.addView(Ui.iconButton(this, "›", Ui.TEXT3));
        row.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                Intent i = new Intent(ProjectDocsActivity.this, DocViewerActivity.class);
                i.putExtra(DocViewerActivity.EXTRA_ASSET, asset);
                startActivity(i);
            }
        });
        return row;
    }

    /** 顶部两枚版本 chip（对齐 Flutter v1.12 F-109）：版本号从文档正文实时解析。 */
    private LinearLayout versionChips() {
        LinearLayout row = Ui.row(this);
        row.setPadding(0, Ui.dp(this, 4), 0, Ui.dp(this, 10));
        row.addView(chip(getString(R.string.ne_doc_prd), DocVersion.prd(asset("PRD.md"))));
        row.addView(chip(getString(R.string.ne_doc_plan), DocVersion.plan(asset("plan.md"))));
        return row;
    }

    private android.widget.TextView chip(String label, String version) {
        android.widget.TextView t = new android.widget.TextView(this);
        t.setText(label + " " + (version == null ? "—" : version));
        t.setTextSize(12.5f);
        t.setTextColor(Ui.TEXT);
        t.setBackground(Ui.roundBorder(this, Ui.ELEV, Radius.FIELD));
        t.setPadding(Ui.dp(this, 12), Ui.dp(this, 7), Ui.dp(this, 12), Ui.dp(this, 7));
        android.widget.LinearLayout.LayoutParams lp =
                new android.widget.LinearLayout.LayoutParams(
                        ViewGroup.LayoutParams.WRAP_CONTENT,
                        ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.rightMargin = Ui.dp(this, 8);
        t.setLayoutParams(lp);
        return t;
    }

    private String asset(String name) {
        InputStream in = null;
        try {
            in = getAssets().open("docs/" + name);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buf = new byte[4096];
            int n;
            while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
            return new String(out.toByteArray(), "UTF-8");
        } catch (Exception e) {
            return null;
        } finally {
            if (in != null) {
                try {
                    in.close();
                } catch (Exception ignored) {
                }
            }
        }
    }
}
