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
| 预览媒体渲染 | F-14 | `docs/PreviewView` + `ui/ImageLoader` | 图片 ✅ / 视频 ⏳ |
| 相册插图 / 附件管理 | F-13, F-45 | `ui/AttachmentsActivity` + `AttachmentRepo` | ✅ |
| 闪卡 + 复习（FSRS-5） | F-46~F-49 | `cards/ReviewActivity` + `util/Fsrs` | ✅ |
| 复习页激光笔 | F-47 | `cards/LaserView`（2 秒淡出） | ✅ |
| 卡片管理器 | F-50, F-51 | `cards/CardManagerActivity` | ✅ |
| 图片遮挡卡 | F-44 | `cards/OcclusionActivity` + `util/Occlusion` | ✅ |
| 多维表格 | F-21~F-25 | `db/DatabaseActivity` + `DatabaseStore` | 表格+单元格 ✅ / 视图切换·筛选 ⏳ |
| 思维导图 | F-31~F-35 | `mm/MindmapActivity` + `MindTree` | 拖拽/编辑/加子节点 ✅ / 缩放·制卡 ⏳ |
| 设置 / 检查更新 / 项目文档 | F-76, F-83, F-88 | `settings/*` | ✅ |
| 融合导出 JSON（schema 1） | F-100 | `util/FusionExport` + 设置里导出 | ✅ |

标 ⏳ 的是 Flutter 版里还没搬过来的细项，列表在下面 §未迁移。

## 未迁移（明确记账，不是漏掉）

1. **视频播放**：Flutter 用 `video_player`（含倍速/书签/Live 照片）；原生要用 `MediaPlayer` + `VideoView`，
   还要处理书签侧车 `.notecode/bookmarks.json`。
2. **表格视图切换/筛选/排序**：Flutter 有表格/画廊/看板三视图 + 列筛选排序，原生目前只有表格视图 + 单元格编辑。
3. **导图缩放与整图制卡**：原生支持拖动平移，但没做双指缩放和「整图高亮生成闪卡」。
4. **编辑器的媒体块拖拽缩放 / 长按工具栏**：原生预览把图片按宽度铺满，未做拖角调宽（侧车 `media.json`）。
5. **反向卡 / 双向绑定 / 卡面三点菜单**：`cards.json` 的 `bindings` 字段已原样保留，但原生还没做 UI。

## 工程规矩

- 无 AndroidX / 无第三方库：`javac` 只挂 `android.jar`；`util/` 严格零 android 依赖（有检查）
- 卫生检查 `test/hygiene_check.py`：单文件 ≤500 行、单方法 ≤80 行、Activity 不许拼路径、TODO 只减不增
- 功能护栏：`guard/coverage.json`（G01~G15）+ 基线只增不减；`build.sh` 出包前必跑
