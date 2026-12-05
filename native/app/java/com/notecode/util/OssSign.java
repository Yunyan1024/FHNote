package com.notecode.util;

import java.io.UnsupportedEncodingException;
import java.security.MessageDigest;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import java.util.TimeZone;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

/**
 * 阿里云 OSS 的 V1 签名（纯 JDK，零第三方库）：
 * StringToSign = VERB\nContent-MD5\nContent-Type\nDate\nCanonicalizedResource，
 * 再用 SecretKey 做 HMAC-SHA1 并 Base64。CanonicalizedResource = /bucket/key。
 */
public final class OssSign {
    private OssSign() {}

    /** 要签的字符串（不含自定义头；我们不用 x-oss-* 头）。 */
    public static String stringToSign(String verb, String contentMd5, String contentType,
            String date, String bucket, String key) {
        return verb + "\n" + nullToEmpty(contentMd5) + "\n" + nullToEmpty(contentType)
                + "\n" + nullToEmpty(date) + "\n" + canonicalResource(bucket, key);
    }

    /** `/bucket/key`（key 不以 / 开头也会补上）。 */
    public static String canonicalResource(String bucket, String key) {
        String k = key == null ? "" : key;
        if (!k.startsWith("/")) k = "/" + k;
        return "/" + (bucket == null ? "" : bucket) + k;
    }

    /** `OSS AccessKeyId:Base64(HMAC-SHA1(SecretKey, StringToSign))`。 */
    public static String authorization(String accessKeyId, String secretKey, String verb,
            String contentMd5, String contentType, String date, String bucket, String key) {
        String sts = stringToSign(verb, contentMd5, contentType, date, bucket, key);
        return "OSS " + accessKeyId + ":" + hmacSha1Base64(secretKey, sts);
    }

    public static String hmacSha1Base64(String secretKey, String text) {
        try {
            Mac mac = Mac.getInstance("HmacSHA1");
            mac.init(new SecretKeySpec(utf8(secretKey), "HmacSHA1"));
            return base64(mac.doFinal(utf8(text)));
        } catch (Exception e) {
            return "";
        }
    }

    /** Content-MD5 头：先 MD5 再 Base64。 */
    public static String contentMd5(byte[] data) {
        try {
            MessageDigest md = MessageDigest.getInstance("MD5");
            return base64(md.digest(data));
        } catch (Exception e) {
            return "";
        }
    }

    /** OSS 要求的 Date：`Thu, 05 Dec 2026 09:00:00 GMT`。 */
    public static String dateRfc1123(long millis) {
        SimpleDateFormat f = new SimpleDateFormat("EEE, dd MMM yyyy HH:mm:ss 'GMT'", Locale.US);
        f.setTimeZone(TimeZone.getTimeZone("GMT"));
        return f.format(new Date(millis));
    }

    static String base64(byte[] bytes) {
        return Base64Codec.encode(bytes);
    }

    private static byte[] utf8(String s) throws UnsupportedEncodingException {
        return (s == null ? "" : s).getBytes("UTF-8");
    }

    private static String nullToEmpty(String s) {
        return s == null ? "" : s;
    }
}
