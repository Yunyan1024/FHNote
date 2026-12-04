package com.notecode.data;

import java.util.List;

/** 笔记仓库：页面只认接口，不碰文件路径与编码（融合约定 §3）。 */
public interface NoteRepository {
    String rootPath();

    /** 某目录下的文件夹 + 笔记（文件夹在前，各自按名称 / 修改时间排）。 */
    List<Entry> entries(String dir);

    /** 整个工作区的笔记（扁平，按修改时间倒序；多选与设置统计用）。 */
    List<NoteRef> list();

    String read(String relativePath);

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
