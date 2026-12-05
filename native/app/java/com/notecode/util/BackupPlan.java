package com.notecode.util;

import java.util.ArrayList;
import java.util.List;

/**
 * 备份要带哪些文件（纯逻辑）：
 * - `*.md` 笔记都带（Attachments 下的除外）
 * - `.notecode/` 里的元数据（卡片、视图、顺序、最近打开…）都带
 * - 附件（图片/视频）默认不带：几百 MB 传上去又慢又费钱，要带就显式打开
 */
public final class BackupPlan {
    private BackupPlan() {}

    public static boolean shouldInclude(String rel, boolean includeAttachments) {
        if (rel == null || rel.isEmpty()) return false;
        if (rel.startsWith("Attachments/")) return includeAttachments;
        if (rel.startsWith(".notecode/")) return true;
        return rel.endsWith(".md");
    }

    public static List<String> pick(List<String> rels, boolean includeAttachments) {
        List<String> out = new ArrayList<String>();
        for (String rel : rels) {
            if (shouldInclude(rel, includeAttachments)) out.add(rel);
        }
        return out;
    }
}
