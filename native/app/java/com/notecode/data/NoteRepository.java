package com.notecode.data;

import java.util.List;

/** 笔记仓库：页面只认这个接口，不碰文件路径与编码（融合约定 §3）。 */
public interface NoteRepository {
    List<NoteRef> list();

    String read(String relativePath);

    void write(String relativePath, String body);

    /** 新建笔记，返回相对路径（重名自动加序号）。 */
    NoteRef create(String title);

    void delete(String relativePath);

    /** 移动到目标目录（相对路径，"" 表示根），返回新的相对路径。 */
    String move(String relativePath, String targetDir);

    String rootPath();

    /** 工作区里的目录（相对路径，"" 表示根；不含隐藏与附件目录）。 */
    List<String> dirs();
}
