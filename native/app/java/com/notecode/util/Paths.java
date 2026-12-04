package com.notecode.util;

import java.util.Set;

/** 相对路径工具（纯逻辑，工作区一律 `/` 分隔）。 */
public final class Paths {
    private Paths() {}

    /** 所在目录（根目录返回 ""）。 */
    public static String parent(String rel) {
        if (rel == null) return "";
        int slash = rel.lastIndexOf('/');
        return slash < 0 ? "" : rel.substring(0, slash);
    }

    /** 文件名（含扩展名）。 */
    public static String name(String rel) {
        if (rel == null) return "";
        int slash = rel.lastIndexOf('/');
        return slash < 0 ? rel : rel.substring(slash + 1);
    }

    /** 目录 + 名字；目录为空只返回名字。 */
    public static String join(String dir, String name) {
        if (dir == null || dir.isEmpty()) return name;
        return dir + "/" + name;
    }

    /**
     * 重名自动加序号：`笔记.md` → `笔记 (2).md`。
     * [existing] 是当前目录里已占用的名字集合。
     */
    public static String uniqueName(Set<String> existing, String desired) {
        if (!existing.contains(desired)) return desired;
        int dot = desired.lastIndexOf('.');
        String ext = dot > 0 ? desired.substring(dot) : "";
        String base = ext.isEmpty() ? desired : desired.substring(0, dot);
        int i = 2;
        while (existing.contains(base + " (" + i + ")" + ext)) i++;
        return base + " (" + i + ")" + ext;
    }
}
