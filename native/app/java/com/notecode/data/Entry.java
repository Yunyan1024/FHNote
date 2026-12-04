package com.notecode.data;

/** 工作区条目：文件夹或笔记（列表用）。 */
public final class Entry {
    public final String path;
    public final boolean folder;
    public final String title;
    public final String preview;
    public final long modified;

    private Entry(String path, boolean folder, String title, String preview, long modified) {
        this.path = path;
        this.folder = folder;
        this.title = title;
        this.preview = preview;
        this.modified = modified;
    }

    public static Entry folder(String path, String title) {
        return new Entry(path, true, title, "", 0L);
    }

    public static Entry note(String path, String title, String preview, long modified) {
        return new Entry(path, false, title, preview, modified);
    }
}
