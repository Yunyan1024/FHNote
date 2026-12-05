package com.notecode.data;

import com.notecode.util.DbSchema;
import com.notecode.util.FrontMatter;
import com.notecode.util.Paths;

import java.io.File;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/** 多维表格存储：`Databases/<表名>/_schema.md` + 每行一个 .md（frontmatter 存列值）。 */
public final class DatabaseStore {
    /** 一行。 */
    public static final class Row implements com.notecode.util.DbQuery.RowLike {
        public final String path;
        public final String title;
        public final Map<String, String> values;
        public final String body;

        public Row(String path, String title, Map<String, String> values, String body) {
            this.path = path;
            this.title = title;
            this.values = values;
            this.body = body;
        }

        @Override
        public String title() {
            return title;
        }

        @Override
        public Map<String, String> values() {
            return values;
        }
    }

    private static final String DIR = "Databases";
    private final NoteRepository notes;

    public DatabaseStore(NoteRepository notes) {
        this.notes = notes;
    }

    /** 所有表（`Databases/` 下的目录）。 */
    public List<String> databases() {
        List<String> out = new ArrayList<String>();
        File dir = new File(notes.rootPath(), DIR);
        File[] children = dir.listFiles();
        if (children == null) return out;
        for (File f : children) {
            if (f.isDirectory() && !f.getName().startsWith(".")) out.add(f.getName());
        }
        Collections.sort(out);
        return out;
    }

    /** 读 schema；文件缺失时给一个只有标题列的默认表。 */
    public DbSchema.Table schema(String db) {
        String text = notes.read(Paths.join(Paths.join(DIR, db), "_schema.md"));
        return DbSchema.parse(text);
    }

    /** 读所有行（跳过 `_schema.md`）。 */
    public List<Row> rows(String db) {
        List<Row> out = new ArrayList<Row>();
        File dir = new File(notes.rootPath(), Paths.join(DIR, db));
        File[] children = dir.listFiles();
        if (children == null) return out;
        for (File f : children) {
            String name = f.getName();
            if (!f.isFile() || !name.endsWith(".md") || "_schema.md".equals(name)) continue;
            String rel = Paths.join(Paths.join(DIR, db), name);
            String text = notes.read(rel);
            Map<String, String> values = FrontMatter.parse(text);
            out.add(new Row(rel, titleOf(values, name), values, FrontMatter.body(text)));
        }
        Collections.sort(out, new java.util.Comparator<Row>() {
            @Override
            public int compare(Row a, Row b) {
                return a.title.compareToIgnoreCase(b.title);
            }
        });
        return out;
    }

    private String titleOf(Map<String, String> values, String fileName) {
        for (String v : values.values()) {
            if (v != null && !v.trim().isEmpty()) return v;
        }
        return fileName.endsWith(".md") ? fileName.substring(0, fileName.length() - 3) : fileName;
    }

    /** 写一个单元格（保留其余列与正文）。 */
    public void saveCell(String db, Row row, String column, String value) {
        Map<String, String> props = new LinkedHashMap<String, String>(row.values);
        props.put(column, value);
        notes.write(row.path, FrontMatter.file(props, row.body));
    }

    /** 新建一行，返回新行路径。 */
    /** 新建一张表：写一份默认 `_schema.md`（名称列 + 标签 + 备注）。 */
    public void create(String db) {
        notes.write(DIR + "/" + db + "/_schema.md",
                "---\ntype: database\nname: " + db + "\ncolumns:\n"
                        + "  - { name: \u540d\u79f0, type: title }\n"
                        + "  - { name: \u6807\u7b7e, type: select, options: [A, B] }\n"
                        + "  - { name: \u5907\u6ce8, type: text }\n"
                        + "---\n");
    }

    public String createRow(String db, String title) {
        String base = title == null ? "" : title.trim();
        if (base.isEmpty()) base = "新行";
        String dirRel = Paths.join(DIR, db);
        File dir = new File(notes.rootPath(), dirRel);
        String fileName = base + ".md";
        int i = 2;
        while (new File(dir, fileName).exists()) {
            fileName = base + " (" + i + ").md";
            i++;
        }
        Map<String, String> props = new LinkedHashMap<String, String>();
        props.put(schema(db).titleColumn(), base);
        String rel = Paths.join(dirRel, fileName);
        notes.write(rel, FrontMatter.file(props, ""));
        return rel;
    }
}
