package com.notecode.docs;

import android.app.Activity;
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

import java.util.ArrayList;
import java.util.List;

/** 编辑器：源码编辑 + 块级预览 + 底部 Markdown 工具栏 + 自动保存。 */
public class EditorActivity extends Activity implements EditorToolbar.OnAction {
    public static final String EXTRA_PATH = "path";

    private NoteRepository repo;
    private EditText editor;
    private PreviewView preview;
    private ScrollView previewScroll;
    private TextView status;
    private TextView toggle;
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
        root.setBackgroundColor(Ui.BG);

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
        return bar;
    }

    private FrameLayout contentStage() {
        editor = new EditText(this);
        editor.setBackgroundColor(Ui.BG);
        editor.setTextColor(Ui.TEXT);
        editor.setHint(R.string.ne_editor_hint);
        editor.setHintTextColor(Ui.TEXT3);
        editor.setGravity(Gravity.TOP | Gravity.START);
        editor.setPadding(Ui.dp(this, 16), Ui.dp(this, 12), Ui.dp(this, 16), Ui.dp(this, 12));
        editor.setTextSize(16);
        editor.setText(repo.read(path));
        editor.addTextChangedListener(new SimpleWatcher());

        preview = new PreviewView(this, WorkspacePaths.root(this));
        previewScroll = new ScrollView(this);
        previewScroll.setBackgroundColor(Ui.BG);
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

    private void setPreviewing(boolean on) {
        if (on) save();
        previewing = on;
        if (on) {
            preview.render(editor.getText().toString());
            previewScroll.setVisibility(View.VISIBLE);
            editor.setVisibility(View.GONE);
            toggle.setText(R.string.ne_edit);
            hideKeyboard();
        } else {
            previewScroll.setVisibility(View.GONE);
            editor.setVisibility(View.VISIBLE);
            editor.requestFocus();
            toggle.setText(R.string.ne_preview);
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
        final EditText input = new EditText(this);
        input.setHint(R.string.ne_image_hint);
        final String text = editor.getText().toString();
        int a = Math.max(0, editor.getSelectionStart());
        pushUndo(text);
        new AlertDialog.Builder(this)
                .setTitle(R.string.ne_insert_image)
                .setView(input)
                .setPositiveButton(R.string.ne_ok, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        String url = input.getText().toString().trim();
                        if (url.isEmpty()) return;
                        apply(MdEdit.insert(text, a, "![](" + url + ")"));
                    }
                })
                .setNegativeButton(R.string.ne_cancel, null)
                .show();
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
