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
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.data.FileNoteRepository;
import com.notecode.data.NoteRef;
import com.notecode.data.NoteRepository;
import com.notecode.ui.Ui;
import com.notecode.util.Texts;

import java.io.File;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;

/** 文档列表（G01）：读工作区的 .md，点开进编辑器，长按删除。 */
public class DocsActivity extends Activity {
    /** 与 Flutter 版同一个默认工作区（装在旧版之上就能看到老笔记）。 */
    public static final String DEFAULT_ROOT = "/sdcard/NoteCode";

    private NoteRepository repo;
    private final List<NoteRef> items = new ArrayList<NoteRef>();
    private LinearLayout content;
    private ListView listView;
    private TextView emptyView;
    private NotesAdapter adapter;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        ensurePermission();
        repo = new FileNoteRepository(new File(workspaceRoot()));

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.BG);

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
        root.addView(bar, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        adapter = new NotesAdapter();
        listView = new ListView(this);
        listView.setDivider(null);
        listView.setBackgroundColor(Ui.BG);
        listView.setAdapter(adapter);
        listView.setOnItemClickListener(new AdapterView.OnItemClickListener() {
            @Override
            public void onItemClick(AdapterView<?> parent, View view, int position, long id) {
                open(items.get(position));
            }
        });
        listView.setOnItemLongClickListener(new AdapterView.OnItemLongClickListener() {
            @Override
            public boolean onItemLongClick(AdapterView<?> parent, View view, int position, long id) {
                confirmDelete(items.get(position));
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
        reload();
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

    private void reload() {
        items.clear();
        items.addAll(repo.list());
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

    private void newNote() {
        final EditText input = new EditText(this);
        input.setHint("笔记名称");
        input.setTextColor(Ui.TEXT);
        input.setHintTextColor(Ui.TEXT3);
        if (input.getParent() != null) return;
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

    private void confirmDelete(final NoteRef note) {
        AlertDialog.Builder b = new AlertDialog.Builder(this);
        b.setTitle("删除");
        b.setMessage("确定删除「" + note.title + "」吗？删除后不可恢复。");
        b.setPositiveButton("确定", new DialogInterface.OnClickListener() {
            @Override
            public void onClick(DialogInterface dialog, int which) {
                repo.delete(note.path);
                reload();
                Toast.makeText(DocsActivity.this, "已删除", Toast.LENGTH_SHORT).show();
            }
        });
        b.setNegativeButton("取消", null);
        b.show();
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
            title.setText(n.title);
            String preview = n.preview == null ? "" : n.preview;
            if (preview.length() > 34) preview = preview.substring(0, 34) + "\u2026";
            sub.setText(Texts.dateTime(new Date(n.modified))
                    + (preview.isEmpty() ? "" : "   " + preview));
            return row;
        }
    }
}
