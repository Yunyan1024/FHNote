package com.notecode.settings;

import android.app.Activity;
import android.os.Bundle;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.ScrollView;

import com.notecode.data.WorkspacePaths;
import com.notecode.docs.PreviewView;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;

import java.io.ByteArrayOutputStream;
import java.io.InputStream;

/** 只读文档阅读：从 assets 读 Markdown，用同一套块渲染（标题/表格外的结构都能看）。 */
public class DocViewerActivity extends Activity {
    public static final String EXTRA_ASSET = "asset";
    /** 顶栏标题（可选）；不传就用资产名。 */
    public static final String EXTRA_TITLE = "title";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        String asset = getIntent().getStringExtra(EXTRA_ASSET);
        if (asset == null) asset = "PRD.md";

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.background(root.getContext()));
        String title = getIntent().getStringExtra(EXTRA_TITLE);
        if (title == null || title.isEmpty()) {
            title = asset.endsWith(".md") ? asset.substring(0, asset.length() - 3) : asset;
        }
        root.addView(Design.topBar(this, title), Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        PreviewView view = new PreviewView(this, WorkspacePaths.root(this));
        ScrollView sv = new ScrollView(this);
        sv.setBackground(Ui.background(sv.getContext()));
        sv.addView(view, new ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        root.addView(sv, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);
        view.render(readAsset(asset));
    }

    private String readAsset(String name) {
        InputStream in = null;
        try {
            in = getAssets().open("docs/" + name);
            ByteArrayOutputStream bos = new ByteArrayOutputStream();
            byte[] buf = new byte[8192];
            int n;
            while ((n = in.read(buf)) > 0) bos.write(buf, 0, n);
            return new String(bos.toByteArray(), "UTF-8");
        } catch (Exception e) {
            return "读不到这份文档：" + name;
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
