package com.notecode.data;

import android.content.Context;

import java.io.File;

/** 工作区位置：默认 /sdcard/NoteCode，可在设置里改（存 SharedPreferences）。 */
public final class WorkspacePaths {
    public static final String PREFS = "notecode";
    public static final String KEY_ROOT = "root";
    public static final String DEFAULT_ROOT = "/sdcard/NoteCode";

    private WorkspacePaths() {}

    public static String rootString(Context c) {
        String saved = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .getString(KEY_ROOT, null);
        if (saved != null && !saved.trim().isEmpty()) return saved.trim();
        return DEFAULT_ROOT;
    }

    public static File root(Context c) {
        return new File(rootString(c));
    }

    public static void saveRoot(Context c, String path) {
        c.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString(KEY_ROOT, path.trim()).apply();
    }
}
