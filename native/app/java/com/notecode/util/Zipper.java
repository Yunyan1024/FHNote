package com.notecode.util;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;
import java.util.zip.ZipOutputStream;

/** 备份用的 zip 打包/解包（纯 JDK java.util.zip）。 */
public final class Zipper {
    private Zipper() {}

    /** 把 [rel, 内容] 打成 zip 字节。 */
    public static byte[] zip(Map<String, byte[]> files) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ZipOutputStream zos = new ZipOutputStream(out);
        try {
            for (Map.Entry<String, byte[]> e : files.entrySet()) {
                zos.putNextEntry(new ZipEntry(e.getKey()));
                zos.write(e.getValue());
                zos.closeEntry();
            }
        } finally {
            zos.close();
        }
        return out.toByteArray();
    }

    /** 解开 zip 字节，返回 相对路径 → 内容。 */
    public static Map<String, byte[]> unzip(byte[] data) throws IOException {
        Map<String, byte[]> out = new LinkedHashMap<String, byte[]>();
        ZipInputStream zis = new ZipInputStream(new ByteArrayInputStream(data));
        try {
            ZipEntry entry;
            byte[] buf = new byte[8192];
            while ((entry = zis.getNextEntry()) != null) {
                if (entry.isDirectory()) continue;
                ByteArrayOutputStream one = new ByteArrayOutputStream();
                int n;
                while ((n = zis.read(buf)) > 0) one.write(buf, 0, n);
                out.put(entry.getName(), one.toByteArray());
                zis.closeEntry();
            }
        } finally {
            zis.close();
        }
        return out;
    }

    /** 备份文件名：`notecode-20261205-0954.zip`。 */
    public static String fileName(long millis) {
        java.text.SimpleDateFormat f = new java.text.SimpleDateFormat(
                "yyyyMMdd-HHmm", java.util.Locale.US);
        return "notecode-" + f.format(new java.util.Date(millis)) + ".zip";
    }

    /** 备份对象 key：`<前缀>/notecode-….zip`（前缀为空就不加）。 */
    public static String objectKey(String prefix, long millis) {
        String name = fileName(millis);
        if (prefix == null || prefix.trim().isEmpty()) return name;
        String p = prefix.trim();
        return (p.endsWith("/") ? p : p + "/") + name;
    }

    /** 目录里所有文件的相对路径（跳过多级 .notecode 缩略图缓存之类由调用方筛）。 */
    public static List<String> keys(Map<String, byte[]> files) {
        return new java.util.ArrayList<String>(files.keySet());
    }
}
