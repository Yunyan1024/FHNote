package com.notecode.mm;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.RectF;
import android.graphics.drawable.ColorDrawable;
import android.os.Bundle;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.app.R;
import com.notecode.data.CardInfo;
import com.notecode.data.CardStore;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.MindmapStore;
import com.notecode.data.NoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.util.Cloze;
import com.notecode.util.MindTree;
import com.notecode.util.Radius;
import com.notecode.util.Viewport;

import java.util.List;

/**
 * 思维导图：自绘画布。
 *
 * 这一版修「打开像一张白纸」：亮色下气泡是白底、又只描选中的那个，
 * 叠在白底画布上就只剩几行字；现在每个气泡都有边线，首屏还自动缩放到整幅图。
 * 交互补齐：点气泡出菜单（改名 / 加子节点 / 删除），拖气泡存坐标，
 * 空白拖动平移、双指缩放、双击空白回到居中。
 */
public class MindmapActivity extends Activity {
    public static final String EXTRA_NAME = "name";
    /** 气泡在画布坐标里的尺寸：侧车只存 x/y，尺寸固定才好跨版本对齐。 */
    static final int NODE_W = 156;
    static final int NODE_H = 46;
    /** 双击判定：两次点击间隔与位移上限。 */
    private static final long TAP_GAP_MS = 300;

