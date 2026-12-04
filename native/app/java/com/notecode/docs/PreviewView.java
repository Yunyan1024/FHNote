package com.notecode.docs;

import android.content.Context;
import android.graphics.Typeface;
import android.text.Spannable;
import android.text.SpannableString;
import android.text.style.StyleSpan;
import android.text.style.TypefaceSpan;
import android.view.Gravity;
import android.view.View;
import android.widget.LinearLayout;
import android.widget.TextView;

import com.notecode.ui.ImageLoader;
import com.notecode.ui.Ui;
import com.notecode.util.Markdown;

import java.io.File;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** 预览：把 Markdown 块渲染成纵向 TextView 列表（真机可滚动）。 */
public class PreviewView extends LinearLayout {
    private final File root;
    private com.notecode.data.MediaIndex mediaIndex;
    private String inspectUrl;
    private static final Pattern BOLD = Pattern.compile("\\*\\*(.+?)\\*\\*");
    private static final Pattern CODE = Pattern.compile("`([^`]+)`");

    public PreviewView(Context c, File root) {
        super(c);
        this.root = root;
        setOrientation(VERTICAL);
        setBackgroundColor(Ui.BG);
        setPadding(Ui.dp(c, 16), Ui.dp(c, 8), Ui.dp(c, 16), Ui.dp(c, 40));
    }

    public void setMediaIndex(com.notecode.data.MediaIndex index) {
        this.mediaIndex = index;
    }

    public void render(String markdown) {
        cached = markdown == null ? "" : markdown;
        removeAllViews();
        List<Markdown.Block> blocks = Markdown.parse(markdown);
        if (blocks.isEmpty()) {
            addView(hint(getContext().getString(com.notecode.app.R.string.ne_empty_note_hint)));
            return;
        }
        for (Markdown.Block b : blocks) {
            addView(blockView(b));
        }
    }

    private TextView hint(String text) {
        TextView t = new TextView(getContext());
        t.setText(text);
        t.setTextSize(13);
        t.setTextColor(Ui.TEXT3);
        return t;
    }

