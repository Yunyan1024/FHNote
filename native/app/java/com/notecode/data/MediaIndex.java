package com.notecode.data;

import java.io.File;
import java.util.LinkedHashMap;
import java.util.Map;

/** 媒体排版侧车 `.notecode/media.json`（与 Flutter 版同一份）：图片宽度比例 + Live 配对。 */
public final class MediaIndex {
    private static final String FILE = ".notecode/media.json";
    private final NoteRepository notes;
    private final Map<String, Double> widths = new LinkedHashMap<String, Double>();
    private final Map<String, String> live = new LinkedHashMap<String, String>();

    public MediaIndex(NoteRepository notes) {
        this.notes = notes;
        load();
    }

    private void load() {
        String text = notes.read(FILE);
        if (text == null || text.trim().isEmpty()) return;
        widths.putAll(com.notecode.util.MediaJson.parseWidths(text));
        live.putAll(com.notecode.util.MediaJson.parseLive(text));
    }

    /** 这张图配对的实况视频（没有返回 null）。 */
    public String liveVideoOf(String imageRel) {
        return live.get(imageRel);
    }

    public void setLive(String imageRel, String videoRel) {
        if (videoRel == null || videoRel.isEmpty()) {
            live.remove(imageRel);
        } else {
            live.put(imageRel, videoRel);
        }
        persist();
    }

    public double widthOf(String rel) {
        Double v = widths.get(rel);
        return v == null ? 1.0 : v;
    }

    /** 设宽度比例（0.2–1.0），写回侧车。 */
    public void setWidth(String rel, double ratio) {
        widths.put(rel, Math.max(0.2, Math.min(1.0, ratio)));
        persist();
    }

    private void persist() {
        // 注意：widths 和 liveVideos 两块必须一起写，否则会把另一块洗掉（曾差点踩到）。
        notes.write(FILE, com.notecode.util.MediaJson.toJson(widths, live));
    }

    /** 侧车文件路径（调试用）。 */
    public File file() {
        return new File(notes.rootPath(), FILE);
    }
}
