package com.notecode.data;

import com.notecode.util.OssSign;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.Date;

/**
 * 阿里云 OSS 备份（F-73，零第三方库）：PUT 上传 / GET 下载。
 * 用 V1 签名（{@link OssSign}），Content-Type 固定 application/zip。
 */
public final class OssBackup {

    /** 一份 OSS 配置（存在 SharedPreferences 里，AK/SK 明文 —— 只在本机用）。 */
    public static final class Config {
        public String endpoint = "";
        public String bucket = "";
        public String ak = "";
        public String sk = "";
        public String prefix = "notecode-backup";
        public boolean includeAttachments;

        public boolean isComplete() {
            return !endpoint.isEmpty() && !bucket.isEmpty() && !ak.isEmpty() && !sk.isEmpty();
        }

        public String host() {
            String ep = endpoint.trim();
            if (ep.startsWith("https://")) ep = ep.substring(8);
            if (ep.startsWith("http://")) ep = ep.substring(7);
        if (ep.endsWith("/")) ep = ep.substring(0, ep.length() - 1);
            return bucket + "." + ep;
        }
    }

    private OssBackup() {}

    /** 上传一段字节到 [key]。 */
    public static void upload(Config c, String key, byte[] data) throws IOException {
        String date = OssSign.dateRfc1123(new Date().getTime());
        String md5 = OssSign.contentMd5(data);
        HttpURLConnection conn = open("PUT", c, key, date, md5);
        conn.setRequestProperty("Content-Length", String.valueOf(data.length));
        conn.setDoOutput(true);
        OutputStream os = conn.getOutputStream();
        try {
            os.write(data);
        } finally {
            os.close();
        }
        int code = conn.getResponseCode();
        if (code < 200 || code >= 300) {
            throw new IOException("上传失败 HTTP " + code + "：" + readBody(conn));
        }
        conn.disconnect();
    }

    /** 下载 [key] 的字节。 */
    public static byte[] download(Config c, String key) throws IOException {
        String date = OssSign.dateRfc1123(new Date().getTime());
        HttpURLConnection conn = open("GET", c, key, date, "");
        int code = conn.getResponseCode();
        if (code < 200 || code >= 300) {
            throw new IOException("下载失败 HTTP " + code + "：" + readBody(conn));
        }
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        InputStream in = conn.getInputStream();
        try {
            byte[] buf = new byte[8192];
            int n;
            while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
        } finally {
            in.close();
        }
        conn.disconnect();
        return out.toByteArray();
    }

    private static HttpURLConnection open(String verb, Config c, String key, String date,
            String md5) throws IOException {
        URL url = new URL("https://" + c.host() + "/" + key);
        HttpURLConnection conn = (HttpURLConnection) url.openConnection();
        conn.setRequestMethod(verb);
        conn.setConnectTimeout(15000);
        conn.setReadTimeout(60000);
        conn.setRequestProperty("Date", date);
        if (!md5.isEmpty()) conn.setRequestProperty("Content-MD5", md5);
        conn.setRequestProperty("Content-Type", "application/zip");
        conn.setRequestProperty("Authorization",
                OssSign.authorization(c.ak, c.sk, verb, md5, "application/zip", date,
                        c.bucket, key));
        return conn;
    }

    private static String readBody(HttpURLConnection conn) {
        try {
            InputStream in = conn.getErrorStream();
            if (in == null) return "";
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buf = new byte[2048];
            int n;
            while ((n = in.read(buf)) > 0) out.write(buf, 0, n);
            in.close();
            return new String(out.toByteArray(), "UTF-8");
        } catch (Exception e) {
            return "";
        }
    }
}
