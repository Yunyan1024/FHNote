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
import android.widget.Toast;

import com.notecode.app.R;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.NoteRef;
import com.notecode.data.NoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.util.Changelog;
import com.notecode.util.FusionExport;

import java.io.File;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** 设置：外观 / 存储 / 复习 / 文档 / 关于，按分组卡片排。 */
public class SettingsActivity extends Activity {
    private NoteRepository repo;
    private String lastSeen;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        repo = new FileNoteRepository(WorkspacePaths.root(this));
        lastSeen = getSharedPreferences(WorkspacePaths.PREFS, MODE_PRIVATE)
                .getString(ChangelogActivity.SEEN_KEY, null);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.background(root.getContext()));
        root.addView(Ui.topBar(this, getString(R.string.ne_settings)),
                Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                        ViewGroup.LayoutParams.WRAP_CONTENT));

        ScrollView sv = new ScrollView(this);
        LinearLayout list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        list.setPadding(Ui.dp(this, 12), Ui.dp(this, 0), Ui.dp(this, 12), Ui.dp(this, 28));
        fill(new SettingGroup(this, list));
        sv.addView(list);
        root.addView(sv, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        root.addView(Design.bottomNav(this, 2));
        setContentView(root);
        Ui.fadeIn(root);
    }

    /** 所有设置行（拆出来是为了 onCreate 不超长）。 */
    private void fill(SettingGroup g) {
        g.title(R.string.ne_appearance);
        g.row(R.string.ne_theme, Ui.themeLabel(this), new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                cycleTheme();
            }
        });
        g.row(R.string.ne_transition, Ui.transitionLabel(this), new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                pickTransition();
            }
        });

        g.title(R.string.ne_storage);
        g.row(R.string.ne_workspace_root, WorkspacePaths.rootString(this),
                new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        pickWorkspace();
                    }
                });
        g.row(R.string.ne_oss, getString(R.string.ne_oss_sub), new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                startActivity(new Intent(SettingsActivity.this, OssActivity.class));
            }
        });
        g.row(R.string.ne_export_data, getString(R.string.ne_export_schema, FusionExport.SCHEMA),
                new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        exportJson();
                    }
                });
        g.row(R.string.ne_attachments, getString(R.string.ne_attach_sub),
                new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        startActivity(new Intent(SettingsActivity.this,
                                com.notecode.ui.AttachmentsActivity.class));
                    }
                });

        g.title(R.string.ne_review);
        g.row(R.string.ne_retention, retentionLabel(), new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                pickRetention();
            }
        });

        g.title(R.string.ne_docs_section);
        g.row(R.string.ne_project_docs, getString(R.string.ne_project_docs_sub),
                new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        startActivity(new Intent(SettingsActivity.this, ProjectDocsActivity.class));
                    }
                });

        g.title(R.string.ne_about);
        g.rowMarked(R.string.ne_changelog, changelogValue(), changelogUnread(),
                new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                startActivity(new Intent(SettingsActivity.this, ChangelogActivity.class));
            }
        });
        g.row(R.string.ne_version, versionText(), null);
        g.row(R.string.ne_check_update, getString(R.string.ne_check_update_sub),
                new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        checkUpdate();
                    }
                });
    }

    /** 切页效果：淡入淡出 / 无效果。 */
    private void pickTransition() {
        final String[] values = {Ui.TRANSITION_FADE, Ui.TRANSITION_NONE};
        String[] labels = {
                getString(R.string.ne_transition_fade),
                getString(R.string.ne_transition_none),
        };
        Design.sheet(this, getString(R.string.ne_transition), labels, new Design.OnPick() {
            @Override
            public void onPick(int index) {
                if (index < 0 || index >= values.length) return;
                Ui.setTransitionPref(SettingsActivity.this, values[index]);
                recreate();
            }
        });
    }

    /** 更新记录的副标题；有未读时外面会加红点。 */
    private String changelogValue() {
        List<Changelog.Entry> entries = Changelog.parse(
                ChangelogActivity.asset(this, ChangelogActivity.ASSET));
        String latest = Changelog.latest(entries);
        int count = entries.isEmpty() ? 0 : entries.get(0).items.size();
        return getString(R.string.ne_changelog_sub, latest, count);
    }

    private boolean changelogUnread() {
        List<Changelog.Entry> entries = Changelog.parse(
                ChangelogActivity.asset(this, ChangelogActivity.ASSET));
        String seen = getSharedPreferences(WorkspacePaths.PREFS, MODE_PRIVATE)
                .getString(ChangelogActivity.SEEN_KEY, null);
        return Changelog.hasUnread(entries, seen);
    }

    /** 期望回忆率：85 / 90 / 95%，存在 prefs 的 retention 里（整数百分比）。 */
    private int retentionPercent() {
        return getSharedPreferences(WorkspacePaths.PREFS, MODE_PRIVATE)
                .getInt("retention", 90);
    }

    private String retentionLabel() {
        return getString(R.string.ne_retention_value, retentionPercent());
    }

    private void pickRetention() {
        final int[] options = {85, 90, 95};
        String[] labels = new String[options.length];
        for (int i = 0; i < options.length; i++) {
            labels[i] = getString(R.string.ne_retention_value, options[i]);
        }
        Design.sheet(this, getString(R.string.ne_retention), labels, new Design.OnPick() {
            @Override
            public void onPick(int index) {
                if (index < 0 || index >= options.length) return;
                getSharedPreferences(WorkspacePaths.PREFS, MODE_PRIVATE)
                        .edit().putInt("retention", options[index]).apply();
                recreate();
            }
        });
    }

    /** 从更新记录页回来时，红点该灭了 —— 重建一次最省事。 */
    @Override
    protected void onResume() {
        super.onResume();
        String seen = getSharedPreferences(WorkspacePaths.PREFS, MODE_PRIVATE)
                .getString(ChangelogActivity.SEEN_KEY, null);
        if (seen != null && !seen.equals(lastSeen)) recreate();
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
