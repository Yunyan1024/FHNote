package com.notecode.settings;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.content.Intent;
import android.os.Bundle;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.app.R;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.NoteRef;
import com.notecode.data.NoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.util.FusionExport;

import java.io.File;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** 设置：工作区位置 / 导出数据 / 项目文档 / 版本。 */
public class SettingsActivity extends Activity {
    private NoteRepository repo;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        repo = new FileNoteRepository(WorkspacePaths.root(this));

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.BG);
        root.addView(Ui.topBar(this, getString(R.string.ne_settings)), Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        ScrollView sv = new ScrollView(this);
        LinearLayout list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        list.setPadding(Ui.dp(this, 12), Ui.dp(this, 8), Ui.dp(this, 12), Ui.dp(this, 32));

        list.addView(section(getString(R.string.ne_appearance)));
        list.addView(row(getString(R.string.ne_theme), Ui.themeLabel(this),
                new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        cycleTheme();
                    }
                }));
        list.addView(section(getString(R.string.ne_storage)));
        list.addView(row(getString(R.string.ne_workspace_root), WorkspacePaths.rootString(this), new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                pickWorkspace();
            }
        }));
        list.addView(row(getString(R.string.ne_export_data),
                getString(R.string.ne_export_schema, FusionExport.SCHEMA),
                new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        exportJson();
                    }
                }));
        list.addView(row(getString(R.string.ne_attachments), getString(R.string.ne_attach_sub),
                new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        startActivity(new Intent(SettingsActivity.this,
                                com.notecode.ui.AttachmentsActivity.class));
                    }
                }));
        list.addView(section(getString(R.string.ne_docs_section)));
        list.addView(row(getString(R.string.ne_project_docs),
                getString(R.string.ne_project_docs_sub), new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                startActivity(new Intent(SettingsActivity.this, ProjectDocsActivity.class));
            }
        }));
        list.addView(section(getString(R.string.ne_about)));
        list.addView(row(getString(R.string.ne_version), versionText(), null));
        list.addView(row(getString(R.string.ne_check_update),
                getString(R.string.ne_check_update_sub), new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        checkUpdate();
                    }
                }));
        sv.addView(list);
        root.addView(sv, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        root.addView(Design.bottomNav(this, 2));
        setContentView(root);
    }

    private TextView section(String text) {
        TextView t = new TextView(this);
        t.setText(text);
        t.setTextColor(Ui.TEXT3);
        t.setTextSize(11.5f);
        t.setPadding(Ui.dp(this, 4), Ui.dp(this, 14), 0, Ui.dp(this, 6));
        return t;
    }

    private LinearLayout row(String title, String value, View.OnClickListener l) {
        LinearLayout row = Ui.row(this);
        LinearLayout col = Ui.textColumn(this);
        TextView t = Ui.primary(this);
        t.setText(title);
        col.addView(t);
        TextView sub = Ui.secondary(this);
        sub.setText(value);
        col.addView(sub);
        row.addView(col, Ui.lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        row.addView(Ui.iconButton(this, "›", Ui.TEXT3));
        row.setBackground(Ui.round(this, Ui.ELEV, 8));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = Ui.dp(this, 8);
        row.setLayoutParams(lp);
        if (l != null) row.setOnClickListener(l);
        return row;
    }

    private String versionText() {
        try {
            android.content.pm.PackageInfo info = getPackageManager()
                    .getPackageInfo(getPackageName(), 0);
            return getString(R.string.ne_version_value, info.versionName);
        } catch (Exception e) {
            return getString(R.string.ne_native_tag);
        }
    }

    /** 检查更新：子线程拉 GitHub，主线程弹结果。 */
    private void checkUpdate() {
        Toast.makeText(this, R.string.ne_checking, Toast.LENGTH_SHORT).show();
        final String current = versionText();
        new Thread(new Runnable() {
            @Override
            public void run() {
                final com.notecode.data.UpdateChecker.Release rel =
                        com.notecode.data.UpdateChecker.fetch();
                runOnUiThread(new Runnable() {
                    @Override
                    public void run() {
                        showUpdate(rel, current);
                    }
                });
            }
        }).start();
    }

    private void showUpdate(com.notecode.data.UpdateChecker.Release rel, String current) {
        if (rel == null || rel.tag == null || rel.tag.isEmpty()) {
            Toast.makeText(this, R.string.ne_check_failed, Toast.LENGTH_LONG).show();
            return;
        }
        String now = current.replace("v", "").split(" ")[0];
        if (com.notecode.util.Versions.compare(rel.tag, now) <= 0) {
            Toast.makeText(this, getString(R.string.ne_up_to_date, rel.tag),
                    Toast.LENGTH_LONG).show();
            return;
        }
        new AlertDialog.Builder(this)
                .setTitle(getString(R.string.ne_update_available, rel.tag, now))
                .setPositiveButton(R.string.ne_open_download, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        String url = rel.apkUrl == null || rel.apkUrl.isEmpty()
                                ? com.notecode.data.UpdateChecker.DOWNLOAD_PAGE : rel.apkUrl;
                        startActivity(new Intent(Intent.ACTION_VIEW, android.net.Uri.parse(url)));
                    }
                })
                .setNegativeButton(R.string.ne_cancel, null)
                .show();
    }

    /** 主题三态循环：跟随系统 → 深色 → 浅色。 */
    private void cycleTheme() {
        String now = Ui.themePref(this);
        String next = "system".equals(now) ? "dark" : ("dark".equals(now) ? "light" : "system");
        Ui.setThemePref(this, next);
        Ui.apply(this);
        recreate();
    }

    private void pickWorkspace() {
        final EditText input = new EditText(this);
        input.setText(WorkspacePaths.rootString(this));
        input.setTextColor(Ui.TEXT);
        new AlertDialog.Builder(this)
                .setTitle(R.string.ne_workspace_root)
                .setView(input)
                .setPositiveButton(R.string.ne_ok, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        String path = input.getText().toString().trim();
                        if (path.isEmpty()) return;
                        WorkspacePaths.saveRoot(SettingsActivity.this, path);
                        repo = new FileNoteRepository(WorkspacePaths.root(SettingsActivity.this));
                        Toast.makeText(SettingsActivity.this,
                                getString(R.string.ne_switched, path), Toast.LENGTH_SHORT).show();
                        recreate();
                    }
                })
                .setNegativeButton(R.string.ne_cancel, null)
                .show();
    }

    /** 导出融合 JSON 到 Download（与 Flutter 版 F-100 同一个格式）。 */
    private void exportJson() {
        try {
            List<NoteRef> notes = repo.list();
            Map<String, String> bodies = new LinkedHashMap<String, String>();
            for (NoteRef n : notes) bodies.put(n.path, repo.read(n.path));
            String json = FusionExport.build(new java.util.Date(), bodies,
                    new LinkedHashMap<String, String>(), new LinkedHashMap<String, String>());
            File out = com.notecode.data.Exports.target();
            com.notecode.data.Exports.write(out, json);
            Toast.makeText(this, getString(R.string.ne_exported, out.getAbsolutePath()),
                    Toast.LENGTH_LONG).show();
        } catch (Exception e) {
            Toast.makeText(this, getString(R.string.ne_export_failed, e.getMessage()),
                    Toast.LENGTH_LONG).show();
        }
    }
}
