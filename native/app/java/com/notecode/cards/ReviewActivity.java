package com.notecode.cards;

import android.app.Activity;
import android.content.DialogInterface;
import android.content.Intent;
import android.os.Bundle;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.data.CardInfo;
import com.notecode.data.CardStore;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.NoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.app.R;
import com.notecode.util.Cloze;
import com.notecode.util.Fsrs;
import com.notecode.util.Texts;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Locale;

/** 复习页：正面挖空 → 显示答案 → 四档评分（FSRS 调度）→ 下一张。 */
public class ReviewActivity extends Activity {
    public static final String EXTRA_DECK = "deck";

    private CardStore store;
    private NoteRepository notes;
    private String deck = "";
    private final List<CardInfo> queue = new ArrayList<CardInfo>();
    private int index;
    private boolean answered;

    private TextView title;
    private TextView progress;
    private TextView body;
    private LinearLayout actions;
    private LaserView laser;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        com.notecode.util.Fsrs.desiredRetention = getSharedPreferences(
                com.notecode.data.WorkspacePaths.PREFS, MODE_PRIVATE)
                .getInt("retention", 90) / 100.0;
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        deck = getIntent().getStringExtra(EXTRA_DECK);
        if (deck == null) deck = "";
        store = new CardStore(WorkspacePaths.root(this));
        notes = new FileNoteRepository(WorkspacePaths.root(this));
        buildUi();
        fillQueue();
        showCurrent();
    }

    /** 顶栏复习工具：激光笔 / 写字笔（长按清空）/ 笔宽。 */
    private void addToolButtons(LinearLayout bar) {
        TextView laserBtn = Ui.action(this, getString(R.string.ne_laser));
        laserBtn.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                if (laser == null) return;
                laser.setLaserOn(!laser.isLaserOn());
                Toast.makeText(ReviewActivity.this,
                        laser.isLaserOn() ? R.string.ne_laser_on : R.string.ne_laser_off,
                        Toast.LENGTH_SHORT).show();
            }
        });
        bar.addView(laserBtn);
        TextView penBtn = Ui.action(this, getString(R.string.ne_pen));
        penBtn.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                if (laser == null) return;
                laser.setPenOn(!laser.isPenOn());
                Toast.makeText(ReviewActivity.this,
                        laser.isPenOn() ? R.string.ne_pen_on : R.string.ne_pen_off,
                        Toast.LENGTH_SHORT).show();
            }
        });
        penBtn.setOnLongClickListener(new View.OnLongClickListener() {
            @Override
            public boolean onLongClick(View v) {
                if (laser != null) laser.clearStrokes();
                Toast.makeText(ReviewActivity.this, R.string.ne_clear_ink,
                        Toast.LENGTH_SHORT).show();
                return true;
            }
        });
        bar.addView(penBtn);
        TextView widthBtn = Ui.action(this, getString(R.string.ne_pen_width));
        widthBtn.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                if (laser == null) return;
                float cur = laser.penWidthDp();
                laser.setPenWidthDp(cur < 3 ? 3 : (cur < 6 ? 6 : 1.5f));
                int label = laser.penWidthDp() < 3 ? R.string.ne_pen_thin
                        : (laser.penWidthDp() < 6 ? R.string.ne_pen_mid : R.string.ne_pen_thick);
                Toast.makeText(ReviewActivity.this, label, Toast.LENGTH_SHORT).show();
            }
        });
        bar.addView(widthBtn);
    }

    private void buildUi() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.background(root.getContext()));
        LinearLayout bar = Design.topBar(this, deck);
        progress = new TextView(this);
        progress.setTextColor(Ui.TEXT3);
        progress.setTextSize(11);
        progress.setPadding(Ui.dp(this, 8), 0, Ui.dp(this, 12), 0);
        bar.addView(progress);
        addToolButtons(bar);
        TextView more = Ui.iconButton(this, "⋮", Ui.TEXT2);
        more.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                cardMenu();
            }
        });
        bar.addView(more);
        root.addView(bar, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        ScrollView sv = new ScrollView(this);
        sv.setBackground(Ui.background(sv.getContext()));
        LinearLayout pad = new LinearLayout(this);
        pad.setOrientation(LinearLayout.VERTICAL);
        pad.setPadding(Ui.dp(this, 18), Ui.dp(this, 18), Ui.dp(this, 18), Ui.dp(this, 18));
        title = new TextView(this);
        title.setTextColor(Ui.TEXT3);
        title.setTextSize(12);
        pad.addView(title);
        body = new TextView(this);
        body.setTextColor(Ui.TEXT);
        body.setTextSize(17);
        body.setLineSpacing(Ui.dp(this, 5), 1f);
        body.setPadding(0, Ui.dp(this, 14), 0, 0);
        pad.addView(body);
        sv.addView(pad);
        android.widget.FrameLayout stage = new android.widget.FrameLayout(this);
        stage.addView(sv, new android.widget.FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        laser = new LaserView(this);
        stage.addView(laser, new android.widget.FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        root.addView(stage, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));

        actions = new LinearLayout(this);
        actions.setOrientation(LinearLayout.VERTICAL);
        actions.setBackgroundColor(Ui.SIDE);
        actions.setPadding(Ui.dp(this, 12), Ui.dp(this, 10), Ui.dp(this, 12), Ui.dp(this, 16));
        root.addView(actions, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
        setContentView(root);
    }

    private void fillQueue() {
        queue.clear();
        long now = System.currentTimeMillis();
        for (CardInfo c : store.cards()) {
            if (!c.deck.equals(deck)) continue;
            if (c.isDue(now)) queue.add(c);
        }
        index = 0;
    }

    private void showCurrent() {
        actions.removeAllViews();
        answered = false;
        if (laser != null) laser.clearStrokes();
        if (queue.isEmpty()) {
            title.setText(R.string.ne_review_none);
            body.setText(R.string.ne_review_none_body);
            progress.setText("");
            return;
        }
        if (index >= queue.size()) {
            title.setText(R.string.ne_review_done);
            body.setText(getString(R.string.ne_review_done_body, queue.size()));
            progress.setText("");
            return;
        }
        CardInfo c = queue.get(index);
        if ("occlusion".equals(c.type)) {
            showOcclusion(c, false);
            return;
        }
        progress.setText((index + 1) + " / " + queue.size());
        title.setText(Texts.titleOf(c.source) + " · " + stateLabel(c.state));
        String text = notes.read(c.source);
        String front = com.notecode.util.CardFace.front(c, text);
        body.setText(front.isEmpty()
                ? getString(R.string.ne_card_no_content) : front);
        actions.addView(big(getString(R.string.ne_show_answer), new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                reveal();
            }
        }));
    }

    /** 遮挡卡：图片 + 遮住框内区域；显示答案时揭掉。 */
    private void showOcclusion(CardInfo c, boolean revealed) {
        progress.setText((index + 1) + " / " + queue.size());
        title.setText(Texts.titleOf(c.source == null ? "" : c.source)
                + getString(R.string.ne_occlusion_tag));
        body.setText("");
        actions.removeAllViews();
        java.io.File file = new java.io.File(
                WorkspacePaths.rootString(this), c.image == null ? "" : c.image);
        android.graphics.Bitmap bmp = null;
        try {
            bmp = android.graphics.BitmapFactory.decodeFile(file.getAbsolutePath());
        } catch (Throwable ignored) {
        }
        if (bmp == null) {
            body.setText(getString(R.string.ne_image_missing, c.image == null ? "" : c.image));
            actions.addView(big(getString(R.string.ne_show_answer), new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    next();
                }
            }));
            return;
        }
        final android.graphics.Bitmap bitmap = bmp;
        android.view.View img = new android.view.View(this) {
            private final com.notecode.util.Occlusion box =
                    com.notecode.util.Occlusion.parse(
                            queue.get(index).occlusion == null ? "" : queue.get(index).occlusion);
            private final boolean reveal = revealed;

            @Override
            protected void onDraw(android.graphics.Canvas canvas) {
                float scale = Math.min(getWidth() / (float) bitmap.getWidth(),
                        getHeight() / (float) bitmap.getHeight());
                float w = bitmap.getWidth() * scale;
                float h = bitmap.getHeight() * scale;
                float ox = (getWidth() - w) / 2f;
                float oy = (getHeight() - h) / 2f;
                canvas.drawBitmap(bitmap, null,
                        new android.graphics.RectF(ox, oy, ox + w, oy + h), null);
                if (reveal || box == null) return;
                float[] px = box.toPixels(w, h);
                android.graphics.Paint p = new android.graphics.Paint();
                p.setColor(android.graphics.Color.BLACK);
                canvas.drawRect(ox + px[0], oy + px[1], ox + px[2], oy + px[3], p);
            }
        };
        actions.addView(img, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, Ui.dp(this, 320)));
        actions.addView(revealed ? ratingRow() : big(getString(R.string.ne_show_answer),
                new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        showOcclusion(queue.get(index), true);
                    }
                }));
    }

    /** 卡面 ⋮：打开来源笔记 / 暂停这张卡 / 删除。 */
    private void cardMenu() {
        if (index >= queue.size()) return;
        final CardInfo c = queue.get(index);
        new android.app.AlertDialog.Builder(this)
                .setTitle(R.string.ne_card_actions)
                .setItems(new String[]{getString(R.string.ne_open_source_note),
                                getString(R.string.ne_suspend), getString(R.string.ne_menu_delete)},
                        new DialogInterface.OnClickListener() {
                            @Override
                            public void onClick(DialogInterface d, int which) {
                                if (which == 0) {
                                    Intent i = new Intent(ReviewActivity.this,
                                            com.notecode.docs.EditorActivity.class);
                                    i.putExtra(com.notecode.docs.EditorActivity.EXTRA_PATH,
                                            c.source);
                                    startActivity(i);
                                } else if (which == 1) {
                                    store.setSuspended(c.id, true);
                                    Toast.makeText(ReviewActivity.this, R.string.ne_cards_suspended,
                                            Toast.LENGTH_SHORT).show();
                                    next();
                                } else {
                                    store.remove(c.id);
                                    Toast.makeText(ReviewActivity.this, R.string.ne_card_deleted,
                                            Toast.LENGTH_SHORT).show();
                                    next();
                                }
                            }
                        })
                .show();
    }

    private void next() {
        index++;
        showCurrent();
    }

    /** 四档评分的按钮行（遮挡卡揭晓后复用）。 */
    private LinearLayout ratingRow() {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        String[] labels = {getString(R.string.ne_again), getString(R.string.ne_hard),
                getString(R.string.ne_good), getString(R.string.ne_easy)};
        final int[] ratings = {Fsrs.AGAIN, Fsrs.HARD, Fsrs.GOOD, Fsrs.EASY};
        for (int i = 0; i < labels.length; i++) {
            final int rating = ratings[i];
            TextView b = Ui.action(this, labels[i]);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            lp.rightMargin = Ui.dp(this, 6);
            b.setLayoutParams(lp);
            b.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    grade(rating);
                }
            });
            row.addView(b);
        }
        return row;
    }

    private void reveal() {
        if (answered || index >= queue.size()) return;
        answered = true;
        CardInfo c = queue.get(index);
        body.setText(com.notecode.util.CardFace.back(c, notes.read(c.source)));
        actions.removeAllViews();
        String[] labels = {getString(R.string.ne_again), getString(R.string.ne_hard), getString(R.string.ne_good), getString(R.string.ne_easy)};
        final int[] ratings = {Fsrs.AGAIN, Fsrs.HARD, Fsrs.GOOD, Fsrs.EASY};
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        for (int i = 0; i < labels.length; i++) {
            final int rating = ratings[i];
            TextView b = Ui.action(this, labels[i]);
            LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                    0, ViewGroup.LayoutParams.WRAP_CONTENT, 1f);
            lp.rightMargin = Ui.dp(this, 6);
            b.setLayoutParams(lp);
            b.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    grade(rating);
                }
            });
            row.addView(b);
        }
        actions.addView(row);
    }

    private TextView big(String label, View.OnClickListener l) {
        TextView t = Ui.action(this, label);
        t.setTextSize(15);
        t.setPadding(Ui.dp(this, 12), Ui.dp(this, 13), Ui.dp(this, 12), Ui.dp(this, 13));
        t.setLayoutParams(new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
        t.setOnClickListener(l);
        return t;
    }

    private void grade(int rating) {
        CardInfo c = queue.get(index);
        Fsrs.Card fc = toFsrs(c);
        Fsrs.Card next = Fsrs.review(fc, rating, System.currentTimeMillis());
        fromFsrs(c, next);
        store.save(c);
        index++;
        showCurrent();
    }

    private static Fsrs.Card toFsrs(CardInfo c) {
        Fsrs.Card fc = new Fsrs.Card(c.id);
        fc.state = stateToInt(c.state);
        fc.stability = c.stability;
        fc.difficulty = c.difficulty;
        Long due = CardInfo.parseIso(c.due);
        fc.due = due == null ? 0 : due;
        fc.lastReview = fc.due;
        fc.hasLastReview = due != null;
        fc.reps = c.reps;
        fc.lapses = c.lapses;
        return fc;
    }

    private static void fromFsrs(CardInfo c, Fsrs.Card fc) {
        c.state = intToState(fc.state);
        c.stability = fc.stability;
        c.difficulty = fc.difficulty;
        c.due = iso(fc.due);
        c.reps = fc.reps;
        c.lapses = fc.lapses;
    }

    private static String iso(long ms) {
        return new SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS", Locale.US)
                .format(new Date(ms));
    }

    private static int stateToInt(String s) {
        if ("learning".equals(s)) return Fsrs.STATE_LEARNING;
        if ("review".equals(s)) return Fsrs.STATE_REVIEW;
        if ("relearning".equals(s)) return Fsrs.STATE_RELEARNING;
        return Fsrs.STATE_NEW;
    }

    private static String intToState(int v) {
        if (v == Fsrs.STATE_LEARNING) return "learning";
        if (v == Fsrs.STATE_REVIEW) return "review";
        if (v == Fsrs.STATE_RELEARNING) return "relearning";
        return "newCard";
    }

    private static String stateLabel(String s) {
        if ("learning".equals(s)) return "学习中";
        if ("review".equals(s)) return "复习";
        if ("relearning".equals(s)) return "重学";
        return "新卡";
    }

    /** 取正文第一个有内容的块（简化：第一个非空行）。 */
    private static String firstBlock(String text) {
        if (text == null) return "";
        for (String line : text.split("\n")) {
            String t = line.trim();
            if (t.isEmpty() || t.startsWith("#")) continue;
            return t;
        }
        return "";
    }
}
