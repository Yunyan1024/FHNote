package com.notecode.util;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * `.notecode/bookmarks.json` 的读写（纯 JDK）：`{ "视频": [{"timeMs":123,"name":"开场"}] }`，
 * 与 Flutter 版同一个文件、同一套字段。
 */
public final class BookmarkJson {
    private BookmarkJson() {}

    /** 一个书签。 */
    public static final class Item {
        public final long timeMs;
        public final String name;

        public Item(long timeMs, String name) {
            this.timeMs = Math.max(0, timeMs);
            this.name = name == null ? "" : name;
        }

        /** `1:23` 形式。 */
        public String label() {
            long total = timeMs / 1000;
            long m = total / 60;
            long s = total % 60;
            return m + ":" + (s < 10 ? "0" + s : String.valueOf(s));
        }
    }

    /** 解析整个索引。 */
    public static Map<String, List<Item>> parse(String json) {
        Map<String, List<Item>> out = new LinkedHashMap<String, List<Item>>();
        if (json == null) return out;
        String current = null;
        int i = 0;
        int n = json.length();
        while (i < n) {
            char c = json.charAt(i);
            if (c == '"') {
                int[] end = new int[1];
                String key = readString(json, i, end);
                int next = skipSpace(json, end[0]);
                if (next < n && json.charAt(next) == ':') {
                    int after = skipSpace(json, next + 1);
                    if (after < n && json.charAt(after) == '[') {
                        current = key;
                        out.put(current, new ArrayList<Item>());
                        i = after + 1;
                        continue;
                    }
                }
                i = end[0];
                continue;
            }
            if (c == '{' && current != null) {
                int end = json.indexOf('}', i);
                if (end < 0) break;
                Item item = parseItem(json.substring(i, end + 1));
                if (item != null) out.get(current).add(item);
                i = end + 1;
                continue;
            }
            if (c == ']') current = null;
            i++;
        }
        return out;
    }

    private static Item parseItem(String object) {
        long time = -1;
        String name = "";
        int ms = object.indexOf("\"timeMs\"");
        if (ms >= 0) {
            int colon = object.indexOf(':', ms);
            int v = skipSpace(object, colon + 1);
            int v0 = v;
            while (v < object.length() && (Character.isDigit(object.charAt(v))
                    || object.charAt(v) == '-')) v++;
            try {
                time = Long.parseLong(object.substring(v0, v));
            } catch (NumberFormatException e) {
                time = -1;
            }
        }
        int nm = object.indexOf("\"name\"");
        if (nm >= 0) {
            int colon = object.indexOf(':', nm);
            int q = object.indexOf('"', colon + 1);
            if (q >= 0) {
                int[] end = new int[1];
                name = readString(object, q, end);
            }
        }
        if (time < 0) return null;
        return new Item(time, name);
    }

    /** 写回整个索引（按时间升序）。 */
    public static String toJson(Map<String, List<Item>> byUrl) {
        StringBuilder sb = new StringBuilder("{");
        boolean first = true;
        for (Map.Entry<String, List<Item>> e : byUrl.entrySet()) {
            if (e.getValue().isEmpty()) continue;
            if (!first) sb.append(',');
            first = false;
            sb.append(Json.quote(e.getKey())).append(":[");
            List<Item> items = sorted(e.getValue());
            for (int i = 0; i < items.size(); i++) {
                if (i > 0) sb.append(',');
                Item it = items.get(i);
                sb.append("{\"timeMs\":").append(it.timeMs)
                        .append(",\"name\":").append(Json.quote(it.name)).append('}');
            }
            sb.append(']');
        }
        return sb.append('}').toString();
    }

    /** 追加（同一时间点只留一个），返回新列表。 */
    public static List<Item> add(List<Item> list, Item item) {
        List<Item> out = new ArrayList<Item>();
        for (Item it : list) {
            if (it.timeMs != item.timeMs) out.add(it);
        }
        out.add(item);
        return sorted(out);
    }

    public static List<Item> removeAt(List<Item> list, int index) {
        List<Item> out = new ArrayList<Item>(list);
        if (index >= 0 && index < out.size()) out.remove(index);
        return sorted(out);
    }

    public static List<Item> rename(List<Item> list, int index, String name) {
        List<Item> out = new ArrayList<Item>(list);
        if (index >= 0 && index < out.size()) {
            Item it = out.get(index);
            out.set(index, new Item(it.timeMs, name));
        }
        return sorted(out);
    }

    static List<Item> sorted(List<Item> list) {
        List<Item> out = new ArrayList<Item>(list);
        Collections.sort(out, new Comparator<Item>() {
            @Override
            public int compare(Item a, Item b) {
                return Long.compare(a.timeMs, b.timeMs);
            }
        });
        return out;
    }

    private static int skipSpace(String s, int i) {
        while (i < s.length() && " \n\r\t".indexOf(s.charAt(i)) >= 0) i++;
        return i;
    }

    private static String readString(String s, int quoteAt, int[] endOut) {
        StringBuilder sb = new StringBuilder();
        int k = quoteAt + 1;
        while (k < s.length() && s.charAt(k) != '"') {
            char c = s.charAt(k);
            if (c == '\\' && k + 1 < s.length()) {
                k++;
                c = s.charAt(k);
                if (c == 'n') c = '\n';
                else if (c == 't') c = '\t';
            }
            sb.append(c);
            k++;
        }
        endOut[0] = Math.min(s.length(), k + 1);
        return sb.toString();
    }
}
