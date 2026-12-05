package com.notecode.data;

import com.notecode.util.Paths;
import com.notecode.util.Texts;

import java.io.Closeable;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStreamReader;
import java.io.OutputStreamWriter;
import java.io.Reader;
import java.io.Writer;
import java.nio.charset.Charset;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/** 一目录一堆 Markdown 的实现（数据仍是纯 .md，Typora 可直接打开）。 */
public final class FileNoteRepository implements NoteRepository {
    private static final Charset UTF8 = Charset.forName("UTF-8");
    private static final String ATTACHMENTS = "Attachments";
    private static final String RECENT_FILE = ".notecode/recent.json";
    private static final String ORDER_FILE = ".notecode/order.json";
    private final File root;

    public FileNoteRepository(File root) {
        this.root = root;
        if (!root.exists()) root.mkdirs();
        migrateNotesToRoot();
    }

    @Override
    public void migrateNotesToRoot() {
        File notes = new File(root, "Notes");
        if (!notes.isDirectory()) return;
        File[] children = notes.listFiles();
        if (children == null) return;
        for (File child : children) {
            String name = child.getName();
            if (name.startsWith(".")) continue;
            String target = name;
            if (new File(root, name).exists()) {
                target = Paths.uniqueName(namesIn(""), name);
            }
            moveOnDisk(Paths.join("Notes", name), target);
        }
        File[] rest = notes.listFiles();
        if (rest == null || rest.length == 0) notes.delete();
    }

    @Override
    public String rootPath() {
        return root.getAbsolutePath();
    }

    private File dirFile(String dirRel) {
        return dirRel == null || dirRel.isEmpty() ? root : new File(root, dirRel);
    }

    @Override
    public List<Entry> entries(String dir) {
        List<Entry> out = new ArrayList<Entry>();
        File[] children = dirFile(dir).listFiles();
        if (children == null) return out;
        for (File f : children) {
            String name = f.getName();
            if (name.startsWith(".") || ATTACHMENTS.equals(name)) continue;
            String rel = Paths.join(dir, name);
            if (f.isDirectory()) {
                out.add(Entry.folder(rel, name));
            } else if (name.endsWith(".md")) {
                out.add(Entry.note(rel, Texts.titleOf(name),
                        Texts.firstLine(read(rel)), f.lastModified()));
            }
        }
        Collections.sort(out, new Comparator<Entry>() {
            @Override
            public int compare(Entry a, Entry b) {
                if (a.folder != b.folder) return a.folder ? -1 : 1;
                if (!a.folder && a.modified != b.modified) {
                    return a.modified > b.modified ? -1 : 1;
                }
                return a.title.compareToIgnoreCase(b.title);
            }
        });
        return out;
    }

    /** 首页不显示的内部目录：卡片库与以 . 开头的隐藏目录（附件在 entries() 里已过滤）。 */
    private static final java.util.Set<String> INTERNAL_DIRS =
            new java.util.HashSet<String>(java.util.Arrays.asList("Cards", "Attachments"));

    public static boolean isInternalFolder(String name) {
        return name == null || name.startsWith(".") || INTERNAL_DIRS.contains(name);
    }

    @Override
    public List<Entry> homeEntries() {
        List<Entry> out = new ArrayList<Entry>();
        for (Entry e : entries("")) {
            if (!e.folder) {
                out.add(e);
            } else if (isInternalFolder(e.title)) {
                continue;
            } else if ("Databases".equals(e.title)) {
                // 真机布局：一个表格是 Databases/<名字>/_schema.md（文件夹 + 侧车）
                for (Entry child : entries("Databases")) {
                    if (child.folder) {
                        out.add(Entry.database(child.path, child.title, child.modified));
                    }
                }
            } else if ("Mindmaps".equals(e.title)) {
                for (Entry child : entries("Mindmaps")) {
                    if (!child.folder && child.path.endsWith(".md")) {
                        out.add(Entry.mindmap(child.path, child.title, child.modified));
                    }
                }
            } else {
                out.add(e);
            }
        }
        return out;
    }

    @Override
    public java.util.List<String> allPaths() {
        java.util.List<String> out = new java.util.ArrayList<String>();
        collectFiles(root, "", out);
        return out;
    }

