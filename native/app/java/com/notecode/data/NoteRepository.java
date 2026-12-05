package com.notecode.data;

import java.util.List;

/** 笔记仓库：页面只认接口，不碰文件路径与编码（融合约定 §3）。 */
public interface NoteRepository {
    String rootPath();

    /** 某目录下的文件夹 + 笔记（文件夹在前，各自按名称 / 修改时间排）。 */
    List<Entry> entries(String dir);

    /** 老版本把笔记放在 `Notes/` 里：首次打开时搬到根目录（重名加序号），失败不动原文件。 */
    void migrateNotesToRoot();

    /** 首页条目：根目录平铺，`Databases/<名>/` 与 `Mindmaps/<名>.md` 各拆成一行。 */
    List<Entry> homeEntries();

    /** 工作区里所有文件（备份用；含 .notecode 与 Attachments）。 */
    java.util.List<String> allPaths();

    /** 首页手动顺序（`.notecode/order.json`）；空列表表示按默认排序。 */
    java.util.List<String> order();

    /** 写回首页手动顺序。 */
    void saveOrder(java.util.List<String> paths);

    /** 最近打开（`.notecode/recent.json`，与 Flutter 版共用）。 */
    java.util.Map<String, Long> recent();

    /** 记一次「打开」（写回最近打开表）。 */
    void touchRecent(String relativePath);

    /** 整个工作区的笔记（扁平，按修改时间倒序；多选与设置统计用）。 */
    List<NoteRef> list();

    String read(String relativePath);

    /** 读原始字节（附件/备份用；文本文件也能读）。 */
    byte[] readBytes(String relativePath);

    /** 写原始字节（恢复备份用）。 */
    void writeBytes(String relativePath, byte[] data);

    void write(String relativePath, String body);

    /** 新建笔记，返回条目（重名自动加序号）。 */
    NoteRef create(String title);

    /** 新建文件夹，返回相对路径。 */
    String createFolder(String dir, String name);

    /** 重命名（保持在原目录；重名自动加序号），返回新路径。 */
    String rename(String relativePath, String newName);

    /** 复制（同目录，名字加「副本」），返回新路径。 */
    String copy(String relativePath);

    /** 移动到目标目录，返回新路径。 */
    String move(String relativePath, String targetDir);

    void delete(String relativePath);

    /** 工作区里的目录（"" 表示根；不含隐藏与附件目录）。 */
    List<String> dirs();
}
