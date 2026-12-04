package com.notecode.ui;

import android.app.Activity;
import android.media.MediaPlayer;
import android.os.Bundle;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.MediaController;
import android.widget.TextView;
import android.widget.Toast;
import android.widget.VideoView;

import com.notecode.app.R;
import com.notecode.data.AttachmentRepo;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.WorkspacePaths;
import com.notecode.util.Texts;

import java.io.File;

/** 视频播放：VideoView + 倍速（1x / 1.5x / 2x），本机没有 ExoPlayer 也不引第三方库。 */
public class VideoActivity extends Activity {
    public static final String EXTRA_PATH = "path";

    private VideoView video;
    private float speed = 1f;
    private TextView speedLabel;
    private MediaPlayer mediaPlayer;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        String rel = getIntent().getStringExtra(EXTRA_PATH);
        if (rel == null) rel = "";
        File file = new AttachmentRepo(new FileNoteRepository(
                WorkspacePaths.root(this))).file(rel);

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Ui.BG);

        LinearLayout bar = Design.topBar(this, Texts.titleOf(rel));
        speedLabel = Ui.action(this, "1x");
        speedLabel.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                cycleSpeed();
            }
        });
        bar.addView(speedLabel);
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
