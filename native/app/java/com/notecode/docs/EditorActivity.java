package com.notecode.docs;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.os.Bundle;
import android.text.TextWatcher;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.inputmethod.InputMethodManager;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.data.FileNoteRepository;
import com.notecode.data.NoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Ui;
import com.notecode.app.R;
import com.notecode.util.MdEdit;
import com.notecode.util.Texts;

import java.io.InputStream;
import java.util.ArrayList;
import java.util.List;

/** 编辑器：源码编辑 + 块级预览 + 底部 Markdown 工具栏 + 自动保存。 */
public class EditorActivity extends Activity implements EditorToolbar.OnAction {
    public static final String EXTRA_PATH = "path";
    private static final int REQ_IMAGE = 1001;

    private NoteRepository repo;
    private EditText editor;
    private PreviewView preview;
    private ScrollView previewScroll;
    private TextView status;
    private TextView toggle;
    private TextView sortToggle;
    private String path = "";
    private boolean dirty;
    private boolean previewing;
    private final List<String> undo = new ArrayList<String>();
    private final List<String> redo = new ArrayList<String>();

    private final Runnable saveTask = new Runnable() {
        @Override
        public void run() {
            save();
        }
    };

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        String extra = getIntent().getStringExtra(EXTRA_PATH);
        if (extra != null) path = extra;
        repo = new FileNoteRepository(WorkspacePaths.root(this));
        try {
            buildUi();
        } catch (Throwable e) {
            Toast.makeText(this, "编辑器打不开：" + e, Toast.LENGTH_LONG).show();
            finish();
        }
    }

    private void buildUi() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.background(root.getContext()));

        root.addView(topBar(), Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
        root.addView(contentStage(), Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        root.addView(new EditorToolbar(this, this));
        setContentView(root);
    }

    private LinearLayout topBar() {
        LinearLayout bar = Ui.topBar(this, Texts.titleOf(path));
        status = new TextView(this);
        status.setTextColor(Ui.TEXT3);
        status.setTextSize(11);
        status.setPadding(Ui.dp(this, 8), 0, Ui.dp(this, 10), 0);
        bar.addView(status);
        TextView make = Ui.action(this, "✨");
        make.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                makeCardFromHighlights();
            }
        });
        bar.addView(make);
        toggle = Ui.action(this, getString(R.string.ne_preview));
        toggle.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                setPreviewing(!previewing);
            }
        });
        bar.addView(toggle);
        sortToggle = Ui.action(this, getString(R.string.ne_preview_sort));
        sortToggle.setVisibility(View.GONE);
        sortToggle.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                preview.setSorting(!preview.isSorting());
            }
        });
        bar.addView(sortToggle);
        return bar;
    }

    private FrameLayout contentStage() {
        editor = new EditText(this);
        editor.setBackground(Ui.background(editor.getContext()));
        editor.setTextColor(Ui.TEXT);
        editor.setHint(R.string.ne_editor_hint);
        editor.setHintTextColor(Ui.TEXT3);
        editor.setGravity(Gravity.TOP | Gravity.START);
        editor.setPadding(Ui.dp(this, 16), Ui.dp(this, 12), Ui.dp(this, 16), Ui.dp(this, 12));
        editor.setTextSize(16);
        editor.setText(repo.read(path));
        editor.addTextChangedListener(new SimpleWatcher());

        preview = new PreviewView(this, WorkspacePaths.root(this));
        preview.setBlockAction(new PreviewView.BlockAction() {
            @Override
            public void onEdit(int index, String raw) {
                applyMarkdown(com.notecode.util.MdBlocks.replace(
                        editor.getText().toString(), index, raw));
            }

            @Override
            public void onMove(int index, int delta) {
                applyMarkdown(com.notecode.util.MdBlocks.move(
                        editor.getText().toString(), index, delta));
            }
        });
        preview.setMediaIndex(new com.notecode.data.MediaIndex(
                new com.notecode.data.FileNoteRepository(WorkspacePaths.root(this))));
        previewScroll = new ScrollView(this);
        previewScroll.setBackground(Ui.background(previewScroll.getContext()));
        previewScroll.addView(preview, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        previewScroll.setVisibility(View.GONE);

        FrameLayout stage = new FrameLayout(this);
        stage.addView(editor, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        stage.addView(previewScroll, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        return stage;
    }

    /** 文本变化：标记脏 + 防抖自动保存。 */
    private final class SimpleWatcher implements TextWatcher {
        @Override
        public void beforeTextChanged(CharSequence s, int a, int b, int c) {
        }

        @Override
        public void onTextChanged(CharSequence s, int a, int b, int c) {
        }

        @Override
        public void afterTextChanged(android.text.Editable s) {
            dirty = true;
            status.setText(R.string.ne_editing);
            editor.removeCallbacks(saveTask);
            editor.postDelayed(saveTask, 800);
        }
    }

    /** 预览里改了块：源文与预览一起换新（setText 会触发自动保存）。 */
    private void applyMarkdown(String markdown) {
        editor.setText(markdown);
        editor.setSelection(editor.getText().length());
        preview.render(markdown);
    }

    private void setPreviewing(boolean on) {
        if (on) save();
        previewing = on;
        if (on) {
            preview.render(editor.getText().toString());
            previewScroll.setVisibility(View.VISIBLE);
            editor.setVisibility(View.GONE);
            toggle.setText(R.string.ne_edit);
            sortToggle.setVisibility(View.VISIBLE);
            hideKeyboard();
        } else {
            previewScroll.setVisibility(View.GONE);
            editor.setVisibility(View.VISIBLE);
            editor.requestFocus();
            toggle.setText(R.string.ne_preview);
            sortToggle.setVisibility(View.GONE);
            preview.setSorting(false);
        }
    }

    private void hideKeyboard() {
        try {
            InputMethodManager imm = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
            if (imm != null) imm.hideSoftInputFromWindow(editor.getWindowToken(), 0);
        } catch (Exception ignored) {
        }
    }

    // ── 编辑操作 ─────────────────────────────────
    @Override
    public void onAction(String key) {
        if (previewing) setPreviewing(false);
        String text = editor.getText().toString();
        int a = editor.getSelectionStart();
        int b = editor.getSelectionEnd();
        if (a < 0) a = text.length();
        if (b < 0) b = a;

        if ("undo".equals(key)) {
            stepBack();
            return;
        }
        if ("redo".equals(key)) {
            stepForward();
            return;
        }
        if ("image".equals(key)) {
            insertImage();
            return;
        }
        pushUndo(text);
        MdEdit.Result r;
        if ("h1".equals(key)) r = MdEdit.linePrefix(text, a, MdEdit.heading(1));
        else if ("h2".equals(key)) r = MdEdit.linePrefix(text, a, MdEdit.heading(2));
        else if ("bold".equals(key)) r = MdEdit.wrap(text, a, b, "**", "**");
        else if ("italic".equals(key)) r = MdEdit.wrap(text, a, b, "*", "*");
        else if ("strike".equals(key)) r = MdEdit.wrap(text, a, b, "~~", "~~");
        else if ("highlight".equals(key)) r = MdEdit.wrap(text, a, b, "==", "==");
        else if ("code".equals(key)) r = MdEdit.wrap(text, a, b, "`", "`");
        else if ("quote".equals(key)) r = MdEdit.linePrefix(text, a, "> ");
        else if ("ul".equals(key)) r = MdEdit.linePrefix(text, a, "- ");
        else if ("todo".equals(key)) r = MdEdit.linePrefix(text, a, "- [ ] ");
        else if ("hr".equals(key)) r = MdEdit.insert(text, a, "\n\n---\n\n");
        else return;
        apply(r);
    }

    private void apply(MdEdit.Result r) {
        editor.setText(r.text);
        editor.setSelection(Math.min(r.start, r.text.length()),
                Math.min(r.end, r.text.length()));
    }

    private void pushUndo(String text) {
        undo.add(text);
        if (undo.size() > 100) undo.remove(0);
        redo.clear();
    }

    private void stepBack() {
        if (undo.isEmpty()) return;
        String prev = undo.remove(undo.size() - 1);
        redo.add(editor.getText().toString());
        editor.setText(prev);
        editor.setSelection(prev.length());
    }

    private void stepForward() {
        if (redo.isEmpty()) return;
        String next = redo.remove(redo.size() - 1);
        undo.add(editor.getText().toString());
        editor.setText(next);
        editor.setSelection(next.length());
    }

    private void insertImage() {
        new AlertDialog.Builder(this)
                .setTitle(R.string.ne_pick_image_source)
                .setItems(new String[]{getString(R.string.ne_pick_gallery),
                                getString(R.string.ne_pick_existing)},
                        new DialogInterface.OnClickListener() {
                            @Override
                            public void onClick(DialogInterface d, int which) {
                                if (which == 0) pickFromGallery();
                                else pickFromWorkspace();
                            }
                        })
                .show();
    }

    /** 相册（系统文档选择器）→ 复制进 Attachments → 插入 Markdown。 */
    private void pickFromGallery() {
        Intent i = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        i.addCategory(Intent.CATEGORY_OPENABLE);
        i.setType("image/*");
        startActivityForResult(i, REQ_IMAGE);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode != REQ_IMAGE || resultCode != RESULT_OK || data == null) return;
        Uri uri = data.getData();
        if (uri == null) return;
        Toast.makeText(this, R.string.ne_importing, Toast.LENGTH_SHORT).show();
        try {
            InputStream in = getContentResolver().openInputStream(uri);
            com.notecode.data.AttachmentRepo repo =
                    new com.notecode.data.AttachmentRepo(
                            new com.notecode.data.FileNoteRepository(WorkspacePaths.root(this)));
            String rel = repo.importStream(in, "image-" + System.currentTimeMillis() + ".png");
            insertAtCursor(rel);
            Toast.makeText(this, getString(R.string.ne_imported, rel), Toast.LENGTH_SHORT).show();
        } catch (Exception e) {
            Toast.makeText(this, getString(R.string.ne_import_failed, e.getMessage()),
                    Toast.LENGTH_LONG).show();
        }
    }

    /** 从工作区已有附件里挑一张插入。 */
    private void pickFromWorkspace() {
        com.notecode.data.AttachmentRepo repo = new com.notecode.data.AttachmentRepo(
                new com.notecode.data.FileNoteRepository(WorkspacePaths.root(this)));
        final List<String> images = repo.images();
        if (images.isEmpty()) {
            Toast.makeText(this, R.string.ne_no_attachments, Toast.LENGTH_SHORT).show();
            return;
        }
        new AlertDialog.Builder(this)
                .setTitle(R.string.ne_pick_existing)
                .setItems(images.toArray(new String[0]), new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int which) {
                        insertAtCursor(images.get(which));
                    }
                })
                .show();
    }

    private void insertAtCursor(String rel) {
        String text = editor.getText().toString();
        int a = Math.max(0, editor.getSelectionStart());
        pushUndo(text);
        apply(MdEdit.insert(text, a, "![](" + rel + ")"));
    }

    /** 把正文里的 ==高亮== 做成一张挖空卡（写 .notecode/cards.json）。 */
    private void makeCardFromHighlights() {
        String text = editor.getText().toString();
        if (com.notecode.util.Cloze.answers(text).isEmpty()) {
            Toast.makeText(this, R.string.ne_no_cloze, Toast.LENGTH_SHORT).show();
            return;
        }
        save();
        com.notecode.data.CardStore store =
                new com.notecode.data.CardStore(WorkspacePaths.root(this));
        com.notecode.data.CardInfo card = new com.notecode.data.CardInfo();
        card.id = "n" + System.currentTimeMillis();
        card.type = "cloze";
        card.deck = getString(R.string.ne_deck_default);
        card.source = path;
        card.state = "newCard";
        store.save(card);
        Toast.makeText(this, R.string.ne_card_created, Toast.LENGTH_SHORT).show();
    }

    // ── 保存 ─────────────────────────────────────
    private void save() {
        if (!dirty || editor == null) return;
        repo.write(path, editor.getText().toString());
        dirty = false;
        status.setText(getString(com.notecode.app.R.string.ne_saved));
    }

    @Override
    protected void onPause() {
        super.onPause();
        save();
    }
}
