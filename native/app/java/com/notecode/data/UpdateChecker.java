package com.notecode.data;

import org.json.JSONObject;

import java.io.BufferedReader;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.Charset;

/** 检查更新：读 GitHub releases/latest（在子线程调用）。 */
public final class UpdateChecker {
    private static final String API =
            "https://api.github.com/repos/Yunyan1024/NoteCode/releases/latest";
    public static final String DOWNLOAD_PAGE =
            "https://github.com/Yunyan1024/NoteCode/releases/latest";

    /** 远端版本信息。 */
    public static final class Release {
        public final String tag;
        public final String apkUrl;

        public Release(String tag, String apkUrl) {
            this.tag = tag;
            this.apkUrl = apkUrl;
        }
    }

    private UpdateChecker() {}

    public static Release fetch() {
        HttpURLConnection conn = null;
        try {
            URL url = new URL(API);
            conn = (HttpURLConnection) url.openConnection();
            conn.setConnectTimeout(8000);
            conn.setReadTimeout(8000);
            conn.setRequestProperty("Accept", "application/vnd.github+json");
            conn.setRequestProperty("User-Agent", "NoteCode-Native");
            if (conn.getResponseCode() != 200) return null;
            BufferedReader reader = new BufferedReader(new InputStreamReader(
                    conn.getInputStream(), Charset.forName("UTF-8")));
            StringBuilder sb = new StringBuilder();
            String line;
            while ((line = reader.readLine()) != null) sb.append(line);
            reader.close();
            JSONObject json = new JSONObject(sb.toString());
            String tag = json.optString("tag_name", "");
            String apk = "";
            org.json.JSONArray assets = json.optJSONArray("assets");
            if (assets != null) {
                for (int i = 0; i < assets.length(); i++) {
                    JSONObject a = assets.optJSONObject(i);
                    if (a == null) continue;
                    if (a.optString("name", "").endsWith(".apk")) {
                        apk = a.optString("browser_download_url", "");
                        break;
                    }
                }
            }
            return new Release(tag, apk);
        } catch (Exception e) {
            return null;
        } finally {
            if (conn != null) conn.disconnect();
        }
    }
}
