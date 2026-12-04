package com.notecode.docs;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.AdapterView;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.TextView;

import com.notecode.data.Entry;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.NoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Ui;
import com.notecode.app.R;
import com.notecode.util.Paths;

import java.io.PrintWriter;
import java.io.StringWriter;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/** 文档页：根目录平铺 → 点文件夹进子页面（面包屑）→ 每行 ⋮ → 长按多选。 */
public class DocsActivity extends Activity implements DocsDialogs.Host {
    private NoteRepository repo;
    private DocsDialogs dialogs;
    private String dir = "";
    private final List<Entry> entries = new ArrayList<Entry>();
    private final Set<String> selected = new LinkedHashSet<String>();
    private boolean selecting;

    private LinearLayout topHolder;
    private LinearLayout crumbHolder;
    private EntriesAdapter adapter;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        try {
            repo = new FileNoteRepository(WorkspacePaths.root(this));
            dialogs = new DocsDialogs(this, repo, this);
            buildUi();
            render();
            ensurePermission();
        } catch (Throwable e) {
            showCrash(e);
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (repo != null) {
            render();
            ensurePermission();
        }
    }

    @Override
    public void onBackPressed() {
        if (selecting) {
            exitSelecting();
        } else if (!dir.isEmpty()) {
            dir = Paths.parent(dir);
            render();
        } else {
            super.onBackPressed();
        }
    }

    // ── DocsDialogs.Host ─────────────────────────
    @Override
    public String currentDir() {
        return dir;
    }

    @Override
    public List<Entry> entries() {
        return entries;
    }

    @Override
    public Set<String> selection() {
        return selected;
    }

    @Override
    public void refresh() {
        render();
    }

    @Override
    public void openEntry(Entry e) {
        open(e);
    }

    @Override
    public void exitSelecting() {
        selecting = false;
        selected.clear();
        render();
    }

