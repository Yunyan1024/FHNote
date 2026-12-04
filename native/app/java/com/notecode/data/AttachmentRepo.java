package com.notecode.data;

import com.notecode.util.Attachments;
import com.notecode.util.Paths;

import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

/** 附件目录：列举、导入、删除、统计。 */
public final class AttachmentRepo {
    private static final String DIR = "Attachments";
    private final NoteRepository notes;

    public AttachmentRepo(NoteRepository notes) {
        this.notes = notes;
    }

    public String dirPath() {
        return Paths.join(notes.rootPath(), DIR);
    }

    /** 目录里的附件相对路径。 */
    public Set<String> files() {
        Set<String> out = new LinkedHashSet<String>();
        File[] children = new File(dirPath()).listFiles();
        if (children == null) return out;
        for (File f : children) {
            if (f.isFile() && !f.getName().startsWith(".")) out.add(DIR + "/" + f.getName());
        }
        return out;
    }

    /** 扫描：引用情况 + 大小。 */
    public List<Attachments.Stat> scan() {
        Set<String> files = files();
        Map<String, String> bodies = new LinkedHashMap<String, String>();
        for (NoteRef n : notes.list()) bodies.put(n.path, notes.read(n.path));
        Map<String, Long> sizes = new LinkedHashMap<String, Long>();
        for (String rel : files) {
            File f = new File(notes.rootPath(), rel);
            sizes.put(rel, f.length());
        }
        return Attachments.scan(files, bodies, sizes);
    }

    /** 附件绝对路径（预览用；Activity 不拼路径）。 */
    public File file(String rel) {
        return new File(notes.rootPath(), rel);
    }

    public void delete(String rel) {
        File f = new File(notes.rootPath(), rel);
        if (f.exists()) f.delete();
    }

    /** 把外部文件（相册）复制进附件目录，返回相对路径。 */
    public String importStream(InputStream in, String preferredName) throws Exception {
        File dir = new File(dirPath());
        if (!dir.exists()) dir.mkdirs();
        String base = preferredName == null || preferredName.trim().isEmpty()
                ? "image.png" : preferredName.trim();
        String name = uniqueName(base);
        File out = new File(dir, name);
        FileOutputStream fos = new FileOutputStream(out);
        try {
            byte[] buf = new byte[8192];
            int n;
            while ((n = in.read(buf)) > 0) fos.write(buf, 0, n);
        } finally {
            fos.close();
        }
        return DIR + "/" + name;
    }

    private String uniqueName(String desired) {
        Set<String> taken = new LinkedHashSet<String>();
        for (String rel : files()) taken.add(Paths.name(rel));
        return Paths.uniqueName(taken, desired);
    }

    /** 工作区里的全部图片（插图选择用）。 */
    public List<String> images() {
        List<String> out = new ArrayList<String>();
        for (String rel : files()) {
            String lower = rel.toLowerCase(java.util.Locale.US);
            if (lower.endsWith(".png") || lower.endsWith(".jpg") || lower.endsWith(".jpeg")
                    || lower.endsWith(".webp") || lower.endsWith(".gif")) {
                out.add(rel);
            }
        }
        return out;
    }
}
