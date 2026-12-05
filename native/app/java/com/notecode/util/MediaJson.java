package com.notecode.util;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * `.notecode/media.json` 的读写（纯 JDK，不依赖 org.json，方便在 JVM 上跑断言）。
 * 格式固定是 `{"widths":{"图片":0.5},"liveVideos":{"图片":"视频"}}` —— 只认这两块，
 * 所以手扫就够；解析失败的坏数据当空，不抛错。
 */
public final class MediaJson {
    private MediaJson() {}

    /** 图片 → 宽度比例。 */
    public static Map<String, Double> parseWidths(String json) {
        Map<String, String> raw = parseSection(json, "widths");
        Map<String, Double> out = new LinkedHashMap<String, Double>();
        for (Map.Entry<String, String> e : raw.entrySet()) {
            try {
                out.put(e.getKey(), Double.parseDouble(e.getValue()));
            } catch (NumberFormatException ignored) {
            }
        }
        return out;
    }

    /** 图片 → 配对视频。 */
    public static Map<String, String> parseLive(String json) {
        return parseSection(json, "liveVideos");
    }

    /** 写回两块（值都当字符串/数字处理）。 */
    public static String toJson(Map<String, Double> widths, Map<String, String> live) {
        StringBuilder sb = new StringBuilder("{");
        sb.append("\"widths\":{");
        boolean first = true;
        for (Map.Entry<String, Double> e : widths.entrySet()) {
            if (!first) sb.append(',');
            first = false;
            sb.append(Json.quote(e.getKey())).append(':').append(e.getValue());
        }
        sb.append("},\"liveVideos\":{");
        first = true;
        for (Map.Entry<String, String> e : live.entrySet()) {
            if (!first) sb.append(',');
            first = false;
            sb.append(Json.quote(e.getKey())).append(':').append(Json.quote(e.getValue()));
        }
        return sb.append("}}").toString();
    }

    /** 取出 `"section":{...}` 里的键值对（值原样保留成字符串）。 */
    static Map<String, String> parseSection(String json, String section) {
        Map<String, String> out = new LinkedHashMap<String, String>();
        if (json == null) return out;
        int at = json.indexOf('"' + section + '"');
        if (at < 0) return out;
        int start = json.indexOf('{', at);
        if (start < 0) return out;
        int i = start + 1;
        int n = json.length();
        while (i < n) {
            while (i < n && " \n\r\t,".indexOf(json.charAt(i)) >= 0) i++;
            if (i >= n || json.charAt(i) == '}') break;
            if (json.charAt(i) != '"') break;
            int[] keyEnd = new int[1];
            String key = readString(json, i, keyEnd);
            i = keyEnd[0];
            int colon = json.indexOf(':', i);
            if (colon < 0) break;
            i = colon + 1;
            while (i < n && " \n\r\t".indexOf(json.charAt(i)) >= 0) i++;
            if (i < n && json.charAt(i) == '"') {
                int[] valEnd = new int[1];
                out.put(key, readString(json, i, valEnd));
                i = valEnd[0];
            } else {
                int v0 = i;
                while (i < n && ",}\n".indexOf(json.charAt(i)) < 0) i++;
                out.put(key, json.substring(v0, i).trim());
            }
        }
        return out;
    }

    private static String readString(String json, int quoteAt, int[] endOut) {
        StringBuilder sb = new StringBuilder();
        int k = quoteAt + 1;
        while (k < json.length() && json.charAt(k) != '"') {
            char c = json.charAt(k);
            if (c == '\\' && k + 1 < json.length()) {
                k++;
                c = json.charAt(k);
                if (c == 'n') c = '\n';
                else if (c == 't') c = '\t';
            }
            sb.append(c);
            k++;
        }
        endOut[0] = Math.min(json.length(), k + 1);
        return sb.toString();
    }
}
