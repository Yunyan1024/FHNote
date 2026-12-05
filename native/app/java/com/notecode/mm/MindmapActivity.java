package com.notecode.mm;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.RectF;
import android.os.Bundle;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.app.R;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.MindmapStore;
import com.notecode.data.NoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.util.MindTree;

import java.util.ArrayList;
import java.util.List;

/** 思维导图：自绘画布，拖气泡改坐标，点气泡改文字，侧车存坐标。 */
public class MindmapActivity extends Activity {
    public static final String EXTRA_NAME = "name";

    private String name = "";
    private MindTree tree;
    private MindmapStore store;
    private CanvasView canvas;
    private MindTree.Node selected;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        String extra = getIntent().getStringExtra(EXTRA_NAME);
        if (extra != null) name = extra;
        NoteRepository notes = new FileNoteRepository(WorkspacePaths.root(this));
        store = new MindmapStore(notes);
        tree = store.load(name);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.background(root.getContext()));

        LinearLayout bar = Design.topBar(this, name);
        TextView add = Ui.action(this, getString(R.string.ne_mm_add_child));
        add.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                addChild();
            }
        });
        TextView make = Ui.action(this, "✨");
        make.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                makeCards();
            }
        });
        bar.addView(make);
        TextView save = Ui.action(this, getString(R.string.ne_save));
        save.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                persist(true);
            }
        });
        bar.addView(add);
        bar.addView(save);
        root.addView(bar, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        canvas = new CanvasView();
        root.addView(canvas, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);
    }

    private void persist(boolean toast) {
        store.save(name, tree);
        if (toast) {
            Toast.makeText(this, R.string.ne_saved, Toast.LENGTH_SHORT).show();
        }
    }

    /** 整图制卡：把含 `==高亮==` 的节点各生成一张挖空卡。 */
    private void makeCards() {
        int made = 0;
        com.notecode.data.CardStore store = new com.notecode.data.CardStore(
                WorkspacePaths.root(this));
        String source = "Mindmaps/" + name + ".md";
        for (MindTree.Node n : tree.nodes()) {
            if (!com.notecode.util.Cloze.hasCloze(n.text)) continue;
            com.notecode.data.CardInfo card = new com.notecode.data.CardInfo();
            card.id = "m" + System.currentTimeMillis() + "-" + made;
            card.type = "cloze";
            card.deck = getString(R.string.ne_deck_default);
            card.source = source;
            card.anchor = n.text;
            card.state = "newCard";
            store.save(card);
            made++;
        }
        Toast.makeText(this, made == 0 ? getString(R.string.ne_no_cloze)
                : getString(R.string.ne_mm_cards_made, made), Toast.LENGTH_SHORT).show();
    }

    private void addChild() {
        if (selected == null) {
            Toast.makeText(this, R.string.ne_mm_pick_first, Toast.LENGTH_SHORT).show();
            return;
        }
        MindTree.Node child = new MindTree.Node(getString(R.string.ne_mm_new_node),
                selected.level + 1);
        child.x = selected.x + 170;
        child.y = selected.y + 56 * (selected.children.size() + 1);
        selected.children.add(child);
        selected = child;
        canvas.invalidate();
        persist(false);
    }

    private void editText(final MindTree.Node node) {
        final EditText input = new EditText(this);
        input.setText(node.text);
        input.setTextColor(Ui.TEXT);
        new AlertDialog.Builder(this)
                .setTitle(R.string.ne_mm_edit_node)
                .setView(input)
                .setPositiveButton(R.string.ne_ok, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        String text = input.getText().toString().trim();
                        if (text.isEmpty()) return;
                        node.text = text;
                        canvas.invalidate();
                        persist(false);
                    }
                })
                .setNegativeButton(R.string.ne_cancel, null)
                .show();
    }

    /** 自绘画布：气泡 + 连线，拖动画布或气泡。 */
    private final class CanvasView extends View {
        private final Paint box = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Paint line = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Paint text = new Paint(Paint.ANTI_ALIAS_FLAG);
        private MindTree.Node dragging;
        private float lastX;
        private float lastY;
        private float downX;
        private float downY;
        private float panX;
        private float panY;
        private float scale = 1f;
        private float pinchStart = 0f;
        private float pinchBase = 1f;

        CanvasView() {
            super(MindmapActivity.this);
            setBackground(Ui.background(getContext()));
            line.setColor(Ui.BORDER);
            line.setStrokeWidth(Ui.dp(MindmapActivity.this, 1.5f));
            text.setColor(Ui.TEXT);
            text.setTextSize(Ui.dp(MindmapActivity.this, 13));
        }

        @Override
        protected void onDraw(Canvas c) {
            for (MindTree.Node n : tree.nodes()) {
                for (MindTree.Node child : n.children) {
                    c.drawLine(sx(n.x + 140), sy(n.y + 20), sx(child.x), sy(child.y + 20), line);
                }
            }
            for (MindTree.Node n : tree.nodes()) {
                RectF rect = rectOf(n);
                box.setColor(n == selected ? Ui.ACCENT : Ui.ELEV);
                c.drawRoundRect(rect, Ui.dp(MindmapActivity.this, 10),
                        Ui.dp(MindmapActivity.this, 10), box);
                if (n == selected) {
                    box.setColor(Ui.ACCENT2);
                    box.setStyle(Paint.Style.STROKE);
                    box.setStrokeWidth(Ui.dp(MindmapActivity.this, 2));
                    c.drawRoundRect(rect, Ui.dp(MindmapActivity.this, 10),
                            Ui.dp(MindmapActivity.this, 10), box);
                    box.setStyle(Paint.Style.FILL);
                }
                text.setColor(n == selected ? Color.WHITE : Ui.TEXT);
                c.drawText(clip(n.text), rect.left + Ui.dp(MindmapActivity.this, 10),
                        rect.top + Ui.dp(MindmapActivity.this, 25), text);
            }
        }

        /** 两指间距。 */
        private float spacing(MotionEvent e) {
            if (e.getPointerCount() < 2) return 0f;
            float dx = e.getX(0) - e.getX(1);
            float dy = e.getY(0) - e.getY(1);
            return (float) Math.hypot(dx, dy);
        }

        private String clip(String s) {
            if (s.length() <= 12) return s;
            return s.substring(0, 11) + "…";
        }

        private float sx(double x) {
            return (float) (x * scale + panX);
        }

        private float sy(double y) {
            return (float) (y * scale + panY);
        }

        private RectF rectOf(MindTree.Node n) {
            return new RectF(sx(n.x), sy(n.y), sx(n.x + 140), sy(n.y + 40));
        }

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_POINTER_DOWN:
                    pinchStart = spacing(e);
                    pinchBase = scale;
                    return true;
                case MotionEvent.ACTION_DOWN:
                    lastX = e.getX();
                    lastY = e.getY();
                    downX = lastX;
                    downY = lastY;
                    dragging = null;
                    for (MindTree.Node n : tree.nodes()) {
                        if (rectOf(n).contains(e.getX(), e.getY())) {
                            dragging = n;
                            break;
                        }
                    }
                    return true;
                case MotionEvent.ACTION_MOVE:
                    if (e.getPointerCount() >= 2 && pinchStart > 0) {
                        float factor = spacing(e) / pinchStart;
                        scale = Math.max(0.4f, Math.min(3f, pinchBase * factor));
                        invalidate();
                        return true;
                    }
                    float dx = e.getX() - lastX;
                    float dy = e.getY() - lastY;
                    lastX = e.getX();
                    lastY = e.getY();
                    if (dragging != null) {
                        dragging.x += dx;
                        dragging.y += dy;
                    } else {
                        panX += dx;
                        panY += dy;
                    }
                    invalidate();
                    return true;
                case MotionEvent.ACTION_UP:
                    pinchStart = 0f;
                    if (dragging != null) {
                        persistentTap(dragging, e);
                    }
                    return true;
                default:
                    return super.onTouchEvent(e);
            }
        }

        /** 松手：位移很小视为点击（改字），否则视为拖动（存坐标）。 */
        private void persistentTap(MindTree.Node node, MotionEvent e) {
            selected = node;
            float moved = Math.abs(e.getX() - downX) + Math.abs(e.getY() - downY);
            boolean tap = moved < Ui.dp(MindmapActivity.this, 8);
            dragging = null;
            invalidate();
            if (tap) {
                editText(node);
            } else {
                persist(false);
            }
        }
    }
}