    private void collectFiles(File dir, String prefix, java.util.List<String> out) {
        File[] children = dir.listFiles();
        if (children == null) return;
        for (File f : children) {
            String name = f.getName();
            if (name.startsWith(".") && !".notecode".equals(name)) continue;
            String rel = Paths.join(prefix, name);
            if (f.isDirectory()) {
                collectFiles(f, rel, out);
            } else {
                out.add(rel);
            }
        }
    }

    @Override
    public java.util.List<String> order() {
        return com.notecode.util.Order.parse(read(ORDER_FILE));
    }

    @Override
    public void saveOrder(java.util.List<String> paths) {
        write(ORDER_FILE, com.notecode.util.Order.toJson(paths));
    }

    @Override
    public java.util.Map<String, Long> recent() {
        return com.notecode.util.Recent.parse(read(RECENT_FILE));
    }

    @Override
    public void touchRecent(String relativePath) {
        java.util.Map<String, Long> times = recent();
        java.util.Map<String, Long> next = com.notecode.util.Recent.touch(
                times, relativePath, System.currentTimeMillis(), 40);
        write(RECENT_FILE, com.notecode.util.Recent.toJson(next));
    }

    @Override
    public List<NoteRef> list() {
        List<NoteRef> out = new ArrayList<NoteRef>();
        walk(root, "", out);
        Collections.sort(out, new Comparator<NoteRef>() {
            @Override
            public int compare(NoteRef a, NoteRef b) {
                if (a.modified != b.modified) return a.modified > b.modified ? -1 : 1;
                return a.path.compareToIgnoreCase(b.path);
            }
        });
        return out;
    }

    private void walk(File dir, String prefix, List<NoteRef> out) {
        File[] children = dir.listFiles();
        if (children == null) return;
        for (File f : children) {
            String name = f.getName();
            if (name.startsWith(".") || ATTACHMENTS.equals(name)) continue;
            String rel = Paths.join(prefix, name);
            if (f.isDirectory()) {
                walk(f, rel, out);
            } else if (name.endsWith(".md")) {
                out.add(new NoteRef(rel, Texts.titleOf(name), Texts.firstLine(read(rel)),
                        f.lastModified()));
            }
        }
    }

    @Override
    public String read(String relativePath) {
        File f = new File(root, relativePath);
        if (!f.exists()) return "";
        Reader r = null;
        try {
            r = new InputStreamReader(new FileInputStream(f), UTF8);
            StringBuilder sb = new StringBuilder();
            char[] buf = new char[4096];
            int n;
            while ((n = r.read(buf)) > 0) sb.append(buf, 0, n);
            return sb.toString();
        } catch (IOException e) {
            return "";
        } finally {
            closeQuietly(r);
        }
    }

    @Override
    public byte[] readBytes(String relativePath) {
        File f = new File(root, relativePath);
        if (!f.exists()) return new byte[0];
        java.io.FileInputStream in = null;
        try {
            in = new java.io.FileInputStream(f);
            byte[] buf = new byte[(int) Math.max(1, f.length())];
            int read = 0;
            int n;
            while (read < buf.length && (n = in.read(buf, read, buf.length - read)) > 0) {
                read += n;
            }
            if (read == buf.length) return buf;
            byte[] exact = new byte[read];
            System.arraycopy(buf, 0, exact, 0, read);
            return exact;
        } catch (IOException e) {
            return new byte[0];
        } finally {
            closeQuietly(in);
        }
    }

    @Override
    public void writeBytes(String relativePath, byte[] data) {
        File f = new File(root, relativePath);
        File parent = f.getParentFile();
        if (parent != null && !parent.exists()) parent.mkdirs();
        java.io.FileOutputStream out = null;
        try {
            out = new java.io.FileOutputStream(f);
            out.write(data == null ? new byte[0] : data);
        } catch (IOException ignored) {
        } finally {
            closeQuietly(out);
        }
    }

    @Override
    public void write(String relativePath, String body) {
        File f = new File(root, relativePath);
        File parent = f.getParentFile();
        if (parent != null && !parent.exists()) parent.mkdirs();
        Writer w = null;
        try {
            w = new OutputStreamWriter(new FileOutputStream(f), UTF8);
            w.write(body);
        } catch (IOException ignored) {
        } finally {
            closeQuietly(w);
        }
    }