    private View blockView(Markdown.Block b) {
        switch (b.kind) {
            case HEADING: {
                TextView t = styled(b.text, b.level <= 1 ? 21 : (b.level == 2 ? 17 : 15),
                        b.level <= 2 ? Ui.TEXT : Ui.TEXT2, true);
                t.setPadding(0, Ui.dp(getContext(), b.level <= 2 ? 18 : 12), 0,
                        Ui.dp(getContext(), 8));
                return t;
            }
            case CODE: {
                TextView t = new TextView(getContext());
                t.setText(b.text);
                t.setTypeface(Typeface.MONOSPACE);
                t.setTextSize(12.5f);
                t.setTextColor(Ui.TEXT2);
                t.setBackground(Ui.round(getContext(), Ui.ELEV, 6));
                t.setPadding(Ui.dp(getContext(), 10), Ui.dp(getContext(), 8),
                        Ui.dp(getContext(), 10), Ui.dp(getContext(), 8));
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        LinearLayout.LayoutParams.MATCH_PARENT,
                        LinearLayout.LayoutParams.WRAP_CONTENT);
                lp.bottomMargin = Ui.dp(getContext(), 12);
                t.setLayoutParams(lp);
                t.setHorizontallyScrolling(true);
                return t;
            }
            case HR: {
                View v = new View(getContext());
                v.setBackgroundColor(Ui.BORDER);
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                        LinearLayout.LayoutParams.MATCH_PARENT, 1);
                lp.topMargin = Ui.dp(getContext(), 14);
                lp.bottomMargin = Ui.dp(getContext(), 14);
                v.setLayoutParams(lp);
                return v;
            }
            case QUOTE: {
                TextView t = styled("▏ " + b.text, 13.5f, Ui.TEXT2, false);
                t.setPadding(0, Ui.dp(getContext(), 4), 0, Ui.dp(getContext(), 8));
                return t;
            }
            case TODO: {
                TextView t = styled((b.checked ? "☑ " : "☐ ") + b.text, 15, Ui.TEXT, false);
                t.setPadding(0, 0, 0, Ui.dp(getContext(), 5));
                return t;
            }
            case LIST: {
                TextView t = styled("• " + b.text, 15, Ui.TEXT, false);
                t.setPadding(0, 0, 0, Ui.dp(getContext(), 5));
                return t;
            }
            case MEDIA:
                return mediaBlock(b);
            default: {
                TextView t = styled(b.text, 15, Ui.TEXT, false);
                t.setPadding(0, 0, 0, Ui.dp(getContext(), 10));
                return t;
            }
        }
    }

    /** 媒体块：图片能读到就真的画出来，读不到给占位（不假装有图）。 */
    private View mediaBlock(Markdown.Block b) {
        LinearLayout box = new LinearLayout(getContext());
        box.setOrientation(VERTICAL);
        box.setBackground(Ui.round(getContext(), Ui.ELEV, 6));
        box.setPadding(Ui.dp(getContext(), 10), Ui.dp(getContext(), 10),
                Ui.dp(getContext(), 10), Ui.dp(getContext(), 10));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = Ui.dp(getContext(), 10);
        box.setLayoutParams(lp);

        TextView label = new TextView(getContext());
        label.setText((b.video ? "🎬 " : "🖼 ") + b.url);
        label.setTextSize(12f);
        label.setTextColor(Ui.ACCENT2);
        box.addView(label);

        File file = new File(root, b.url);
        if (b.video) {
            box.setOnClickListener(new OnClickListener() {
                @Override
                public void onClick(View v) {
                    android.content.Intent i = new android.content.Intent(getContext(),
                            com.notecode.ui.VideoActivity.class);
                    i.putExtra(com.notecode.ui.VideoActivity.EXTRA_PATH, b.url);
                    getContext().startActivity(i);
                }
            });
            TextView play = new TextView(getContext());
            play.setText(getContext().getString(com.notecode.app.R.string.ne_video_play));
            play.setTextSize(12.5f);
            play.setTextColor(Ui.ACCENT2);
            box.addView(play);
            return box;
        }
        if (!file.exists()) return box;

        android.widget.ImageView iv = new android.widget.ImageView(getContext());
        iv.setAdjustViewBounds(true);
        iv.setVisibility(android.view.View.GONE);
        double ratio = mediaIndex == null ? 1.0 : mediaIndex.widthOf(b.url);
        int w = (int) (getResources().getDisplayMetrics().widthPixels * ratio
                - Ui.dp(getContext(), 70) * ratio);
        box.addView(iv, new LinearLayout.LayoutParams(
                Math.max(Ui.dp(getContext(), 80), w), LinearLayout.LayoutParams.WRAP_CONTENT));
        box.setOnLongClickListener(new OnLongClickListener() {
            @Override
            public boolean onLongClick(android.view.View v) {
                pickWidth(b.url);
                return true;
            }
        });
        int maxPx = getResources().getDisplayMetrics().widthPixels - Ui.dp(getContext(), 60);
        ImageLoader.load(iv, file, maxPx);
        return box;
    }

    /** 长按图片：选宽度比例，存进 .notecode/media.json（F-14 的宽度侧车）。 */
    private void pickWidth(final String url) {
        if (mediaIndex == null) return;
        final String[] labels = {getContext().getString(com.notecode.app.R.string.ne_width_25),
                getContext().getString(com.notecode.app.R.string.ne_width_50),
                getContext().getString(com.notecode.app.R.string.ne_width_75),
                getContext().getString(com.notecode.app.R.string.ne_width_100)};
        final double[] ratios = {0.25, 0.5, 0.75, 1.0};
        new android.app.AlertDialog.Builder(getContext())
                .setTitle(getContext().getString(com.notecode.app.R.string.ne_width_title))
                .setItems(labels, new android.content.DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(android.content.DialogInterface d, int which) {
                        mediaIndex.setWidth(url, ratios[which]);
                        inspectUrl = url;
                        render(currentMarkdown());
                    }
                })
                .show();
    }

    private String cached = "";

    private String currentMarkdown() {
        return cached;
    }

    private TextView styled(String text, float size, int color, boolean bold) {
        TextView t = new TextView(getContext());
        t.setTextSize(size);
        t.setTextColor(color);
        t.setLineSpacing(Ui.dp(getContext(), 3), 1f);
        if (bold) t.setTypeface(Typeface.DEFAULT_BOLD);
        t.setText(inlineSpan(text, bold));
        return t;
    }

    /** 行内 `**粗体**` 与 `` `代码` ``（先粗体后代码，简单够用）。 */
    private Spannable inlineSpan(String text, boolean boldBase) {
        SpannableString s = new SpannableString(text);
        Matcher m = BOLD.matcher(text);
        while (m.find()) {
            s.setSpan(new StyleSpan(Typeface.BOLD), m.start(), m.end(),
                    Spannable.SPAN_EXCLUSIVE_EXCLUSIVE);
        }
        Matcher c = CODE.matcher(text);
        while (c.find()) {
            s.setSpan(new TypefaceSpan("monospace"), c.start(), c.end(),
                    Spannable.SPAN_EXCLUSIVE_EXCLUSIVE);
        }
        if (boldBase) {
            s.setSpan(new StyleSpan(Typeface.BOLD), 0, s.length(),
                    Spannable.SPAN_EXCLUSIVE_EXCLUSIVE);
        }
        return s;
    }
}
