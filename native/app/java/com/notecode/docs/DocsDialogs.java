package com.notecode.docs;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.widget.EditText;
import android.widget.Toast;

import com.notecode.app.R;
import com.notecode.data.Entry;
import com.notecode.data.NoteRef;
import com.notecode.data.NoteRepository;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.util.Paths;

import java.util.ArrayList;
import java.util.List;
import java.util.Set;

/** 文档页的所有弹层（新建 / 行菜单 / 文件夹菜单 / 批量），从 Activity 拆出来控制文件长度。 */
final class DocsDialogs {
    /** 弹层需要回调到页面的动作。 */
    interface Host {
        String currentDir();

        List<Entry> entries();

        Set<String> selection();

        void refresh();

        void openEntry(Entry e);

        void exitSelecting();
    }

    private final Activity act;
    private final NoteRepository repo;
    private final Host host;

    DocsDialogs(Activity act, NoteRepository repo, Host host) {
        this.act = act;
        this.repo = repo;
        this.host = host;
    }

    /** 改名用的输入弹层。 */
    private void ask(String title, EditText input, final Callback cb) {
        new AlertDialog.Builder(act)
                .setTitle(title)
                .setView(input)
                .setPositiveButton("确定", new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        cb.run(input.getText().toString().trim());
                    }
                })
                .setNegativeButton("取消", null)
                .show();
    }

    private interface Callback {
        void run(String text);
    }

    /** 改名等地方还要用：一个带提示语的输入框。 */
    private EditText prompt(String hint, String initial) {
        EditText input = new EditText(act);
        input.setHint(hint);
        input.setText(initial == null ? "" : initial);
        input.setTextColor(Ui.TEXT);
        input.setHintTextColor(Ui.TEXT3);
        return input;
    }

    // ── 新建（直接建文件，名字事后再改）──────────
    void createMenu() {
        String where = host.currentDir().isEmpty() ? act.getString(R.string.ne_root_dir)
                : host.currentDir();
        Design.sheet(act, act.getString(R.string.ne_create_where, where),
                new String[]{act.getString(R.string.ne_new_note_action),
                        act.getString(R.string.ne_new_folder_action),
                        act.getString(R.string.ne_new_db_action),
                        act.getString(R.string.ne_new_map_action)},
                new Design.OnPick() {
                    @Override
                    public void onPick(int index) {
                        if (index == 0) newNote();
                        else if (index == 1) newFolder();
                        else if (index == 2) newDatabase();
                        else newMindmap();
                    }
                });
    }

    /** 直接建一篇笔记（名字用默认的，事后再改），建完就打开。 */
    private void newNote() {
        NoteRef ref = repo.create(act.getString(R.string.ne_untitled_note));
        host.refresh();
        Entry created = null;
        for (Entry e : host.entries()) {
            if (e.path.equals(ref.path)) created = e;
        }
        if (created != null) host.openEntry(created);
    }

    /** 直接建一个文件夹，名字默认，事后再改。 */
    private void newFolder() {
        repo.createFolder(host.currentDir(), act.getString(R.string.ne_untitled_folder));
        host.refresh();
    }

    /** 直接建一张多维表格（默认表结构），建完打开。 */
    private void newDatabase() {
        com.notecode.data.DatabaseStore store = new com.notecode.data.DatabaseStore(repo);
        String name = unique(store.databases(), act.getString(R.string.ne_untitled_db));
        store.create(name);
        host.refresh();
        android.content.Intent i = new android.content.Intent(act,
                com.notecode.db.DatabaseActivity.class);
        i.putExtra(com.notecode.db.DatabaseActivity.EXTRA_DB, name);
        act.startActivity(i);
    }

    /** 直接建一张思维导图，建完打开。 */
    private void newMindmap() {
        com.notecode.data.MindmapStore store = new com.notecode.data.MindmapStore(repo);
        String name = unique(store.mindmaps(), act.getString(R.string.ne_untitled_map));
        store.create(name);
        host.refresh();
        android.content.Intent i = new android.content.Intent(act,
                com.notecode.mm.MindmapActivity.class);
        i.putExtra(com.notecode.mm.MindmapActivity.EXTRA_NAME, name);
        act.startActivity(i);
    }

    /** 重名就加序号：未命名表格 → 未命名表格 2 → … */
    private static String unique(java.util.List<String> existing, String base) {
        if (!existing.contains(base)) return base;
        for (int i = 2; i < 1000; i++) {
            String candidate = base + " " + i;
            if (!existing.contains(candidate)) return candidate;
        }
        return base + " " + System.currentTimeMillis();
    }

    // ── 行菜单 ───────────────────────────────────
    void entryMenu(final Entry e) {
        Design.sheet(act, e.title, new String[]{act.getString(R.string.ne_action_open),
                        act.getString(R.string.ne_action_rename),
                        act.getString(R.string.ne_action_copy),
                        act.getString(R.string.ne_action_delete)},
                new Design.OnPick() {
                    @Override
                    public void onPick(int index) {
                        if (index == 0) host.openEntry(e);
                        else if (index == 1) rename(e);
                        else if (index == 2) copy(e);
                        else confirmDelete(e);
                    }
                });
    }

    private void rename(final Entry e) {
        final EditText input = prompt("新名称", e.title);
        ask("重命名", input, new Callback() {
            @Override
            public void run(String name) {
                if (name.isEmpty()) return;
                repo.rename(e.path, name);
                host.refresh();
            }
        });
    }

    private void copy(Entry e) {
        repo.copy(e.path);
        host.refresh();
        Toast.makeText(act, "已复制", Toast.LENGTH_SHORT).show();
    }

    private void confirmDelete(final Entry e) {
        Design.confirm(act, act.getString(R.string.ne_action_delete),
                act.getString(R.string.ne_delete_entry_confirm, e.title), new Runnable() {
                    @Override
                    public void run() {
                        repo.delete(e.path);
                        host.refresh();
                    }
                });
    }

    // ── 文件夹菜单 ───────────────────────────────
    void folderMenu() {
        final String dir = host.currentDir();
        if (dir.isEmpty()) {
            Toast.makeText(act, "工作区：" + repo.rootPath(), Toast.LENGTH_SHORT).show();
            return;
        }
        new AlertDialog.Builder(act)
                .setTitle(Paths.name(dir))
                .setItems(new String[]{"重命名文件夹", "删除文件夹"},
                        new DialogInterface.OnClickListener() {
                            @Override
                            public void onClick(DialogInterface d, int which) {
                                if (which == 0) renameFolder(dir);
                                else deleteFolder(dir);
                            }
                        })
                .show();
    }

    private void renameFolder(final String dir) {
        final EditText input = prompt("新名称", Paths.name(dir));
        ask("重命名文件夹", input, new Callback() {
            @Override
            public void run(String name) {
                if (name.isEmpty()) return;
                repo.rename(dir, name);
                host.refresh();
            }
        });
    }

    private void deleteFolder(final String dir) {
        new AlertDialog.Builder(act)
                .setTitle("删除文件夹")
                .setMessage("确定删除「" + Paths.name(dir) + "」和里面的全部内容吗？")
                .setPositiveButton("确定", new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        repo.delete(dir);
                        host.refresh();
                    }
                })
                .setNegativeButton("取消", null)
                .show();
    }

    // ── 批量 ─────────────────────────────────────
    void deleteSelected() {
        final int count = host.selection().size();
        new AlertDialog.Builder(act)
                .setTitle("删除")
                .setMessage("确定删除选中的 " + count + " 项吗？删除后不可恢复。")
                .setPositiveButton("确定", new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        for (String p : new ArrayList<String>(host.selection())) repo.delete(p);
                        host.exitSelecting();
                    }
                })
                .setNegativeButton("取消", null)
                .show();
    }

    void moveSelected() {
        final List<String> targets = repo.dirs();
        final String[] labels = new String[targets.size()];
        for (int i = 0; i < targets.size(); i++) {
            labels[i] = targets.get(i).isEmpty() ? "根目录" : targets.get(i);
        }
        new AlertDialog.Builder(act)
                .setTitle("移动到…")
                .setItems(labels, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int which) {
                        String target = targets.get(which);
                        for (String p : new ArrayList<String>(host.selection())) {
                            if (!Paths.parent(p).equals(target)) repo.move(p, target);
                        }
                        host.exitSelecting();
                    }
                })
                .setNegativeButton("取消", null)
                .show();
    }
}
