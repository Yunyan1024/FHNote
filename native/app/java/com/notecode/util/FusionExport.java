package com.notecode.util;

import java.util.Date;
import java.util.Map;
import java.util.TreeMap;

/**
 * 融合导出 JSON（schema 1），格式冻结在 FUSION.md。
 * 只做「生成」，导入端按 schema 分派（合并时再补解析）。
 */
public final class FusionExport {
    public static final int SCHEMA = 1;
    public static final String APP_ID = "notecode";

    private FusionExport() {}

    /** notes: 相对路径 → 正文；meta: 元数据文件名 → 原样 JSON 文本。 */
    public static String build(Date exportedAt, Map<String, String> notes,
                               Map<String, String> meta, Map<String, String> settings) {
        Map<String, String> sortedNotes = new TreeMap<String, String>(notes);
        StringBuilder sb = new StringBuilder();
        sb.append("{\n");
        sb.append(" \"schema\": ").append(SCHEMA).append(",\n");
        sb.append(" \"app\": ").append(Json.quote(APP_ID)).append(",\n");
        sb.append(" \"exported_at\": ").append(Json.quote(Texts.dateTime(exportedAt))).append(",\n");
        sb.append(" \"notes\": [");
        boolean first = true;
        for (Map.Entry<String, String> e : sortedNotes.entrySet()) {
            if (!first) sb.append(",");
            first = false;
            sb.append("\n  {\"path\": ").append(Json.quote(e.getKey()))
              .append(", \"content\": ").append(Json.quote(e.getValue())).append("}");
        }
        sb.append(sortedNotes.isEmpty() ? "]" : "\n ]").append(",\n");
        sb.append(" \"meta\": {");
        first = true;
        for (Map.Entry<String, String> e : new TreeMap<String, String>(meta).entrySet()) {
            if (!first) sb.append(",");
            first = false;
            // meta 里的内容是原样 JSON 文本，直接嵌入（调用方保证是合法 JSON）
            sb.append("\n  ").append(Json.quote(e.getKey())).append(": ").append(e.getValue());
        }
        sb.append(meta.isEmpty() ? "}" : "\n }").append(",\n");
        sb.append(" \"settings\": {");
        first = true;
        for (Map.Entry<String, String> e : new TreeMap<String, String>(settings).entrySet()) {
            if (!first) sb.append(",");
            first = false;
            sb.append("\n  ").append(Json.quote(e.getKey())).append(": ").append(Json.quote(e.getValue()));
        }
        sb.append(settings.isEmpty() ? "}" : "\n }").append("\n}\n");
        return sb.toString();
    }
}