    @Override
    public NoteRef create(String title) {
        String base = title == null ? "" : title.trim();
        if (base.isEmpty()) base = "未命名";
        String name = Paths.uniqueName(namesIn(""), base + ".md");
        write(name, "");
        return new NoteRef(name, Texts.titleOf(name), "", System.currentTimeMillis());
    }

    @Override
    public String createFolder(String dir, String name) {
        String base = name == null ? "" : name.trim();
        if (base.isEmpty()) base = "新文件夹";
        String unique = Paths.uniqueName(namesIn(dir), base);
        String rel = Paths.join(dir, unique);
        new File(root, rel).mkdirs();
        return rel;
    }

    @Override
    public String rename(String relativePath, String newName) {
        String dir = Paths.parent(relativePath);
        String oldName = Paths.name(relativePath);
        boolean isNote = oldName.endsWith(".md");
        String base = newName == null ? "" : newName.trim();
        if (isNote && base.endsWith(".md")) base = base.substring(0, base.length() - 3);
        if (base.isEmpty()) return relativePath;
        String unique = Paths.uniqueName(namesIn(dir), isNote ? base + ".md" : base);
        String target = Paths.join(dir, unique);
        if (target.equals(relativePath)) return relativePath;
        return moveOnDisk(relativePath, target);
    }

    @Override
    public String copy(String relativePath) {
        String dir = Paths.parent(relativePath);
        String name = Paths.name(relativePath);
        int dot = name.lastIndexOf('.');
        String ext = dot > 0 ? name.substring(dot) : "";
        String base = ext.isEmpty() ? name : name.substring(0, dot);
        String unique = Paths.uniqueName(namesIn(dir), base + " (副本)" + ext);
        String target = Paths.join(dir, unique);
        copyRecursive(relativePath, target);
        return target;
    }

    @Override
    public String move(String relativePath, String targetDir) {
        String name = Paths.uniqueName(namesIn(targetDir), Paths.name(relativePath));
        String target = Paths.join(targetDir, name);
        if (target.equals(relativePath)) return relativePath;
        return moveOnDisk(relativePath, target);
    }

    @Override
    public void delete(String relativePath) {
        deleteRecursive(new File(root, relativePath));
    }

    @Override
    public List<String> dirs() {
        List<String> out = new ArrayList<String>();
        out.add("");
        collectDirs(root, "", out);
        Collections.sort(out);
        return out;
    }

    // ── 内部 ─────────────────────────────────────
    private String moveOnDisk(String fromRel, String toRel) {
        File src = new File(root, fromRel);
        File dst = new File(root, toRel);
        File parent = dst.getParentFile();
        if (parent != null && !parent.exists()) parent.mkdirs();
        if (src.renameTo(dst)) return toRel;
        copyRecursive(fromRel, toRel);
        deleteRecursive(src);
        return toRel;
    }

    private void copyRecursive(String fromRel, String toRel) {
        File src = new File(root, fromRel);
        if (src.isDirectory()) {
            new File(root, toRel).mkdirs();
            File[] children = src.listFiles();
            if (children == null) return;
            for (File f : children) {
                copyRecursive(Paths.join(fromRel, f.getName()), Paths.join(toRel, f.getName()));
            }
            return;
        }
        write(toRel, read(fromRel));
    }

    private void deleteRecursive(File f) {
        if (f.isDirectory()) {
            File[] children = f.listFiles();
            if (children != null) {
                for (File c : children) deleteRecursive(c);
            }
        }
        f.delete();
    }

    private void collectDirs(File dir, String prefix, List<String> out) {
        File[] children = dir.listFiles();
        if (children == null) return;
        for (File f : children) {
            String name = f.getName();
            if (!f.isDirectory() || name.startsWith(".") || ATTACHMENTS.equals(name)) continue;
            String rel = Paths.join(prefix, name);
            out.add(rel);
            collectDirs(f, rel, out);
        }
    }

    private Set<String> namesIn(String dirRel) {
        Set<String> out = new HashSet<String>();
        File[] children = dirFile(dirRel).listFiles();
        if (children == null) return out;
        for (File f : children) {
            if (f.getName().startsWith(".")) continue;
            out.add(f.getName());
        }
        return out;
    }

    private static void closeQuietly(Closeable c) {
        if (c == null) return;
        try {
            c.close();
        } catch (IOException ignored) {
        }
    }
}
