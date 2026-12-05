package com.notecode.ui;

import android.app.Activity;
import android.media.MediaPlayer;
import android.os.Bundle;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.MediaController;
import android.widget.TextView;
import android.widget.ScrollView;
import android.widget.Toast;
import android.widget.VideoView;

import com.notecode.app.R;
import com.notecode.data.AttachmentRepo;
import com.notecode.data.Bookmarks;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.util.Texts;

import java.io.File;
import java.util.List;

/** 视频播放：VideoView + 倍速（1x / 1.5x / 2x），本机没有 ExoPlayer 也不引第三方库。 */
public class VideoActivity extends Activity {
    public static final String EXTRA_PATH = "path";

    private VideoView video;
    private float speed = 1f;
    private TextView speedLabel;
    private MediaPlayer mediaPlayer;
    private Bookmarks bookmarks;
    private String rel = "";
    private float restoreSpeed;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        rel = getIntent().getStringExtra(EXTRA_PATH);
        if (rel == null) rel = "";
        bookmarks = new Bookmarks(new FileNoteRepository(WorkspacePaths.root(this)));
        File file = new AttachmentRepo(new FileNoteRepository(
                WorkspacePaths.root(this))).file(rel);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.background(root.getContext()));

        LinearLayout bar = Design.topBar(this, Texts.titleOf(rel));
        speedLabel = Ui.action(this, "1x");
        speedLabel.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                cycleSpeed();
            }
        });
        bar.addView(speedLabel);
        bar.addView(bookmarkButton());
        root.addView(bar, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));

        video = new VideoView(this);
        MediaController controller = new MediaController(this);
        controller.setAnchorView(video);
        video.setMediaController(controller);
        root.addView(video, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);

        if (!file.exists()) {
            Toast.makeText(this, getString(R.string.ne_video_missing, rel),
                    Toast.LENGTH_LONG).show();
            finish();
            return;
        }
        setupBoost();
        video.setVideoPath(file.getAbsolutePath());
        video.setOnPreparedListener(new MediaPlayer.OnPreparedListener() {
            @Override
            public void onPrepared(MediaPlayer mp) {
                mediaPlayer = mp;
                applySpeed(mp);
                video.start();
            }
        });
        video.setOnErrorListener(new MediaPlayer.OnErrorListener() {
            @Override
            public boolean onError(MediaPlayer mp, int what, int extra) {
                Toast.makeText(VideoActivity.this, R.string.ne_video_failed,
                        Toast.LENGTH_LONG).show();
                return true;
            }
        });
    }

    private TextView bookmarkButton() {
        TextView mark = Ui.action(this, "🔖");
        mark.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                bookmarkDialog();
            }
        });
        return mark;
    }

    /** 长按视频 0.6 秒进入 2×，松手恢复（对齐 Flutter F-62）。 */
    private void setupBoost() {
        video.setOnTouchListener(new View.OnTouchListener() {
            private final Runnable boost = new Runnable() {
                @Override
                public void run() {
                    restoreSpeed = speed;
                    speed = 2f;
                    applySpeed(mediaPlayer);
                    Toast.makeText(VideoActivity.this, R.string.ne_bookmark_speed,
                            Toast.LENGTH_SHORT).show();
                }
            };

            @Override
            public boolean onTouch(View v, android.view.MotionEvent e) {
                int action = e.getActionMasked();
                if (action == android.view.MotionEvent.ACTION_DOWN) {
                    v.postDelayed(boost, 600);
                } else if (action == android.view.MotionEvent.ACTION_UP
                        || action == android.view.MotionEvent.ACTION_CANCEL) {
                    v.removeCallbacks(boost);
                    if (speed == 2f && restoreSpeed != 0f) {
                        speed = restoreSpeed;
                        applySpeed(mediaPlayer);
                    }
                }
                return false;
            }
        });
    }

    /** 书签：点一条跳到那个时间点，× 删除；底部按钮在当前位置加一条。 */
    private void bookmarkDialog() {
        final List<com.notecode.util.BookmarkJson.Item> items = bookmarks.forUrl(rel);
        LinearLayout box = new LinearLayout(this);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setPadding(Ui.dp(this, 8), Ui.dp(this, 4), Ui.dp(this, 8), Ui.dp(this, 4));
        ScrollView sv = new ScrollView(this);
        sv.addView(box);
        final android.app.AlertDialog dialog = new android.app.AlertDialog.Builder(this)
                .setTitle(R.string.ne_bookmark)
                .setView(sv)
                .setPositiveButton(R.string.ne_add_bookmark, null)
                .setNegativeButton(R.string.ne_cancel, null)
                .create();
        dialog.show();
        for (int i = 0; i < items.size(); i++) {
            final int index = i;
            final com.notecode.util.BookmarkJson.Item it = items.get(i);
            LinearLayout row = Ui.row(this);
            TextView name = Ui.primary(this);
            name.setText(it.label() + "  " + it.name);
            row.addView(name, Ui.lp(0, ViewGroup.LayoutParams.WRAP_CONTENT, 1));
            TextView del = Ui.action(this, "×");
            del.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    bookmarks.removeAt(rel, index);
                    dialog.dismiss();
                    bookmarkDialog();
                }
            });
            row.addView(del);
            row.setOnClickListener(new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    video.seekTo((int) it.timeMs);
                    dialog.dismiss();
                }
            });
            box.addView(row);
        }
        if (items.isEmpty()) {
            TextView empty = Ui.secondary(this);
            empty.setText(R.string.ne_bookmark_empty);
            box.addView(empty);
        }
        dialog.getButton(android.app.AlertDialog.BUTTON_POSITIVE)
                .setOnClickListener(new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        final long at = video.getCurrentPosition();
                        final android.widget.EditText input = new android.widget.EditText(VideoActivity.this);
                        input.setText("");
                        input.setHint(R.string.ne_bookmark_name);
                        input.setTextColor(Ui.TEXT);
                        input.setHintTextColor(Ui.TEXT3);
                        new android.app.AlertDialog.Builder(VideoActivity.this)
                                .setTitle(R.string.ne_bookmark_name)
                                .setView(input)
                                .setPositiveButton(R.string.ne_ok,
                                        new android.content.DialogInterface.OnClickListener() {
                                            @Override
                                            public void onClick(android.content.DialogInterface d,
                                                    int which) {
                                                String name = input.getText().toString().trim();
                                                if (name.isEmpty()) name = getString(
                                                        R.string.ne_bookmark);
                                                bookmarks.add(rel, at, name);
                                                dialog.dismiss();
                                                bookmarkDialog();
                                            }
                                        })
                                .setNegativeButton(R.string.ne_cancel, null)
                                .show();
                    }
                });
    }

    /** 1x → 1.5x → 2x → 1x 循环。 */
    private void cycleSpeed() {
        speed = speed == 1f ? 1.5f : (speed == 1.5f ? 2f : 1f);
        speedLabel.setText(speed == 1f ? "1x" : (speed == 1.5f ? "1.5x" : "2x"));
        // 已经播起来的话立刻换速；还没准备好就在 onPrepared 里生效
        applySpeed(mediaPlayer);
    }

    private void applySpeed(MediaPlayer mp) {
        if (mp == null) return;
        try {
            if (android.os.Build.VERSION.SDK_INT >= 23) {
                android.media.PlaybackParams params = mp.getPlaybackParams();
                params.setSpeed(speed);
                mp.setPlaybackParams(params);
            }
        } catch (Throwable ignored) {
        }
    }

    @Override
    protected void onPause() {
        super.onPause();
        try {
            video.pause();
        } catch (Throwable ignored) {
        }
    }
}
