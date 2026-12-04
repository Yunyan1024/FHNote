package com.notecode.data;

/** 工作区里的一条笔记（相对路径 + 显示用信息）。 */
public final class NoteRef {
    public final String path;
    public final String title;
    public final String preview;
    public final long modified;

    public NoteRef(String path, String title, String preview, long modified) {
        this.path = path;
        this.title = title;
        this.preview = preview;
        this.modified = modified;
    }
}