    private String name = "";
    private MindTree tree;
    private MindmapStore store;
    private CanvasView canvas;
    private MindTree.Node selected;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(new ColorDrawable(Ui.BG));
        String extra = getIntent().getStringExtra(EXTRA_NAME);
        if (extra != null && !extra.isEmpty()) name = extra;
        NoteRepository notes = new FileNoteRepository(WorkspacePaths.root(this));
        store = new MindmapStore(notes);
        tree = store.load(name);
        setContentView(buildRoot());
    }

    @Override
    protected void onPause() {
        super.onPause();
        persist(false);
    }

    // ── 搭页面 ───────────────────────────────────
    private LinearLayout buildRoot() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.background(root.getContext()));

        LinearLayout bar = Design.topBar(this, name);
        bar.addView(action("\u2728", new Runnable() {
            @Override
            public void run() {
                makeCards();
            }
        }));
        bar.addView(action(getString(R.string.ne_mm_add_child), new Runnable() {
            @Override
            public void run() {
                addChild();
            }
        }));
        bar.addView(action(getString(R.string.ne_mm_center), new Runnable() {
            @Override
            public void run() {
                canvas.centerView();
            }
        }));
        bar.addView(action(getString(R.string.ne_save), new Runnable() {
            @Override
            public void run() {
                persist(true);
            }
        }));
        root.addView(bar, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        canvas = new CanvasView();
        root.addView(canvas, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        return root;
    }

    /** 顶栏动作按钮。 */
    private TextView action(String label, final Runnable todo) {
        TextView t = Ui.action(this, label);
        t.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                todo.run();
            }
        });
        return t;
    }

    // ── 数据动作 ─────────────────────────────────
    private void persist(boolean toast) {
        store.save(name, tree);
        if (toast) {
            Toast.makeText(this, R.string.ne_saved, Toast.LENGTH_SHORT).show();
        }
    }

    /** 选中节点上加一个子节点，并把视图移过去。 */
    private void addChild() {
        if (selected == null) {
            Toast.makeText(this, R.string.ne_mm_pick_first, Toast.LENGTH_SHORT).show();
            return;
        }
        selected = tree.addChild(selected, getString(R.string.ne_mm_new_node));
        canvas.centerOn(selected);
        canvas.invalidate();
        persist(false);
    }

    private void deleteNode(MindTree.Node node) {
        if (node == tree.root) {
            Toast.makeText(this, R.string.ne_mm_root_keep, Toast.LENGTH_SHORT).show();
            return;
        }
        tree.remove(node);
        if (selected == node) selected = null;
        canvas.invalidate();
        persist(false);
        Toast.makeText(this, R.string.ne_mm_deleted, Toast.LENGTH_SHORT).show();
    }

    /** 点气泡：改名 / 加子节点 / 删除，一个入口三件事。 */
    private void nodeMenu(final MindTree.Node node) {
        Design.sheet(this, node.text, new String[]{
                getString(R.string.ne_mm_edit_node),
                getString(R.string.ne_mm_add_child),
                getString(R.string.ne_action_delete)}, new Design.OnPick() {
            @Override
            public void onPick(int index) {
                if (index == 0) {
                    editText(node);
                } else if (index == 1) {
                    selected = node;
                    addChild();
                } else {
                    deleteNode(node);
                }
            }
        });
    }

    private void editText(final MindTree.Node node) {
        final EditText input = new EditText(this);
        input.setText(node.text);
        input.setSelection(node.text.length());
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

    /** 整图制卡：把含 `==高亮==` 的节点各生成一张挖空卡。 */
    private void makeCards() {
        int made = 0;
        CardStore cards = new CardStore(WorkspacePaths.root(this));
        String source = "Mindmaps/" + name + ".md";
        for (MindTree.Node n : tree.nodes()) {
            if (!Cloze.hasCloze(n.text)) continue;
            CardInfo card = new CardInfo();
            card.id = "m" + System.currentTimeMillis() + "-" + made;
            card.type = "cloze";
            card.deck = getString(R.string.ne_deck_default);
            card.source = source;
            card.anchor = n.text;
            card.state = "newCard";
            cards.save(card);
            made++;
        }
        Toast.makeText(this, made == 0 ? getString(R.string.ne_no_cloze)
                : getString(R.string.ne_mm_cards_made, made), Toast.LENGTH_SHORT).show();
    }

    // ── 画布 ─────────────────────────────────────
    /** 自绘画布：气泡 + 连线，拖动改坐标，双指缩放，双击空白居中。 */
    private final class CanvasView extends View {
        private final Paint box = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Paint line = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Paint label = new Paint(Paint.ANTI_ALIAS_FLAG);
        private MindTree.Node dragging;
        private float lastX;
        private float lastY;
        private float downX;
        private float downY;
        private float panX;
        private float panY;
        private float scale = 1f;
        private float pinchStart;
        private float pinchBase = 1f;
        private long lastTapAt;
        private float lastTapX;
        private float lastTapY;
        private boolean centered;

        CanvasView() {
            super(MindmapActivity.this);
            setBackground(Ui.background(getContext()));
            line.setColor(Ui.BORDER);
            line.setStrokeWidth(Ui.dp(MindmapActivity.this, 1.5f));
            line.setStyle(Paint.Style.STROKE);
        }

        @Override
        protected void onSizeChanged(int w, int h, int oldW, int oldH) {
            super.onSizeChanged(w, h, oldW, oldH);
            if (!centered && w > 0 && h > 0) {
                centered = true;
                centerView();
            }
        }

        @Override
        protected void onDraw(Canvas c) {
            List<MindTree.Node> all = tree.nodes();
            for (MindTree.Node n : all) {
                for (MindTree.Node child : n.children) link(c, n, child);
            }
            for (MindTree.Node n : all) node(c, n);
        }

        private void link(Canvas c, MindTree.Node from, MindTree.Node to) {
            float x1 = sx(from.x + NODE_W);
            float y1 = sy(from.y + NODE_H / 2f);
            float x2 = sx(to.x);
            float y2 = sy(to.y + NODE_H / 2f);
            float mid = (x1 + x2) / 2f;
            c.drawLine(x1, y1, mid, y1, line);
            c.drawLine(mid, y1, mid, y2, line);
            c.drawLine(mid, y2, x2, y2, line);
        }

        /** 画一个气泡：实底 + 1px 边线（白底白框的坑就在这）。 */
        private void node(Canvas c, MindTree.Node n) {
            RectF r = rectOf(n);
            float rad = Ui.dp(MindmapActivity.this, Radius.pill(NODE_H)) * scale;
            boolean on = n == selected;
            box.setStyle(Paint.Style.FILL);
            box.setColor(on ? Ui.ACCENT : Ui.ELEV);
            c.drawRoundRect(r, rad, rad, box);
            box.setStyle(Paint.Style.STROKE);
            box.setStrokeWidth(Math.max(1f, Ui.dp(MindmapActivity.this, 1f) * scale));
            box.setColor(on ? Ui.ACCENT2 : Ui.BORDER);
            c.drawRoundRect(r, rad, rad, box);
            box.setStyle(Paint.Style.FILL);

            label.setTextSize(Ui.dp(MindmapActivity.this, 13) * scale);
            label.setColor(on ? Color.WHITE : Ui.TEXT);
            float pad = Ui.dp(MindmapActivity.this, 10) * scale;
            c.drawText(clip(n.text, r.width() - pad * 2), r.left + pad,
                    r.centerY() + label.getTextSize() / 3f, label);
        }

        private String clip(String s, float maxPx) {
            if (label.measureText(s) <= maxPx) return s;
            String out = s;
            while (out.length() > 1 && label.measureText(out + "\u2026") > maxPx) {
                out = out.substring(0, out.length() - 1);
            }
            return out + "\u2026";
        }

        /** 两指间距。 */
        private float spacing(MotionEvent e) {
            if (e.getPointerCount() < 2) return 0f;
            float dx = e.getX(0) - e.getX(1);
            float dy = e.getY(0) - e.getY(1);
            return (float) Math.hypot(dx, dy);
        }

        private float sx(double x) {
            return (float) (x * scale + panX);
        }

        private float sy(double y) {
            return (float) (y * scale + panY);
        }

        private RectF rectOf(MindTree.Node n) {
            return new RectF(sx(n.x), sy(n.y), sx(n.x + NODE_W), sy(n.y + NODE_H));
        }

        /** 视图居中：整幅图缩放到能全部看见（算术在 util/Viewport 里，可自测）。 */
        void centerView() {
            Viewport.Fit fit = Viewport.fit(tree.bounds(), NODE_W, NODE_H,
                    getWidth(), getHeight(), Ui.dp(MindmapActivity.this, 20));
            if (fit == null) return;
            scale = fit.scale;
            panX = fit.panX;
            panY = fit.panY;
            invalidate();
        }

        /** 把某个节点挪到屏幕中间（加完子节点别让人自己找）。 */
        void centerOn(MindTree.Node n) {
            int w = getWidth();
            int h = getHeight();
            if (w <= 0 || h <= 0) return;
            panX = (float) (w / 2f - (n.x + NODE_W / 2f) * scale);
            panY = (float) (h / 2f - (n.y + NODE_H / 2f) * scale);
        }

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_POINTER_DOWN:
                    pinchStart = spacing(e);
                    pinchBase = scale;
                    return true;
                case MotionEvent.ACTION_POINTER_UP:
                    pinchStart = 0f;
                    return true;
                case MotionEvent.ACTION_DOWN:
                    return onDown(e);
                case MotionEvent.ACTION_MOVE:
                    return onMove(e);
                case MotionEvent.ACTION_UP:
                    return onUp(e);
                default:
                    return true;
            }
        }

        private boolean onDown(MotionEvent e) {
            lastX = e.getX();
            lastY = e.getY();
            downX = lastX;
            downY = lastY;
            dragging = hit(e.getX(), e.getY());
            return true;
        }

        private boolean onMove(MotionEvent e) {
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
                dragging.x += dx / scale;
                dragging.y += dy / scale;
            } else {
                panX += dx;
                panY += dy;
            }
            invalidate();
            return true;
        }

        private boolean onUp(MotionEvent e) {
            pinchStart = 0f;
            float moved = Math.abs(e.getX() - downX) + Math.abs(e.getY() - downY);
            float slop = Ui.dp(MindmapActivity.this, 8);
            if (dragging != null) {
                MindTree.Node hit = dragging;
                dragging = null;
                selected = hit;
                invalidate();
                if (moved < slop) {
                    nodeMenu(hit);
                } else {
                    persist(false);
                }
                return true;
            }
            if (moved < slop) doubleTap(e);
            return true;
        }

        /** 空白处双击：回到居中。 */
        private void doubleTap(MotionEvent e) {
            long now = System.currentTimeMillis();
            boolean again = now - lastTapAt < TAP_GAP_MS
                    && Math.abs(e.getX() - lastTapX) < Ui.dp(MindmapActivity.this, 40)
                    && Math.abs(e.getY() - lastTapY) < Ui.dp(MindmapActivity.this, 40);
            lastTapAt = again ? 0 : now;
            lastTapX = e.getX();
            lastTapY = e.getY();
            if (again) {
                selected = null;
                centerView();
            }
        }

        /** 命中最上层的那个气泡。 */
        private MindTree.Node hit(float x, float y) {
            List<MindTree.Node> all = tree.nodes();
            for (int i = all.size() - 1; i >= 0; i--) {
                if (rectOf(all.get(i)).contains(x, y)) return all.get(i);
            }
            return null;
        }
    }
}
