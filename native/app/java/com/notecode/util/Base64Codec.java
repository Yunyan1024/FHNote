package com.notecode.util;

/** 极简 Base64（不用 android.util.Base64，也不依赖 API 26 的 java.util.Base64；纯 JDK 可测）。 */
public final class Base64Codec {
    private static final char[] TABLE =
            "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/".toCharArray();

    private Base64Codec() {}

    public static String encode(byte[] data) {
        if (data == null) return "";
        StringBuilder sb = new StringBuilder((data.length + 2) / 3 * 4);
        int i = 0;
        while (i + 2 < data.length) {
            int n = ((data[i] & 0xff) << 16) | ((data[i + 1] & 0xff) << 8) | (data[i + 2] & 0xff);
            sb.append(TABLE[(n >> 18) & 63]).append(TABLE[(n >> 12) & 63])
                    .append(TABLE[(n >> 6) & 63]).append(TABLE[n & 63]);
            i += 3;
        }
        int rest = data.length - i;
        if (rest == 1) {
            int n = (data[i] & 0xff) << 16;
            sb.append(TABLE[(n >> 18) & 63]).append(TABLE[(n >> 12) & 63]).append("==");
        } else if (rest == 2) {
            int n = ((data[i] & 0xff) << 16) | ((data[i + 1] & 0xff) << 8);
            sb.append(TABLE[(n >> 18) & 63]).append(TABLE[(n >> 12) & 63])
                    .append(TABLE[(n >> 6) & 63]).append('=');
        }
        return sb.toString();
    }
}