    // ── 搭视图 ───────────────────────────────────
    private void buildUi() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.BG);

        topHolder = new LinearLayout(this);
        topHolder.setOrientation(LinearLayout.VERTICAL);
        root.addView(topHolder, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        crumbHolder = new LinearLayout(this);
        crumbHolder.setOrientation(LinearLayout.HORIZONTAL);
        crumbHolder.setGravity(Gravity.CENTER_VERTICAL);
        crumbHolder.setPadding(Ui.dp(this, 12), 0, Ui.dp(this, 12), 0);
        root.addView(crumbHolder, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                Ui.dp(this, 34)));

        adapter = new EntriesAdapter(this, new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                Entry e = findEntry(String.valueOf(v.getTag()));
                if (e != null) dialogs.entryMenu(e);
            }
        });
        ListView list = new ListView(this);
        list.setDivider(null);
        list.setBackgroundColor(Ui.BG);
        list.setAdapter(adapter);
        list.setOnItemClickListener(new AdapterView.OnItemClickListener() {
            @Override
            public void onItemClick(AdapterView<?> p, View v, int pos, long id) {
                Entry e = entries.get(pos);
                if (selecting) {
                    toggle(e.path);
                } else {
                    open(e);
                }
            }
        });
        list.setOnItemLongClickListener(new AdapterView.OnItemLongClickListener() {
            @Override
            public boolean onItemLongClick(AdapterView<?> p, View v, int pos, long id) {
                if (!selecting) {
                    selecting = true;
                    selected.clear();
                }
                toggle(entries.get(pos).path);
                return true;
            }
        });

        FrameLayout frame = new FrameLayout(this);
        frame.addView(list, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        TextView fab = Ui.fab(this);
        fab.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                dialogs.createMenu();
            }
        });
        FrameLayout.LayoutParams fabLp = new FrameLayout.LayoutParams(
                Ui.dp(this, 56), Ui.dp(this, 56), Gravity.BOTTOM | Gravity.END);
        fabLp.setMargins(0, 0, Ui.dp(this, 20), Ui.dp(this, 28));
        frame.addView(fab, fabLp);
        root.addView(frame, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        root.addView(bottomTabs());
        setContentView(root);
    }

    /** 底部两个入口：文档 / 闪卡（完整 Tab 壳后续再换）。 */
    private LinearLayout bottomTabs() {
        LinearLayout bar = new LinearLayout(this);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setBackgroundColor(Ui.SIDE);
        bar.setPadding(Ui.dp(this, 10), Ui.dp(this, 8), Ui.dp(this, 10), Ui.dp(this, 10));
        TextView docs = Ui.action(this, getString(R.string.ne_docs_tab));
        docs.setLayoutParams(new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView cards = Ui.action(this, getString(R.string.ne_cards));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp.leftMargin = Ui.dp(this, 8);
        cards.setLayoutParams(lp);
        cards.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                startActivity(new Intent(DocsActivity.this,
                        com.notecode.cards.CardsActivity.class));
            }
        });
        TextView settings = Ui.action(this, "设置");
        LinearLayout.LayoutParams lp2 = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
        lp2.leftMargin = Ui.dp(this, 8);
        settings.setLayoutParams(lp2);
        settings.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                startActivity(new Intent(DocsActivity.this,
                        com.notecode.settings.SettingsActivity.class));
            }
        });
        bar.addView(docs);
        bar.addView(cards);
        bar.addView(settings);
        return bar;
    }

    // ── 渲染 ─────────────────────────────────────
    private void render() {
        entries.clear();
        entries.addAll(repo.entries(dir));
        selected.retainAll(pathsOf(entries));
        if (selecting && selected.isEmpty()) selecting = false;
        adapter.setData(entries);
        adapter.setSelecting(selecting, selected);
        renderTopBar();
        renderBreadcrumb();
    }

    private void renderTopBar() {
        topHolder.removeAllViews();
        if (!selecting) {
            topHolder.addView(normalBar());
        } else {
            topHolder.addView(selectBar());
        }
    }

    private LinearLayout normalBar() {
        LinearLayout bar = Ui.topBar(this, dir.isEmpty() ? "NoteCode" : Paths.name(dir));
        if (!dir.isEmpty()) {
            TextView back = Ui.iconButton(this, "←", Ui.TEXT);
            back.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    dir = Paths.parent(dir);
                    render();
                }
            });
            bar.addView(back, 0);
        }
        TextView more = Ui.iconButton(this, "⋮", Ui.TEXT2);
        more.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                dialogs.folderMenu();
            }
        });
        bar.addView(more);
        return bar;
    }

    private LinearLayout selectBar() {
        LinearLayout bar = Ui.topBar(this, "已选 " + selected.size());
        bar.addView(action("全选", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                if (selected.size() == entries.size()) {
                    selected.clear();
                } else {
                    for (Entry e : entries) selected.add(e.path);
                }
                render();
            }
        }));
        bar.addView(action("移动", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                dialogs.moveSelected();
            }
        }));
        bar.addView(action("删除", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                dialogs.deleteSelected();
            }
        }));
        bar.addView(action("取消", new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                exitSelecting();
            }
        }));
        return bar;
    }

    private TextView action(String label, View.OnClickListener l) {
        TextView t = Ui.action(this, label);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.leftMargin = Ui.dp(this, 6);
        t.setLayoutParams(lp);
        t.setOnClickListener(l);
        return t;
    }

    private void renderBreadcrumb() {
        crumbHolder.removeAllViews();
        for (String[] seg : Paths.breadcrumb(dir)) {
            if (crumbHolder.getChildCount() > 0) {
                crumbHolder.addView(separator());
            }
            crumbHolder.addView(crumb(seg[0], seg[1]));
        }
    }

    private TextView separator() {
        TextView sep = new TextView(this);
        sep.setText(" / ");
        sep.setTextColor(Ui.TEXT3);
        sep.setTextSize(12);
        return sep;
    }

    private TextView crumb(String label, final String target) {
        boolean current = target.equals(dir);
        TextView t = new TextView(this);
        t.setText(label);
        t.setTextSize(12.5f);
        t.setTextColor(current ? Ui.TEXT : Ui.ACCENT2);
        t.setPadding(Ui.dp(this, 2), Ui.dp(this, 6), Ui.dp(this, 2), Ui.dp(this, 6));
        if (!current) {
            t.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    dir = target;
                    render();
                }
            });
        }
        return t;
    }

    // ── 动作 ─────────────────────────────────────
    private void open(Entry e) {
        if (e.folder) {
            if (e.path.startsWith("Databases/") && e.path.indexOf('/', 10) < 0) {
                Intent i = new Intent(this, com.notecode.db.DatabaseActivity.class);
                i.putExtra(com.notecode.db.DatabaseActivity.EXTRA_DB, Paths.name(e.path));
                startActivity(i);
                return;
            }
            dir = e.path;
            render();
            return;
        }
        if (e.path.startsWith("Mindmaps/")) {
            Intent m = new Intent(this, com.notecode.mm.MindmapActivity.class);
            String[] parts = e.path.split("/");
            String file = parts[parts.length - 1];
            if (file.endsWith(".md")) file = file.substring(0, file.length() - 3);
            m.putExtra(com.notecode.mm.MindmapActivity.EXTRA_NAME, file);
            startActivity(m);
            return;
        }
        Intent i = new Intent(this, EditorActivity.class);
        i.putExtra(EditorActivity.EXTRA_PATH, e.path);
        startActivity(i);
    }

    private void toggle(String path) {
        if (!selected.remove(path)) selected.add(path);
        if (selected.isEmpty()) exitSelecting();
        else render();
    }

    private Entry findEntry(String path) {
        for (Entry e : entries) {
            if (e.path.equals(path)) return e;
        }
        return null;
    }

    private static Set<String> pathsOf(List<Entry> list) {
        Set<String> out = new LinkedHashSet<String>();
        for (Entry e : list) out.add(e.path);
        return out;
    }

    private void ensurePermission() {
        if (Build.VERSION.SDK_INT < 30) return;
        if (Environment.isExternalStorageManager()) return;
        try {
            Intent i = new Intent(
                    android.provider.Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION);
            i.setData(Uri.parse("package:" + getPackageName()));
            startActivity(i);
        } catch (Exception ignored) {
        }
    }

    private void showCrash(Throwable e) {
        String path = com.notecode.app.CrashApp.write(e);
        StringWriter sw = new StringWriter();
        e.printStackTrace(new PrintWriter(sw));
        TextView t = new TextView(this);
        t.setTextColor(0xFFFF8888);
        t.setTextSize(12);
        t.setPadding(Ui.dp(this, 16), Ui.dp(this, 64), Ui.dp(this, 16), Ui.dp(this, 16));
        t.setText("启动失败：" + e.getClass().getSimpleName() + "\n" + e.getMessage()
                + "\n\n" + (path == null ? "(日志写不进去)" : "已写入 " + path)
                + "\n\n" + sw.toString());
        android.widget.ScrollView sv = new android.widget.ScrollView(this);
        sv.setBackgroundColor(Ui.BG);
        sv.addView(t);
        setContentView(sv);
    }
}
