package com.notecode.ui;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.graphics.BitmapFactory;
import android.os.Bundle;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.app.R;
import com.notecode.data.AttachmentRepo;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.util.Attachments;
import com.notecode.util.Texts;

import java.io.File;
import java.util.List;

/** 附件管理：占用 / 引用数 / 孤儿清理 / 图片预览。 */
public class AttachmentsActivity extends Activity {
    private AttachmentRepo repo;
    private LinearLayout list;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        repo = new AttachmentRepo(new FileNoteRepository(WorkspacePaths.root(this)));
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.background(root.getContext()));

        LinearLayout bar = Design.topBar(this, getString(R.string.ne_attachments));
        TextView clean = Ui.action(this, getString(R.string.ne_delete_orphans));
        clean.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                deleteOrphans();
            }
        });
        bar.addView(clean);
        root.addView(bar, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        ScrollView sv = new ScrollView(this);
        sv.setBackground(Ui.background(sv.getContext()));
        list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        list.setPadding(Ui.dp(this, 12), Ui.dp(this, 10), Ui.dp(this, 12), Ui.dp(this, 24));
        sv.addView(list);
        root.addView(sv, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);
        render();
    }

    private void render() {
        list.removeAllViews();
        List<Attachments.Stat> stats = repo.scan();
        TextView summary = new TextView(this);
        summary.setText(getString(R.string.ne_attach_summary, stats.size(),
                Attachments.orphans(stats).size(), Attachments.humanSize(
                        Attachments.totalBytes(stats))));
        summary.setTextColor(Ui.TEXT2);
        summary.setTextSize(12.5f);
        summary.setPadding(Ui.dp(this, 4), 0, 0, Ui.dp(this, 10));
        list.addView(summary);
        if (stats.isEmpty()) {
            TextView empty = new TextView(this);
            empty.setText(R.string.ne_attach_empty);
            empty.setTextColor(Ui.TEXT3);
            empty.setTextSize(13);
            list.addView(empty);
            return;
        }
        for (final Attachments.Stat s : stats) {
            list.addView(row(s));
            list.addView(Ui.divider(this));
        }
    }

    private LinearLayout row(final Attachments.Stat s) {
        LinearLayout row = Ui.row(this);
        LinearLayout col = Ui.textColumn(this);
        TextView title = Ui.primary(this);
        title.setText(Texts.titleOf(s.rel));
        col.addView(title);
        TextView sub = Ui.secondary(this);
        sub.setText(Attachments.humanSize(s.size) + " · "
                + (s.isOrphan() ? getString(R.string.ne_orphan)
                : getString(R.string.ne_referenced, s.referencedBy.size())));
        col.addView(sub);
        row.addView(col, Ui.lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        TextView del = Ui.iconButton(this, "🗑", Ui.TEXT3);
        del.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                confirmDelete(s.rel);
            }
        });
        row.addView(del);
        row.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                preview(s.rel);
            }
        });
        return row;
    }

    private void confirmDelete(final String rel) {
        new AlertDialog.Builder(this)
                .setTitle(R.string.ne_delete)
                .setMessage(getString(R.string.ne_attach_delete_confirm, Texts.titleOf(rel)))
                .setPositiveButton(R.string.ne_ok, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        repo.delete(rel);
                        render();
                    }
                })
                .setNegativeButton(R.string.ne_cancel, null)
                .show();
    }

    private void deleteOrphans() {
        final List<Attachments.Stat> orphans = Attachments.orphans(repo.scan());
        if (orphans.isEmpty()) {
            Toast.makeText(this, R.string.ne_no_orphans, Toast.LENGTH_SHORT).show();
            return;
        }
        new AlertDialog.Builder(this)
                .setTitle(R.string.ne_delete_orphans)
                .setMessage(getString(R.string.ne_delete_orphans_confirm, orphans.size()))
                .setPositiveButton(R.string.ne_ok, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        for (Attachments.Stat s : orphans) repo.delete(s.rel);
                        render();
                    }
                })
                .setNegativeButton(R.string.ne_cancel, null)
                .show();
    }

    /** 图片直接弹出来看（非图片只提示是文件）。 */
    private void preview(String rel) {
        File f = repo.file(rel);
        android.graphics.Bitmap bmp = null;
        try {
            bmp = BitmapFactory.decodeFile(f.getAbsolutePath());
        } catch (Throwable ignored) {
        }
        if (bmp == null) {
            Toast.makeText(this, getString(R.string.ne_attach_not_image,
                    Texts.titleOf(rel)), Toast.LENGTH_SHORT).show();
            return;
        }
        ImageView iv = new ImageView(this);
        iv.setImageBitmap(bmp);
        iv.setAdjustViewBounds(true);
        new AlertDialog.Builder(this)
                .setTitle(Texts.titleOf(rel))
                .setView(iv)
                .setPositiveButton(R.string.ne_ok, null)
                .show();
    }
}
