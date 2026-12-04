package com.notecode.data;

import com.notecode.util.Paths;
import com.notecode.util.Texts;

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

/** 一目录一堆 Markdown 的实现（数据仍是纯 .md，可被 Typora 直接打开）。 */
public final class FileNoteRepository implements NoteRepository {
    private static final Charset UTF8 = Charset.forName("UTF-8");
    private final File root;

    public FileNoteRepository(File root) {
        this.root = root;
        if (!root.exists()) root.mkdirs();
    }

    @Override
    public String rootPath() {
        return root.getAbsolutePath();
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
            if (name.startsWith(".")) continue;                 // .notecode 等内部目录
            if ("Attachments".equals(name)) continue;           // 附件不当作笔记
            String rel = prefix.isEmpty() ? name : prefix + "/" + name;
            if (f.isDirectory()) {
                walk(f, rel, out);
            } else if (name.endsWith(".md")) {
                String body = read(rel);
                out.add(new NoteRef(rel, Texts.titleOf(rel), Texts.firstLine(body), f.lastModified()));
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
    public void write(String relativePath, String body) {
        File f = new File(root, relativePath);
        File parent = f.getParentFile();
        if (parent != null && !parent.exists()) parent.mkdirs();
        Writer w = null;
        try {
            w = new OutputStreamWriter(new FileOutputStream(f), UTF8);
            w.write(body);
        } catch (IOException ignored) {
            // 页面会读回校验，这里不抛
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

    /** 目录里已占用的文件名（不含隐藏与附件目录）。 */
    private Set<String> namesIn(String dirRel) {
        Set<String> out = new HashSet<String>();
        File dir = dirRel.isEmpty() ? root : new File(root, dirRel);
        File[] children = dir.listFiles();
        if (children == null) return out;
        for (File f : children) {
            if (f.getName().startsWith(".")) continue;
            out.add(f.getName());
        }
        return out;
    }

    @Override
    public String move(String relativePath, String targetDir) {
        String name = Paths.uniqueName(namesIn(targetDir), Paths.name(relativePath));
        String targetRel = Paths.join(targetDir, name);
        if (targetRel.equals(relativePath)) return relativePath;
        File src = new File(root, relativePath);
        File dst = new File(root, targetRel);
        File parent = dst.getParentFile();
        if (parent != null && !parent.exists()) parent.mkdirs();
        if (!src.renameTo(dst)) {
            // 跨分区等情况：读出来再写一遍
            write(targetRel, read(relativePath));
            src.delete();
        }
        return targetRel;
    }

    @Override
    public List<String> dirs() {
        List<String> out = new ArrayList<String>();
        out.add("");
        collectDirs(root, "", out);
        Collections.sort(out);
        return out;
    }

    private void collectDirs(File dir, String prefix, List<String> out) {
        File[] children = dir.listFiles();
        if (children == null) return;
        for (File f : children) {
            String name = f.getName();
            if (!f.isDirectory() || name.startsWith(".") || "Attachments".equals(name)) continue;
            String rel = prefix.isEmpty() ? name : prefix + "/" + name;
            out.add(rel);
            collectDirs(f, rel, out);
        }
    }

    @Override
    public void delete(String relativePath) {
        File f = new File(root, relativePath);
        if (f.exists()) f.delete();
    }

    private static void closeQuietly(java.io.Closeable c) {
        if (c == null) return;
        try {
            c.close();
        } catch (IOException ignored) {
        }
    }
}
