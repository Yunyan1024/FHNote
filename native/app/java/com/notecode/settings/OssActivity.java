package com.notecode.settings;

import android.app.Activity;
import android.os.Bundle;
import android.view.View;
import android.view.ViewGroup;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import com.notecode.app.R;
import com.notecode.data.FileNoteRepository;
import com.notecode.data.OssBackup;
import com.notecode.data.WorkspacePaths;
import com.notecode.ui.Design;
import com.notecode.ui.Ui;
import com.notecode.util.BackupPlan;
import com.notecode.util.Zipper;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** 阿里云 OSS 备份（F-73）：填参数 → 立即备份 / 从云端恢复。 */
public class OssActivity extends Activity {
    static final String K_ENDPOINT = "oss_endpoint";
    static final String K_BUCKET = "oss_bucket";
    static final String K_AK = "oss_ak";
    static final String K_SK = "oss_sk";
    static final String K_PREFIX = "oss_prefix";
    static final String K_ATTACH = "oss_include_attachments";
    static final String K_LAST = "oss_last_key";

    private FileNoteRepository repo;
    private EditText endpoint;
    private EditText bucket;
    private EditText ak;
    private EditText sk;
    private EditText prefix;
    private CheckBox attach;
    private TextView status;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        Ui.apply(this);
        getWindow().setBackgroundDrawable(
                new android.graphics.drawable.ColorDrawable(Ui.BG));
        repo = new FileNoteRepository(WorkspacePaths.root(this));

        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackground(Ui.background(root.getContext()));
        root.addView(Design.topBar(this, getString(R.string.ne_oss)),
                Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT,
                        ViewGroup.LayoutParams.WRAP_CONTENT));

        ScrollView sv = new ScrollView(this);
        LinearLayout list = new LinearLayout(this);
        list.setOrientation(LinearLayout.VERTICAL);
        list.setPadding(Ui.dp(this, 16), Ui.dp(this, 12), Ui.dp(this, 16), Ui.dp(this, 32));

        endpoint = field(list, R.string.ne_oss_endpoint, K_ENDPOINT, false);
        bucket = field(list, R.string.ne_oss_bucket, K_BUCKET, false);
        ak = field(list, R.string.ne_oss_ak, K_AK, false);
        sk = field(list, R.string.ne_oss_sk, K_SK, true);
        prefix = field(list, R.string.ne_oss_prefix, K_PREFIX, false);
        attach = new CheckBox(this);
        attach.setText(R.string.ne_oss_include_attachments);
        attach.setTextColor(Ui.TEXT2);
        attach.setChecked(prefs().getBoolean(K_ATTACH, false));
        list.addView(attach);

        status = Ui.secondary(this);
        status.setText(R.string.ne_oss_tip);
        status.setPadding(0, Ui.dp(this, 10), 0, Ui.dp(this, 10));
        list.addView(status);

        list.addView(button(R.string.ne_oss_save, false, new Runnable() {
            @Override
            public void run() {
                saveConfig();
                toast(R.string.ne_oss_saved);
            }
        }));
        list.addView(button(R.string.ne_oss_backup, true, new Runnable() {
            @Override
            public void run() {
                doBackup();
            }
        }));
        list.addView(button(R.string.ne_oss_restore, false, new Runnable() {
            @Override
            public void run() {
                doRestore();
            }
        }));

        sv.addView(list);
        root.addView(sv, Ui.lp(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1));
        setContentView(root);
    }

    private android.content.SharedPreferences prefs() {
        return getSharedPreferences(WorkspacePaths.PREFS, MODE_PRIVATE);
    }

    private EditText field(LinearLayout list, int labelRes, String key, boolean secret) {
        TextView label = Ui.secondary(this);
        label.setText(labelRes);
        label.setPadding(0, Ui.dp(this, 8), 0, Ui.dp(this, 4));
        list.addView(label);
        EditText e = new EditText(this);
        e.setText(prefs().getString(key, ""));
        e.setTextColor(Ui.TEXT);
        e.setTextSize(14);
        e.setSingleLine(true);
        e.setHint(labelRes);
        e.setHintTextColor(Ui.TEXT3);
        e.setBackground(Ui.roundBorder(this, Ui.ELEV, 14));
        e.setPadding(Ui.dp(this, 10), Ui.dp(this, 8), Ui.dp(this, 10), Ui.dp(this, 8));
        if (secret) {
            e.setInputType(android.text.InputType.TYPE_CLASS_TEXT
                    | android.text.InputType.TYPE_TEXT_VARIATION_PASSWORD);
        }
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.bottomMargin = Ui.dp(this, 6);
        e.setLayoutParams(lp);
        list.addView(e);
        return e;
    }

    private TextView button(int textRes, boolean primary, final Runnable action) {
        TextView t = new TextView(this);
        t.setText(textRes);
        t.setTextSize(15);
        t.setGravity(android.view.Gravity.CENTER);
        t.setTextColor(primary ? Ui.ACCENT2 : Ui.TEXT);
        t.setBackground(Ui.roundBorder(this, primary ? Ui.ELEV : Ui.BG, 14));
        t.setPadding(0, Ui.dp(this, 12), 0, Ui.dp(this, 12));
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = Ui.dp(this, 8);
        t.setLayoutParams(lp);
        t.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                action.run();
            }
        });
        return t;
    }

    private OssBackup.Config readConfig() {
        OssBackup.Config c = new OssBackup.Config();
        c.endpoint = endpoint.getText().toString().trim();
        c.bucket = bucket.getText().toString().trim();
        c.ak = ak.getText().toString().trim();
        c.sk = sk.getText().toString().trim();
        c.prefix = prefix.getText().toString().trim();
        c.includeAttachments = attach.isChecked();
        return c;
    }

    private void saveConfig() {
        OssBackup.Config c = readConfig();
        prefs().edit()
                .putString(K_ENDPOINT, c.endpoint)
                .putString(K_BUCKET, c.bucket)
                .putString(K_AK, c.ak)
                .putString(K_SK, c.sk)
                .putString(K_PREFIX, c.prefix)
                .putBoolean(K_ATTACH, c.includeAttachments)
                .apply();
    }

    /** 打包（笔记 + 元数据，附件按开关）→ 上传。 */
    private void doBackup() {
        final OssBackup.Config c = readConfig();
        saveConfig();
        if (!c.isComplete()) {
            toast(R.string.ne_oss_need_config);
            return;
        }
        status.setText(R.string.ne_oss_working);
        new Thread(new Runnable() {
            @Override
            public void run() {
                String message;
                try {
                    Map<String, byte[]> files = collect(c.includeAttachments);
                    byte[] zip = Zipper.zip(files);
                    String key = Zipper.objectKey(c.prefix, System.currentTimeMillis());
                    OssBackup.upload(c, key, zip);
                    prefs().edit().putString(K_LAST, key).apply();
                    message = getString(R.string.ne_oss_backup_done, files.size(), zip.length / 1024)
                            + "\n" + key;
                } catch (Exception e) {
                    message = getString(R.string.ne_oss_failed, String.valueOf(e.getMessage()));
                }
                final String text = message;
                runOnUiThread(new Runnable() {
                    @Override
                    public void run() {
                        status.setText(text);
                    }
                });
            }
        }).start();
    }

    private Map<String, byte[]> collect(boolean includeAttachments) {
        List<String> all = repo.allPaths();
        List<String> picked = BackupPlan.pick(all, includeAttachments);
        Map<String, byte[]> files = new LinkedHashMap<String, byte[]>();
        for (String rel : picked) {
            byte[] bytes = repo.readBytes(rel);
            if (bytes.length > 0) files.put(rel, bytes);
        }
        return files;
    }

    /** 下载上次备份 → 覆盖写回工作区。 */
    private void doRestore() {
        final OssBackup.Config c = readConfig();
        final String key = prefs().getString(K_LAST, "");
        if (!c.isComplete()) {
            toast(R.string.ne_oss_need_config);
            return;
        }
        if (key.isEmpty()) {
            toast(R.string.ne_oss_no_backup);
            return;
        }
        status.setText(R.string.ne_oss_working);
        new Thread(new Runnable() {
            @Override
            public void run() {
                String message;
                try {
                    byte[] zip = OssBackup.download(c, key);
                    Map<String, byte[]> files = Zipper.unzip(zip);
                    for (Map.Entry<String, byte[]> e : files.entrySet()) {
                        repo.writeBytes(e.getKey(), e.getValue());
                    }
                    message = getString(R.string.ne_oss_restore_done, files.size());
                } catch (Exception e) {
                    message = getString(R.string.ne_oss_failed, String.valueOf(e.getMessage()));
                }
                final String text = message;
                runOnUiThread(new Runnable() {
                    @Override
                    public void run() {
                        status.setText(text);
                    }
                });
            }
        }).start();
    }

    private void toast(int res) {
        Toast.makeText(this, res, Toast.LENGTH_SHORT).show();
    }
}
