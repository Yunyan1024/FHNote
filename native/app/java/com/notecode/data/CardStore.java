package com.notecode.data;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStreamWriter;
import java.nio.charset.Charset;
import java.util.ArrayList;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * 闪卡存储：读写工作区 `.notecode/cards.json`（与 Flutter 版同一份文件、同一套字段）。
 *
 * 写回时保留我们没解析的字段（bindings / tags / 未知键），避免把 Flutter 版的数据洗掉。
 */
public final class CardStore {
    private static final Charset UTF8 = Charset.forName("UTF-8");
    private final File file;
    private JSONObject root = new JSONObject();

    public CardStore(File workspaceRoot) {
        File meta = new File(workspaceRoot, ".notecode");
        if (!meta.exists()) meta.mkdirs();
        this.file = new File(meta, "cards.json");
        load();
    }

    private void load() {
        if (!file.exists()) return;
        InputStreamReader r = null;
        try {
            r = new InputStreamReader(new FileInputStream(file), UTF8);
            StringBuilder sb = new StringBuilder();
            char[] buf = new char[4096];
            int n;
            while ((n = r.read(buf)) > 0) sb.append(buf, 0, n);
            if (sb.toString().trim().isEmpty()) return;
            root = new JSONObject(sb.toString());
        } catch (Exception ignored) {
            root = new JSONObject();
        } finally {
            close(r);
        }
    }

    public List<CardInfo> cards() {
        List<CardInfo> out = new ArrayList<CardInfo>();
        JSONArray arr = root.optJSONArray("cards");
        if (arr == null) return out;
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o == null) continue;
            CardInfo c = new CardInfo();
            c.id = o.optString("id", "");
            c.type = o.optString("type", "basic");
            c.deck = o.optString("deck", "默认");
            c.source = o.optString("source", "");
            c.anchor = o.optString("anchor", "");
            c.state = o.optString("state", "newCard");
            c.stability = o.optDouble("stability", 0);
            c.difficulty = o.optDouble("difficulty", 0);
            c.due = o.optString("due", "");
            c.reps = o.optInt("reps", 0);
            c.lapses = o.optInt("lapses", 0);
            c.suspended = o.optBoolean("suspended", false);
            c.image = o.optString("image", "");
            c.occlusion = o.toString().isEmpty() ? "" : occlusionText(o);
            out.add(c);
        }
        return out;
    }

    private static String occlusionText(JSONObject o) {
        JSONObject occ = o.optJSONObject("occlusion");
        if (occ == null) return "";
        double x = occ.optDouble("x", 0);
        double y = occ.optDouble("y", 0);
        double w = occ.optDouble("w", 0);
        double h = occ.optDouble("h", 0);
        return String.format(java.util.Locale.US, "%.4f,%.4f,%.4f,%.4f", x, y, w, h);
    }

    public Set<String> decks() {
        Set<String> out = new LinkedHashSet<String>();
        JSONArray arr = root.optJSONArray("decks");
        if (arr != null) {
            for (int i = 0; i < arr.length(); i++) {
                String v = arr.optString(i, "");
                if (!v.isEmpty()) out.add(v);
            }
        }
        for (CardInfo c : cards()) out.add(c.deck);
        return out;
    }

    /** 新增一个空卡组（写进 cards.json 的 decks 数组）。 */
    public void addDeck(String name) {
        if (name == null || name.trim().isEmpty()) return;
        try {
            JSONArray arr = root.optJSONArray("decks");
            if (arr == null) arr = new JSONArray();
            for (int i = 0; i < arr.length(); i++) {
                if (name.trim().equals(arr.optString(i, ""))) return;
            }
            arr.put(name.trim());
            root.put("decks", arr);
            persist();
        } catch (JSONException ignored) {
        }
    }

    /** 写回一张卡（按 id 更新，找不到就追加）。 */
    public void save(CardInfo card) {
        try {
            JSONArray arr = root.optJSONArray("cards");
            if (arr == null) arr = new JSONArray();
            boolean replaced = false;
            for (int i = 0; i < arr.length(); i++) {
                JSONObject o = arr.optJSONObject(i);
                if (o == null) continue;
                if (card.id.equals(o.optString("id", ""))) {
                    arr.put(i, toJson(o, card));
                    replaced = true;
                    break;
                }
            }
            if (!replaced) arr.put(toJson(new JSONObject(), card));
            root.put("cards", arr);
            if (!root.has("bindings")) root.put("bindings", new JSONArray());
            if (!root.has("decks")) root.put("decks", new JSONArray());
            persist();
        } catch (JSONException ignored) {
        }
    }

    /** 在已有 JSON 上覆盖我们管的字段，其余原样保留。 */
    private static JSONObject toJson(JSONObject base, CardInfo c) throws JSONException {
        base.put("id", c.id);
        base.put("type", c.type);
        base.put("deck", c.deck);
        base.put("source", c.source);
        if (c.anchor != null && !c.anchor.isEmpty()) base.put("anchor", c.anchor);
        base.put("state", c.state);
        base.put("stability", c.stability);
        base.put("difficulty", c.difficulty);
        if (c.due != null && !c.due.isEmpty()) base.put("due", c.due);
        base.put("reps", c.reps);
        base.put("lapses", c.lapses);
        if (c.suspended) base.put("suspended", true);
        else base.remove("suspended");
        if (c.image != null && !c.image.isEmpty()) base.put("image", c.image);
        if (c.occlusion != null && !c.occlusion.isEmpty()) {
            String[] parts = c.occlusion.split(",");
            if (parts.length == 4) {
                JSONObject occ = new JSONObject();
                occ.put("x", Double.parseDouble(parts[0]));
                occ.put("y", Double.parseDouble(parts[1]));
                occ.put("w", Double.parseDouble(parts[2]));
                occ.put("h", Double.parseDouble(parts[3]));
                base.put("occlusion", occ);
            }
        }
        return base;
    }

    /** 删除一张卡（按 id）。 */
    public void remove(String id) {
        JSONArray arr = root.optJSONArray("cards");
        if (arr == null) return;
        JSONArray next = new JSONArray();
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o == null) continue;
            if (!id.equals(o.optString("id", ""))) next.put(o);
        }
        try {
            root.put("cards", next);
            persist();
        } catch (JSONException ignored) {
        }
    }

    /** 暂停 / 恢复一张卡。 */
    public void setSuspended(String id, boolean suspended) {
        for (CardInfo c : cards()) {
            if (!c.id.equals(id)) continue;
            c.suspended = suspended;
            save(c);
            return;
        }
    }

    private void persist() {
        OutputStreamWriter w = null;
        try {
            w = new OutputStreamWriter(new FileOutputStream(file), UTF8);
            w.write(root.toString(1));
        } catch (Exception ignored) {
        } finally {
            close(w);
        }
    }

    private static void close(java.io.Closeable c) {
        if (c == null) return;
        try {
            c.close();
        } catch (IOException ignored) {
        }
    }
}
