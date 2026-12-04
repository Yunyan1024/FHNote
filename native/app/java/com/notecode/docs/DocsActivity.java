package com.notecode.docs;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Environment;
import android.view.View;
import android.view.ViewGroup;
import android.widget.AdapterView;
import android.widget.BaseAdapter;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ListView;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.data.FileNoteRepository;
import com.notecode.data.NoteRef;
import com.notecode.data.NoteRepository;
import com.notecode.ui.Ui;
import com.notecode.util.Texts;

import java.io.File;
import java.io.PrintWriter;
import java.io.StringWriter;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/** 文档列表：浏览、新建、多选批量（删除 / 移动）。 */
public class DocsActivity extends Activity {
    /** 默认工作区（与 Flutter 版同一套纯 .md 目录）。 */
    public static final String DEFAULT_ROOT = "/sdcard/NoteCode";

    private NoteRepository repo;
    private final List<NoteRef> items = new ArrayList<NoteRef>();
    private final Set<String> selected = new LinkedHashSet<String>();
    private boolean selecting;
    private LinearLayout content;
    private LinearLayout topBarHolder;
    private ListView listView;
    private TextView emptyView;
    private NotesAdapter adapter;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        try {
            buildUi();
        } catch (Throwable e) {
            showCrash(e);
            return;
        }
        reload();
    }

    /** 启动失败时把异常直接显示在屏幕上（手搓 APK 没有 logcat）。 */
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
        ScrollView sv = new ScrollView(this);
        sv.setBackgroundColor(Ui.BG);
        sv.addView(t);
        setContentView(sv);
    }

    private void buildUi() {
        ensurePermission();
        repo = new FileNoteRepository(new File(workspaceRoot()));

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.BG);

        topBarHolder = new LinearLayout(this);
        topBarHolder.setOrientation(LinearLayout.VERTICAL);
        root.addView(topBarHolder, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        adapter = new NotesAdapter();
        listView = new ListView(this);
        listView.setDivider(null);
        listView.setBackgroundColor(Ui.BG);
        listView.setAdapter(adapter);
        listView.setOnItemClickListener(new AdapterView.OnItemClickListener() {
            @Override
            public void onItemClick(AdapterView<?> parent, View view, int position, long id) {
                NoteRef note = items.get(position);
                if (selecting) {
                    toggle(note.path);
                } else {
                    open(note);
                }
            }
        });
        listView.setOnItemLongClickListener(new AdapterView.OnItemLongClickListener() {
            @Override
            public boolean onItemLongClick(AdapterView<?> parent, View view, int position, long id) {
                NoteRef note = items.get(position);
                if (!selecting) {
                    selecting = true;
                    selected.clear();
                    renderTopBar();
                }
                toggle(note.path);
                return true;
            }
        });

        emptyView = new TextView(this);
        emptyView.setText(getString(com.notecode.app.R.string.ne_empty));
        emptyView.setTextColor(Ui.TEXT2);
        emptyView.setTextSize(14);
        emptyView.setPadding(Ui.dp(this, 24), Ui.dp(this, 64), Ui.dp(this, 24), Ui.dp(this, 24));

        content = new LinearLayout(this);
        content.setOrientation(LinearLayout.VERTICAL);
        root.addView(content, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0));
        LinearLayout.LayoutParams contentLp =
                (LinearLayout.LayoutParams) content.getLayoutParams();
        contentLp.weight = 1f;

        setContentView(root);
        renderTopBar();
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (repo != null) reload();
    }

    private String workspaceRoot() {
        String saved = getSharedPreferences("notecode", MODE_PRIVATE).getString("root", null);
        if (saved != null && !saved.trim().isEmpty()) return saved.trim();
        return DEFAULT_ROOT;
    }

    // ── 顶栏：普通 / 多选两种形态 ────────────────
    private void renderTopBar() {
        topBarHolder.removeAllViews();
        if (!selecting) {
            LinearLayout bar = Ui.topBar(this,
                    getString(com.notecode.app.R.string.ne_docs_title));
            TextView add = Ui.action(this, "\uFF0B");
            add.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    newNote();
                }
            });
            bar.addView(add);
            topBarHolder.addView(bar);
            return;
        }

        LinearLayout bar = Ui.topBar(this, "已选 " + selected.size());
        TextView all = Ui.action(this, selected.size() == items.size() ? "取消全选" : "全选");
        all.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                if (selected.size() == items.size()) {
                    selected.clear();
                } else {
                    for (NoteRef n : items) selected.add(n.path);
                }
                renderTopBar();
                adapter.notifyDataSetChanged();
            }
        });
        TextView del = Ui.action(this, "删除");
        del.setTextColor(Ui.BAD);
        del.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                deleteSelected();
            }
        });
        TextView move = Ui.action(this, "移动");
        move.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                moveSelected();
            }
        });
        TextView done = Ui.action(this, "取消");
        done.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                exitSelecting();
            }
        });
        LinearLayout.LayoutParams gap = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        gap.leftMargin = Ui.dp(this, 6);
        bar.addView(all, gap);
        LinearLayout.LayoutParams gap2 = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        gap2.leftMargin = Ui.dp(this, 6);
        bar.addView(move, gap2);
        LinearLayout.LayoutParams gap3 = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        gap3.leftMargin = Ui.dp(this, 6);
        bar.addView(del, gap3);
        LinearLayout.LayoutParams gap4 = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        gap4.leftMargin = Ui.dp(this, 6);
        bar.addView(done, gap4);
        topBarHolder.addView(bar);
    }

    private void exitSelecting() {
        selecting = false;
        selected.clear();
        renderTopBar();
        adapter.notifyDataSetChanged();
    }

    private void toggle(String path) {
        if (!selected.remove(path)) selected.add(path);
        if (selected.isEmpty()) {
            exitSelecting();
            return;
        }
        renderTopBar();
        adapter.notifyDataSetChanged();
    }

    // ── 批量操作 ─────────────────────────────────
    private void deleteSelected() {
        final List<String> paths = new ArrayList<String>(selected);
        AlertDialog.Builder b = new AlertDialog.Builder(this);
        b.setTitle("删除");
        b.setMessage("确定删除选中的 " + paths.size() + " 条笔记吗？删除后不可恢复。");
        b.setPositiveButton("确定", new DialogInterface.OnClickListener() {
            @Override
            public void onClick(DialogInterface dialog, int which) {
                for (String p : paths) repo.delete(p);
                exitSelecting();
                reload();
                Toast.makeText(DocsActivity.this, "已删除 " + paths.size() + " 条",
                        Toast.LENGTH_SHORT).show();
            }
        });
        b.setNegativeButton("取消", null);
        b.show();
    }

    private void moveSelected() {
        final List<String> dirs = repo.dirs();
        final String[] labels = new String[dirs.size()];
        for (int i = 0; i < dirs.size(); i++) {
            labels[i] = dirs.get(i).isEmpty() ? "根目录" : dirs.get(i);
        }
        AlertDialog.Builder b = new AlertDialog.Builder(this);
        b.setTitle("移动到…");
        b.setItems(labels, new DialogInterface.OnClickListener() {
            @Override
            public void onClick(DialogInterface dialog, int which) {
                String target = dirs.get(which);
                int moved = 0;
                for (String p : new ArrayList<String>(selected)) {
                    String from = com.notecode.util.Paths.parent(p);
                    if (from.equals(target)) continue;
                    repo.move(p, target);
                    moved++;
                }
                exitSelecting();
                reload();
                Toast.makeText(DocsActivity.this, "已移动 " + moved + " 条", Toast.LENGTH_SHORT).show();
            }
        });
        b.setNegativeButton("取消", null);
        b.show();
    }

    // ── 列表 ─────────────────────────────────────
    private void reload() {
        items.clear();
        items.addAll(repo.list());
        if (selecting) {
            selected.retainAll(pathsOf(items));
            if (selected.isEmpty()) selecting = false;
            renderTopBar();
        }
        adapter.notifyDataSetChanged();
        content.removeAllViews();
        if (items.isEmpty()) {
            content.addView(emptyView, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                    Ui.dp(this, 80)));
            return;
        }
        content.addView(listView, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0));
        LinearLayout.LayoutParams lp = (LinearLayout.LayoutParams) listView.getLayoutParams();
        lp.weight = 1f;
    }

    private static Set<String> pathsOf(List<NoteRef> list) {
        Set<String> out = new LinkedHashSet<String>();
        for (NoteRef n : list) out.add(n.path);
        return out;
    }

    private void newNote() {
        final EditText input = new EditText(this);
        input.setHint("笔记名称");
        input.setTextColor(Ui.TEXT);
        input.setHintTextColor(Ui.TEXT3);
        AlertDialog.Builder b = new AlertDialog.Builder(this);
        b.setTitle(getString(com.notecode.app.R.string.ne_new_note));
        b.setView(input);
        b.setPositiveButton("确定", new DialogInterface.OnClickListener() {
            @Override
            public void onClick(DialogInterface dialog, int which) {
                String name = input.getText().toString().trim();
                if (name.isEmpty()) return;
                open(repo.create(name));
            }
        });
        b.setNegativeButton("取消", null);
        b.show();
    }

    private void open(NoteRef note) {
        Intent i = new Intent(this, EditorActivity.class);
        i.putExtra(EditorActivity.EXTRA_PATH, note.path);
        startActivity(i);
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

    private final class NotesAdapter extends BaseAdapter {
        @Override
        public int getCount() {
            return items.size();
        }

        @Override
        public Object getItem(int position) {
            return items.get(position);
        }

        @Override
        public long getItemId(int position) {
            return position;
        }

        @Override
        public View getView(int position, View convertView, ViewGroup parent) {
            LinearLayout row;
            TextView title;
            TextView sub;
            if (convertView == null) {
                row = new LinearLayout(DocsActivity.this);
                row.setOrientation(LinearLayout.VERTICAL);
                row.setPadding(Ui.dp(DocsActivity.this, 16), Ui.dp(DocsActivity.this, 12),
                        Ui.dp(DocsActivity.this, 16), Ui.dp(DocsActivity.this, 12));

                title = new TextView(DocsActivity.this);
                title.setTextSize(15);
                title.setTextColor(Ui.TEXT);
                title.setTag("title");
                row.addView(title);

                sub = new TextView(DocsActivity.this);
                sub.setTextSize(12);
                sub.setTextColor(Ui.TEXT3);
                sub.setPadding(0, Ui.dp(DocsActivity.this, 3), 0, 0);
                sub.setSingleLine(true);
                sub.setTag("sub");
                row.addView(sub);
            } else {
                row = (LinearLayout) convertView;
                title = (TextView) row.findViewWithTag("title");
                sub = (TextView) row.findViewWithTag("sub");
            }
            NoteRef n = items.get(position);
            String prefix = selecting ? (selected.contains(n.path) ? "☑ " : "☐ ") : "";
            title.setText(prefix + n.title);
            title.setTextColor(selecting && selected.contains(n.path) ? Ui.ACCENT2 : Ui.TEXT);
            String preview = n.preview == null ? "" : n.preview;
            if (preview.length() > 34) preview = preview.substring(0, 34) + "\u2026";
            sub.setText(Texts.dateTime(new java.util.Date(n.modified))
                    + (preview.isEmpty() ? "" : "   " + preview));
            return row;
        }
    }
}
