package com.notecode.data;

import com.notecode.util.BookmarkJson;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** 视频书签（`.notecode/bookmarks.json`，与 Flutter 版共用同一个文件）。 */
public final class Bookmarks {
    private static final String FILE = ".notecode/bookmarks.json";

    private final NoteRepository notes;
    private final Map<String, List<BookmarkJson.Item>> byUrl =
            new LinkedHashMap<String, List<BookmarkJson.Item>>();

    public Bookmarks(NoteRepository notes) {
        this.notes = notes;
        byUrl.putAll(BookmarkJson.parse(notes.read(FILE)));
    }

    public List<BookmarkJson.Item> forUrl(String url) {
        List<BookmarkJson.Item> list = byUrl.get(url);
        return list == null ? new ArrayList<BookmarkJson.Item>() : list;
    }

    public void add(String url, long timeMs, String name) {
        byUrl.put(url, BookmarkJson.add(forUrl(url), new BookmarkJson.Item(timeMs, name)));
        persist();
    }

    public void removeAt(String url, int index) {
        byUrl.put(url, BookmarkJson.removeAt(forUrl(url), index));
        persist();
    }

    public void rename(String url, int index, String name) {
        byUrl.put(url, BookmarkJson.rename(forUrl(url), index, name));
        persist();
    }

    private void persist() {
        notes.write(FILE, BookmarkJson.toJson(byUrl));
    }
}
