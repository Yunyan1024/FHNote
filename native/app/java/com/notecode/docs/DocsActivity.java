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
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.TextView;

import com.notecode.data.Entry;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.NoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.app.R;
import com.notecode.util.Paths;

import java.io.PrintWriter;
import java.io.StringWriter;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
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
    /** v0.7.1 对齐：搜索词 / 类型筛选 / 正文缓存。 */
    private HomeHead head;
    private String query = "";
    private Map<String, String> bodies;
    /** 顶栏结构指纹（选择模式 + 当前目录），没变就不重建。 */
    private String barKey;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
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
        root.setBackground(Ui.background(root.getContext()));

        topHolder = new LinearLayout(this);
        topHolder.setOrientation(LinearLayout.VERTICAL);
        root.addView(topHolder, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        head = new HomeHead(this, new HomeHead.Listener() {
            @Override
            public void onQueryChanged(String q) {
                query = q;
                render();
            }
        });
        root.addView(head.hintView(), Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        crumbHolder = new LinearLayout(this);
        crumbHolder.setOrientation(LinearLayout.HORIZONTAL);
        crumbHolder.setGravity(Gravity.CENTER_VERTICAL);
        crumbHolder.setPadding(Ui.dp(this, 12), 0, Ui.dp(this, 12), 0);
        root.addView(crumbHolder, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                Ui.dp(this, 34)));

        root.addView(buildListArea(), Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        root.addView(Design.bottomNav(this, 0));
        setContentView(root);
        Ui.fadeIn(root);
    }

    /** 列表 + 右下角 ＋：抽出来是因为 buildUi 再长就过卫生检查的 80 行了。 */
    private FrameLayout buildListArea() {
        adapter = new EntriesAdapter(this, new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                Entry e = findEntry(String.valueOf(v.getTag(
                        com.notecode.app.R.id.tag_path)));
                if (e != null) dialogs.entryMenu(e);
            }
        });
        ListView list = new ListView(this);
        list.setBackground(Ui.background(list.getContext()));
        // 圆角卡片行：横向留 10dp、行间用透明分隔当间距
        list.setPadding(Ui.dp(this, 10), Ui.dp(this, 4), Ui.dp(this, 10), Ui.dp(this, 96));
        list.setClipToPadding(false);
        list.setDivider(new android.graphics.drawable.ColorDrawable(android.graphics.Color.TRANSPARENT));
        list.setDividerHeight(Ui.dp(this, 7));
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
        final FrameLayout stage = frame;
        TextView fab = Design.fab(this, new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                dialogs.createMenu();
            }
        });
        Design.attachFab(stage, fab);
        return frame;
    }

    // ── 渲染 ─────────────────────────────────────
    private void render() {
        entries.clear();
        String q = query.trim();
        if (q.isEmpty()) {
            entries.addAll(HomeData.rows(repo, dir, "all"));
        } else {
            if (bodies == null) bodies = HomeData.bodies(repo);
            entries.addAll(HomeData.searchRows(repo, bodies, q, "all"));
        }
        selected.retainAll(pathsOf(entries));
        if (selecting && selected.isEmpty()) selecting = false;
        adapter.setData(entries);
        adapter.setSelecting(selecting, selected);
        renderTopBar();
        renderBreadcrumb();
        head.showEmptyHint(q, !q.isEmpty() && entries.isEmpty());
    }

    private void renderTopBar() {
        // 只在「选择模式 / 进入文件夹」变化时重建：打字时把输入框摘下来会丢焦点、收键盘
        String key = (selecting ? "select:" : "normal:") + dir;
        if (key.equals(barKey)) return;
        barKey = key;
        topHolder.removeAllViews();
        topHolder.addView(selecting ? selectBar() : normalBar());
        if (!selecting && !dir.isEmpty()) topHolder.addView(searchRow());
    }

    private LinearLayout normalBar() {
        boolean home = dir.isEmpty();
        LinearLayout bar = home ? Design.topBarBare(this) : Design.topBar(this, Paths.name(dir));
        if (home) {
            hostField(bar);
        } else {
            TextView back = Design.iconAction(this, "←");
            back.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    dir = Paths.parent(dir);
                    render();
                }
            });
            bar.addView(back, 0);
        }
        if (home) {
            TextView sort = Design.iconAction(this, "⇅");
            sort.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    openSortDialog();
                }
            });
            bar.addView(sort);
        }
        TextView more = Design.iconAction(this, "⋮");
        more.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                dialogs.folderMenu();
            }
        });
        bar.addView(more);
        return bar;
    }

    /** 搜索框在首页顶栏里，进文件夹后放到顶栏下面一行 —— 同一个 EditText 只换父亲。 */
    private void hostField(LinearLayout parent) {
        EditText f = head.field();
        if (f.getParent() instanceof ViewGroup) {
            ((ViewGroup) f.getParent()).removeView(f);
        }
        parent.addView(f, head.fieldParams(36));
    }

    private LinearLayout searchRow() {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setPadding(Ui.dp(this, 12), Ui.dp(this, 8), Ui.dp(this, 12), Ui.dp(this, 2));
        hostField(row);
        return row;
    }

    private LinearLayout selectBar() {
        LinearLayout bar = Design.topBar(this, getString(R.string.ne_selected_count, selected.size()));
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
        TextView t = Design.textAction(this, label);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.leftMargin = Ui.dp(this, 6);
        t.setLayoutParams(lp);
        t.setOnClickListener(l);
        return t;
    }

    private void renderBreadcrumb() {
        // 首页不放面包屑：原来第一格是「方恒笔记」，现在这个位置已经是搜索框了
        crumbHolder.setVisibility(dir.isEmpty() ? View.GONE : View.VISIBLE);
        crumbHolder.removeAllViews();
        if (dir.isEmpty()) return;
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


    /** 排序模式：拿到当前首页顺序，↑↓ 调完保存到 order.json。 */
    private void openSortDialog() {
        if (!dir.isEmpty()) return;
        SortDialog.show(this, repo.homeEntries(), new SortDialog.OnSave() {
            @Override
            public void saved(List<String> paths) {
                repo.saveOrder(paths);
                render();
            }
        });
    }

    private void open(Entry e) {
        if (e.isDatabase()) {
            Intent i = new Intent(this, com.notecode.db.DatabaseActivity.class);
            i.putExtra(com.notecode.db.DatabaseActivity.EXTRA_DB, e.title);
            startActivity(i);
            return;
        }
        if (e.folder) {
            dir = e.path;
            render();
            return;
        }
        if (e.isMindmap()) {
            Intent m = new Intent(this, com.notecode.mm.MindmapActivity.class);
            String[] parts = e.path.split("/");
            String file = parts[parts.length - 1];
            if (file.endsWith(".md")) file = file.substring(0, file.length() - 3);
            m.putExtra(com.notecode.mm.MindmapActivity.EXTRA_NAME, file);
            startActivity(m);
            return;
        }
        if (!e.path.startsWith("Mindmaps/")) repo.touchRecent(e.path);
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
        sv.setBackground(Ui.background(sv.getContext()));
        sv.addView(t);
        setContentView(sv);
    }
}
