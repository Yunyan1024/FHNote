package com.notecode.data;

import org.json.JSONObject;

import java.io.File;
import java.util.LinkedHashMap;
import java.util.Map;

/** 媒体排版侧车 `.notecode/media.json`（与 Flutter 版同一份）：图片宽度比例 + Live 配对。 */
public final class MediaIndex {
    private static final String FILE = ".notecode/media.json";
    private final NoteRepository notes;
    private final Map<String, Double> widths = new LinkedHashMap<String, Double>();

    public MediaIndex(NoteRepository notes) {
        this.notes = notes;
        load();
    }

    private void load() {
        String text = notes.read(FILE);
        if (text.trim().isEmpty()) return;
        try {
            JSONObject json = new JSONObject(text);
            JSONObject w = json.optJSONObject("widths");
            if (w == null) return;
            java.util.Iterator<String> keys = w.keys();
            while (keys.hasNext()) {
                String k = keys.next();
                widths.put(k, w.optDouble(k, 1.0));
            }
        } catch (Exception ignored) {
        }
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
        JSONObject json = new JSONObject();
        JSONObject w = new JSONObject();
        try {
            for (Map.Entry<String, Double> e : widths.entrySet()) {
                w.put(e.getKey(), e.getValue());
            }
            json.put("widths", w);
        } catch (Exception ignored) {
        }
        String text;
        try {
            text = json.toString(1);
        } catch (Exception e) {
            text = json.toString();
        }
        notes.write(FILE, text);
    }

    /** 侧车文件路径（调试用）。 */
    public File file() {
        return new File(notes.rootPath(), FILE);
    }
}
