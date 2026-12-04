package com.notecode.docs;

import android.app.Activity;
import android.os.Bundle;
import android.text.Editable;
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

import com.notecode.data.FileNoteRepository;
import com.notecode.data.NoteRepository;
import com.notecode.ui.Ui;
import com.notecode.util.Texts;

import java.io.File;

/** 编辑器（G02 保存 / G04 预览）：源码编辑 + 块级预览，停手 0.8 秒自动保存。 */
public class EditorActivity extends Activity {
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
        repo = new FileNoteRepository(new File(workspaceRoot()));

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.BG);

        LinearLayout bar = Ui.topBar(this, Texts.titleOf(path));
        status = new TextView(this);
        status.setTextColor(Ui.TEXT3);
        status.setTextSize(11);
        status.setPadding(Ui.dp(this, 8), 0, Ui.dp(this, 10), 0);
        bar.addView(status);

        toggle = Ui.action(this, "预览");
        toggle.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                setPreviewing(!previewing);
            }
        });
        bar.addView(toggle);
        root.addView(bar, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        editor = new EditText(this);
        editor.setBackgroundColor(Ui.BG);
        editor.setTextColor(Ui.TEXT);
        editor.setHint("开始写 Markdown…");
        editor.setHintTextColor(Ui.TEXT3);
        editor.setGravity(Gravity.TOP | Gravity.START);
        editor.setPadding(Ui.dp(this, 16), Ui.dp(this, 12), Ui.dp(this, 16), Ui.dp(this, 12));
        editor.setTextSize(16);
        editor.setText(repo.read(path));
        editor.addTextChangedListener(new TextWatcher() {
            @Override
            public void beforeTextChanged(CharSequence s, int start, int count, int after) {
            }

            @Override
            public void onTextChanged(CharSequence s, int start, int before, int count) {
            }

            @Override
            public void afterTextChanged(Editable s) {
                dirty = true;
                status.setText("编辑中…");
                editor.removeCallbacks(saveTask);
                editor.postDelayed(saveTask, 800);
            }
        });

        preview = new PreviewView(this);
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
        root.addView(stage, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0));
        LinearLayout.LayoutParams stageLp = (LinearLayout.LayoutParams) stage.getLayoutParams();
        stageLp.weight = 1f;

        setContentView(root);
    }

    private void setPreviewing(boolean on) {
        if (on) save();                       // 切预览前先落盘，避免看到旧内容
        previewing = on;
        if (on) {
            preview.render(editor.getText().toString());
            previewScroll.setVisibility(View.VISIBLE);
            editor.setVisibility(View.GONE);
            toggle.setText("编辑");
            hideKeyboard();
        } else {
            previewScroll.setVisibility(View.GONE);
            editor.setVisibility(View.VISIBLE);
            editor.requestFocus();
            toggle.setText("预览");
        }
    }

    private void hideKeyboard() {
        try {
            InputMethodManager imm = (InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
            if (imm != null) imm.hideSoftInputFromWindow(editor.getWindowToken(), 0);
        } catch (Exception ignored) {
        }
    }

    private String workspaceRoot() {
        String saved = getSharedPreferences("notecode", MODE_PRIVATE).getString("root", null);
        if (saved != null && !saved.trim().isEmpty()) return saved.trim();
        return DocsActivity.DEFAULT_ROOT;
    }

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
