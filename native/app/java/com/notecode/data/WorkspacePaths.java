package com.notecode.data;

import android.content.Context;

import java.io.File;

/** 笔记目录：默认 /sdcard/FHNote（专门的笔记文件夹），可在设置里改（存 SharedPreferences）。 */
public final class WorkspacePaths {
    public static final String PREFS = "notecode";
    public static final String KEY_ROOT = "root";
    public static final String DEFAULT_ROOT = "/sdcard/FHNote";
    /** 旧版默认目录：升级后自动改用新的笔记目录。 */
    private static final String LEGACY_ROOT = "/sdcard/NoteCode";

    private WorkspacePaths() {}

    public static String rootString(Context c) {
        String saved = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(KEY_ROOT, null);
        if (saved != null && !saved.trim().isEmpty()) {
            String value = saved.trim();
            if (LEGACY_ROOT.equals(value)) return DEFAULT_ROOT;
            return value;
        }
        return DEFAULT_ROOT;
    }

    public static File root(Context c) {
        File dir = new File(rootString(c));
        if (!dir.exists()) dir.mkdirs();
        return dir;
    }

    public static void saveRoot(Context c, String path) {
        c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString(KEY_ROOT, path.trim()).apply();
    }
}
