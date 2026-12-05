# 方恒笔记 FHNote

本地优先的 **Markdown 笔记 + 闪卡** Android App。
数据就是你手机文件夹里的一堆 `.md`，电脑上 Typora / Obsidian 能直接打开；不联云也能用。

> 当前版本：**0.01**（2026-12-05）　安装包：`FHNote-0.01.apk`
>
> [下载最新版](https://github.com/Yunyan1024/FHNote/releases/latest) ·
> [更新记录](native/docs/changelog.md) ·
> [PRD](native/docs/PRD.md) ·
> [开发计划](native/docs/plan.md)

## 它是什么

四类能力拧在一起，用起来像一个 App：

| 参照 | 能力 | 在方恒笔记里 |
|---|---|---|
| Obsidian | 笔记编辑、文件夹 | Markdown 编辑器 + 根目录平铺的文件列表 |
| Notion | 多维表格 | 表格 / 画廊 / 看板三种视图，列定义存在 `_schema.md` |
| Anki | 闪卡 | `==双等号==` 挖空制卡，FSRS-5 调度，四档评分 |
| 幕布 | 大纲导图 | 自由画布导图，节点能整图制卡 |

## 现在能做什么（0.01）

- **文档首页**：搜索（标题优先 + 正文片段）、类型筛选、最近打开、长按多选
- **编辑器**：Markdown 编辑、图片 / 表格 / 导图 / ✨制卡工具栏、自动保存
- **预览**：所见即所得，点一段就地改，段落能调顺序，图片能拖宽度
- **多维表格**：表格 / 画廊 / 看板
- **思维导图**：双指缩放、单指拖动、整图制卡
- **闪卡与复习**：填空卡 / 问答卡 / 遮挡卡，卡组管理，FSRS 到期调度
- **附件与媒体**：相册导入、孤儿附件清理、视频书签、长按 2× 加速、Live 实况照片
- **数据出口**：导出 JSON、备份到阿里云 OSS

界面是 **Anki 风格**：白底、1px 分隔线、方角、蓝色强调，不做渐变 / 磨砂 / 投影。

## 安装

1. 到 [Releases](https://github.com/Yunyan1024/FHNote/releases/latest) 下载 `FHNote-<版本>.apk`
2. 手机上允许「安装未知来源应用」
3. 首次启动授予「所有文件访问权限」（要读写笔记目录）
4. 工作区默认 `/sdcard/NoteCode`，可在 设置 → 存储 里换成别的目录

签名固定（SHA-256 `CF:E4:99:10:21:2E:44:CA:96:51:DD:B0:0E:DE:34:54:7A:BF:87:23:96:3C:9A:92:71:28:D1:5C:79:E6:31:D1`），
老版本可以直接覆盖安装、笔记不丢。

## 仓库结构

```
FHNote/
├── native/                   # ★ 当前主线：原生 Android 版（Java，无 Gradle）
│   ├── app/java/com/notecode/
│   │   ├── docs/             #   文档页 / 编辑器 / 预览
│   │   ├── cards/            #   闪卡、复习、卡片管理器、遮挡卡
│   │   ├── db/  mm/          #   多维表格、思维导图
│   │   ├── settings/         #   设置、项目文档、更新记录、OSS
│   │   ├── ui/               #   Ui（配色）/ Design（组件）/ Icons（自绘图标）
│   │   ├── data/  util/      #   仓库层与纯逻辑（可在 JVM 上跑断言）
│   │   └── app/              #   Application（崩溃兜底）
│   ├── app/res/ app/assets/  #   资源、图标、随包文档
│   ├── docs/                 #   本版 PRD / 开发计划 / 更新记录 / 快照 / 历史归档
│   ├── test/  tool/  guard/  #   自测、护栏、图标生成
│   └── build.sh              #   aapt + javac + d8 + apksigner 一键出包
├── app/                      # 早期 Flutter 版 UI（已弃用，保留作参考）
├── core/                     # 纯 Dart 核心逻辑（Flutter 版共用）
├── tools/  preview/          # 工具脚本、UI 原型
├── web-retired/              # 旧网页版停用说明页（部署到 Pages）
└── .github/workflows/        # CI：测试、APK 打包、Pages 说明页
```

两条线怎么来的：0.5–0.7.3 是 Flutter 版，0.8–1.12 是原生版内测；
**0.01 是「方恒笔记」的新起点**，从原生版接过来重新编号。

## 自己编译

```bash
cd native
bash build.sh          # 出包：build/FHNote-<版本>.apk
```

依赖：`/opt/android-sdk`（build-tools 34、platform android-34）、`javac`、`python3`、`zipalign`、`apksigner`。
不需要 Gradle。

`build.sh` 会先跑四道机器检查，红了不出包：

| 检查 | 内容 |
|---|---|
| 功能护栏 | G 编号 ↔ 测试用例（34 个功能 / 193 条断言），用例只能增不能减 |
| 代码卫生 | 单文件 ≤500 行、单方法 ≤80 行、无新增硬编码中文、`util/` 不依赖 Android |
| 清单一致性 | `AndroidManifest` 里 16 个 Activity 都能在代码里找到（防点开就闪退） |
| 版本一致性 | `build.sh` 与 `AndroidManifest` 的版本号必须一致 |

Flutter 那部分（`app/` + `core/`）的测试在 CI 里跑：`验证（测试）`。

## 文档

| 文档 | 位置 |
|---|---|
| 本版 PRD | [native/docs/PRD.md](native/docs/PRD.md) |
| 本版开发计划 | [native/docs/plan.md](native/docs/plan.md) |
| 更新记录（每版挂 PRD 与计划） | [native/docs/changelog.md](native/docs/changelog.md) |
| 各版冻结快照 | `native/docs/v<版本>/` |
| 被替换的老资料 | `native/docs/history/` |
| 网页版 | **已弃用**，原地址只留说明页：<https://yunyan1024.github.io/FHNote/> |

App 内也能看：「设置 → 更新记录」，每条公告下面直接点开那一版的 PRD 与开发计划，
被替换掉的老资料折叠在页面最下面。

## 更新记录约定

每发一版，在 `native/docs/changelog.md` 顶部加一节，并冻结一份快照：

```markdown
## 0.02 · 2026-12-10
@prd v0.02/PRD.md
@plan v0.02/plan.md
- 这一版改了什么
```

`@prd` / `@plan` 不会显示成正文，只用来挂 App 里那两个入口。

## 说明

自用项目，没有账号、没有云端、不做遥测；数据全在你自己的文件夹里。
