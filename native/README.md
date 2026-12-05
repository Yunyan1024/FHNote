# native/ —— NoteCode 原生版（无 Gradle）

Flutter 版（`app/` + `core/`）的对照实现：**aapt + javac + d8 + zipalign + apksigner**，
本机 3 秒出包，签名复用 `app/android-keys/notecode-release.jks`，包名独立
`com.notecode.app`（可与 Flutter 版共存），数据仍是同一套 `.md` + `.notecode/*.json`。

```bash
bash build.sh                # 出包 → build/notecode-<版本>.apk
bash test/run_all.sh         # 卫生检查 + 清单检查 + 纯逻辑断言 + 功能护栏
python3 tool/guard/feature_guard.py --update   # 刷护栏基线
```

## 迁移对照（Flutter → 原生）

| 功能块 | Flutter | 原生 | 状态 |
|---|---|---|---|
| 文档页层级 / 面包屑 / ⋮ 菜单 / FAB / 多选 | F-01~F-05, F-95~F-99 | `docs/DocsActivity` | ✅ |
| 编辑器源码 + 预览 + 工具栏 + 自动保存 | F-10, F-11 | `docs/EditorActivity` + `EditorToolbar` | ✅ |
| 预览媒体渲染 | F-14 | `docs/PreviewView` + `ui/ImageLoader` + `ui/VideoActivity` | ✅ 图片内联 + 视频播放（1x/1.5x/2x） |
| 相册插图 / 附件管理 | F-13, F-45 | `ui/AttachmentsActivity` + `AttachmentRepo` | ✅ |
| 闪卡 + 复习（FSRS-5） | F-46~F-49 | `cards/ReviewActivity` + `util/Fsrs` | ✅ |
| 复习页激光笔 | F-47 | `cards/LaserView`（2 秒淡出） | ✅ |
| 卡片管理器 | F-50, F-51 | `cards/CardManagerActivity` | ✅ |
| 图片遮挡卡 | F-44 | `cards/OcclusionActivity` + `util/Occlusion` | ✅ |
| 多维表格 | F-21~F-25 | `db/DatabaseActivity` + `DatabaseStore` + `util/DbQuery` | ✅ 单元格编辑 + 筛选 + 列排序 + 表格/画廊视图 |
| 思维导图 | F-31~F-35 | `mm/MindmapActivity` + `MindTree` | ✅ 拖拽/编辑/加子节点/双指缩放/整图制卡 |
| 设置 / 检查更新 / 项目文档 | F-76, F-83, F-88 | `settings/*` | ✅ |
| 融合导出 JSON（schema 1） | F-100 | `util/FusionExport` + 设置里导出 | ✅ |
| 首页搜索 / 类型筛选 / 最近打开 | F-103~F-105 | `docs/DocsActivity` + `docs/HomeHead` + `util/Search` + `util/Recent` | ✅ |
| 表格/导图文件夹在首页拆成单行 | F-95, F-106 | `FileNoteRepository.homeEntries` | ✅ |
| 更新记录页的文档版本条 | F-109 | `settings/ProjectDocsActivity` + `util/DocVersion`（版本号从 assets 文档正文解析） | ✅ |
| 排序模式（↑↓ 调顺序，存 `order.json`） | F-97 | `docs/SortDialog` + `util/Order`（交互用按钮，不是 Flutter 的拖动） | ✅ |
| 老 `Notes/` 自动迁移 | F-06 | `FileNoteRepository.migrateNotesToRoot` | ✅ |
| 添加卡片：问答 / 填空 / 新建卡组 / 连续添加 | F-42, F-43 | `cards/AddCardDialog` + `util/CardFace`（内容格式与 Flutter 一致） | ✅ |
| 复习参数：期望回忆率 85/90/95% | F-74 | 设置页 + `Fsrs.desiredRetention` | ✅ |
| 预览就地编辑（点一段弹框改 Markdown） | F-19 | `docs/PreviewView` + `util/MdBlocks.replace` | ✅ 交互用弹框，不是行内输入框 |
| 预览里调段落顺序（↑↓） | F-18 | `docs/PreviewView` 排序模式 + `util/MdBlocks.move` | ✅ 交互用按钮，不是拖动 |
| 图片右下角拖动改宽度 | F-15 | `docs/PreviewView.resizeHandle` + `util/Widths`（松手写 `media.json`） | ✅ |
| 复习页写字笔 + 笔宽（长按清空） | F-47 | `cards/LaserView`（激光/写字两种模式，翻卡自动清笔画） | ✅ |
| 视频书签 + 长按 2× | F-62 | `ui/VideoActivity` + `data/Bookmarks` + `util/BookmarkJson`（同一个 `bookmarks.json`） | ✅ |
| Live 实况照片配对播放 | F-16, F-63 | `data/MediaIndex.liveVideoOf` + `util/MediaJson`，预览里图片带 LIVE 徽标 | ✅ 播放已配对的视频 |
| 更新记录页（版本公告 + 未读红点） | F-76 | `settings/ChangelogActivity` + `util/Changelog` + `assets/docs/changelog.md` | ✅ |
| 阿里云 OSS 备份 | F-73 | `settings/OssActivity` + `data/OssBackup` + `util/OssSign`（手写 V1 签名）+ `util/Zipper` + `util/BackupPlan` | ✅ 需要你自己的 AK/SK 才能真跑 |
| 看板视图（按单选列分组） | F-21 | `db/DatabaseActivity`（表格→画廊→看板循环，长按换分组列）+ `util/Board` | ✅ |

标 ⏳ 的是 Flutter 版里还没搬过来的细项，列表在下面 §未迁移。

## 未迁移（明确记账，不是漏掉）

1. **反向卡 / 双向绑定**：`cards.json` 的 `bindings` 字段原样保留（不会被洗掉）；Flutter 版也只有数据模型、没有绑定 UI，所以不算「没搬」。
2. 功能已与 Flutter 版平齐（F-73 / 看板 / 书签 / 写字笔都搬完了）。

## 工程规矩

- 无 AndroidX / 无第三方库：`javac` 只挂 `android.jar`；`util/` 严格零 android 依赖（有检查）
- 卫生检查 `test/hygiene_check.py`：单文件 ≤500 行、单方法 ≤80 行、Activity 不许拼路径、TODO 只减不增
- 功能护栏：`guard/coverage.json`（G01~G33）+ 基线只增不减；`build.sh` 出包前必跑
