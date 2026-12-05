package com.notecode.cards;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.RectF;
import android.os.Bundle;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.widget.FrameLayout;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.app.R;
import com.notecode.data.AttachmentRepo;
import com.notecode.data.CardInfo;
import com.notecode.data.CardStore;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.util.Occlusion;

import java.io.File;
import java.util.List;

/** 遮挡卡：选一张工作区图片，拖出一个遮挡框，存成闪卡。 */
public class OcclusionActivity extends Activity {
    private AttachmentRepo repo;
    private String picked;
    private OcclusionOverlay overlay;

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
        root.addView(Design.topBar(this, getString(R.string.ne_occlusion_title)),
                Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        root.addView(new TextView(this));   // 占位，实际内容在选择后填
        FrameLayout stage = new FrameLayout(this);
        stage.setId(android.R.id.content + 1000);
        root.addView(stage, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        TextView save = Ui.action(this, getString(R.string.ne_save));
        save.setLayoutParams(new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        save.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                saveCard();
            }
        });
        root.addView(save);
        setContentView(root);
        pickImage();
    }

    private void pickImage() {
        final List<String> images = repo.images();
        if (images.isEmpty()) {
            Toast.makeText(this, R.string.ne_no_attachments, Toast.LENGTH_LONG).show();
            finish();
            return;
        }
        new AlertDialog.Builder(this)
                .setTitle(R.string.ne_pick_existing)
                .setItems(images.toArray(new String[0]), new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int which) {
                        picked = images.get(which);
                        showImage(picked);
                    }
                })
                .setNegativeButton(R.string.ne_cancel, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int w) {
                        finish();
                    }
                })
                .show();
    }

    private void showImage(String rel) {
        File f = repo.file(rel);
        Bitmap bmp = BitmapFactory.decodeFile(f.getAbsolutePath());
        if (bmp == null) {
            Toast.makeText(this, R.string.ne_attach_not_image, Toast.LENGTH_SHORT).show();
            finish();
            return;
        }
        FrameLayout stage = findViewById(android.R.id.content + 1000);
        stage.removeAllViews();
        ImageView iv = new ImageView(this);
        iv.setImageBitmap(bmp);
        iv.setAdjustViewBounds(true);
        stage.addView(iv, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        overlay = new OcclusionOverlay();
        stage.addView(overlay, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        Toast.makeText(this, R.string.ne_occlusion_drag, Toast.LENGTH_LONG).show();
    }

    private void saveCard() {
        if (picked == null || overlay == null || overlay.rect == null) {
            Toast.makeText(this, R.string.ne_occlusion_need_box, Toast.LENGTH_SHORT).show();
            return;
        }
        CardStore store = new CardStore(WorkspacePaths.root(this));
        CardInfo card = new CardInfo();
        card.id = "o" + System.currentTimeMillis();
        card.type = "occlusion";
        card.deck = getString(R.string.ne_deck_default);
        card.source = picked;
        card.image = picked;
        card.occlusion = overlay.rect.format();
        card.state = "newCard";
        store.save(card);
        Toast.makeText(this, R.string.ne_occlusion_saved, Toast.LENGTH_SHORT).show();
        finish();
    }

    /** 覆盖层：拖出矩形，四周压暗。 */
    private final class OcclusionOverlay extends View {
        private final Paint dim = new Paint();
        private final Paint line = new Paint(Paint.ANTI_ALIAS_FLAG);
        Occlusion rect;
        private float left;
        private float top;
        private float right;
        private float bottom;
        private boolean dragging;

        OcclusionOverlay() {
            super(OcclusionActivity.this);
            dim.setColor(Color.argb(160, 0, 0, 0));
            line.setColor(Ui.ACCENT2);
            line.setStyle(Paint.Style.STROKE);
            line.setStrokeWidth(Ui.dp(OcclusionActivity.this, 2));
        }

        @Override
        protected void onDraw(Canvas c) {
            if (!dragging && rect == null) return;
            c.drawRect(0, 0, getWidth(), top, dim);
            c.drawRect(0, bottom, getWidth(), getHeight(), dim);
            c.drawRect(0, top, left, bottom, dim);
            c.drawRect(right, top, getWidth(), bottom, dim);
            c.drawRect(left, top, right, bottom, line);
        }

        @Override
        public boolean onTouchEvent(MotionEvent e) {
            switch (e.getActionMasked()) {
                case MotionEvent.ACTION_DOWN:
                    dragging = true;
                    left = e.getX();
                    top = e.getY();
                    right = left;
                    bottom = top;
                    rect = null;
                    invalidate();
                    return true;
                case MotionEvent.ACTION_MOVE:
                    right = e.getX();
                    bottom = e.getY();
                    invalidate();
                    return true;
                case MotionEvent.ACTION_UP:
                    dragging = false;
                    Occlusion box = Occlusion.fromPoints(left, top, e.getX(), e.getY(),
                            getWidth(), getHeight());
                    if (box.isUsable()) {
                        rect = box;
                        float[] px = box.toPixels(getWidth(), getHeight());
                        left = px[0];
                        top = px[1];
                        right = px[2];
                        bottom = px[3];
                    } else {
                        rect = null;
                        Toast.makeText(OcclusionActivity.this,
                                R.string.ne_occlusion_too_small, Toast.LENGTH_SHORT).show();
                    }
                    invalidate();
                    return true;
                default:
                    return super.onTouchEvent(e);
            }
        }
    }
}
