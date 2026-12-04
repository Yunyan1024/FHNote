package com.notecode.util;

/** 媒体类型判定（纯逻辑）：按扩展名区分图片 / 视频 / 其他。 */
public final class MediaKind {
    private MediaKind() {}

    private static final String[] VIDEO = {".mp4", ".mov", ".m4v", ".webm", ".mkv", ".3gp"};
    private static final String[] IMAGE = {".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp"};

    public static boolean isVideo(String url) {
        String lower = url == null ? "" : url.toLowerCase(java.util.Locale.US);
        for (String ext : VIDEO) {
            if (lower.endsWith(ext)) return true;
        }
        return false;
    }

    public static boolean isImage(String url) {
        String lower = url == null ? "" : url.toLowerCase(java.util.Locale.US);
        for (String ext : IMAGE) {
            if (lower.endsWith(ext)) return true;
        }
        return false;
    }

    /** 媒体类型标签（列表 / 预览用）。 */
    public static String label(String url) {
        if (isVideo(url)) return "video";
        if (isImage(url)) return "image";
        return "file";
    }
}
