package com.notecode.data;

/** 工作区条目：文件夹 / 笔记 / 表格 / 导图（列表用）。 */
public final class Entry {
    public static final String KIND_FOLDER = "folder";
    public static final String KIND_NOTE = "note";
    public static final String KIND_DB = "database";
    public static final String KIND_MAP = "mindmap";

    public final String path;
    public final boolean folder;
    public final String kind;
    public final String title;
    public final String preview;
    public final long modified;

    private Entry(String path, boolean folder, String kind, String title, String preview,
            long modified) {
        this.path = path;
        this.folder = folder;
        this.kind = kind;
        this.title = title;
        this.preview = preview;
        this.modified = modified;
    }

    public static Entry folder(String path, String title) {
        return new Entry(path, true, KIND_FOLDER, title, "", 0L);
    }

    public static Entry note(String path, String title, String preview, long modified) {
        return new Entry(path, false, KIND_NOTE, title, preview, modified);
    }

    public static Entry database(String path, String title, long modified) {
        return new Entry(path, false, KIND_DB, title, "", modified);
    }

    public static Entry mindmap(String path, String title, long modified) {
        return new Entry(path, false, KIND_MAP, title, "", modified);
    }

    /** 搜索结果行：按路径判断类型，预览换成命中片段。 */
    public static Entry hit(String path, String title, String snippet, long modified) {
        return new Entry(path, false, kindOf(path), title, snippet, modified);
    }

    /** 按路径判断类型：表格/导图看所在目录，其余算笔记。 */
    public static String kindOf(String path) {
        if (path.startsWith("Databases/")) return KIND_DB;
        if (path.startsWith("Mindmaps/")) return KIND_MAP;
        return KIND_NOTE;
    }

    public boolean isDatabase() {
        return KIND_DB.equals(kind);
    }

    public boolean isMindmap() {
        return KIND_MAP.equals(kind);
    }
}
