# 融合约定 · NoteCode 侧（已冻结）

> 依据：`FriendCRM-融合约定 (1).md`（对方项目的技术栈与融合约定）。
> 目标：两个 App 将来合并成一个时，**只接线、不改内部**。
> 本文件记录 NoteCode 这边**已兑现**的部分与**差异**，改动需先改这里再改代码。

## 1. NoteCode 侧技术现实

| 项 | FriendCRM 侧约定 | NoteCode 现状 | 处理 |
|---|---|---|---|
| 语言/构建 | 无 Gradle 原生 Java（aapt/javac/d8） | Flutter + Dart，CI 用 Flutter 工具链 | **不强行对齐**：Flutter 引擎无法塞进手写构建链。合并那天由「谁迁谁」另行决策 |
| 数据落地 | SQLite（friend/diary/... 表） | Markdown 文件 + `.notecode/*.json` | 两套并存：CRM 表进库，NoteCode 笔记进目录 |
| 目录划分 | `ui/ <模块>/ data/ util/` | `app/lib/{pages,widgets,platform}` + `core/lib/src/*` | 已等价分层：页面只依赖 `AppState` 与 `core` 接口 |

## 2. 交换格式（schema 1，冻结）

导出文件是单个 JSON；`schema` 只增不改，导入端**按 schema 分派**，不认识就拒绝。

```json
{
  "schema": 1,
  "app": "notecode",
  "exported_at": "2026-12-05 08:06",
  "notes": [
    { "path": "文件夹/笔记.md", "content": "# 原文，不解析不改写" }
  ],
  "meta": {
    "cards.json": "{...原样 JSON 文本...}",
    "order.json": "...", "recent.json": "...", "media.json": "..."
  },
  "settings": { "theme": "dark", "sortMode": "auto" }
}
```

规则：
1. `notes[].path` 一律 `/` 分隔、相对工作区根；导出时按路径排序（保证可 diff）。
2. `meta` 里的内容是**原样文本**，合并端不需要理解 NoteCode 的元数据结构。
3. `app` 用于合并后的 App 分派数据段；缺省视为 `notecode`。
4. 新增字段只能加在对象里，不再改既有字段含义；`kFusionSchema` 随之 +1。

代码：`core/lib/src/fusion/fusion_format.dart`（`buildFusionExportJson` / `parseFusionExportJson`）。

## 3. 时间格式（冻结）

- 日期：`yyyy-MM-dd`
- 日期时间：`yyyy-MM-dd HH:mm`
- 工具：`fmtFusionDate` / `fmtFusionDateTime` / `parseFusionDate`（同上文件）

NoteCode 内部不存日期字符串的地方（如 `recent.json` 用毫秒时间戳）**不迁移**——它是内部缓存，不参与交换。

## 4. 媒体与日记（部分对齐）

| 约定 | NoteCode 现状 | 结论 |
|---|---|---|
| 日记：一天一个 `<yyyy-MM-dd>.md`，媒体在 `media/`，正文 `![[media/x.jpg\|320]]` | 笔记是普通 `.md`，媒体写 `![](Attachments/x.png)`，宽度存 `.notecode/media.json` | **读**：已兼容 `![[路径\|320]]`（含宽度），能直接显示 CRM 的日记；**写**：仍用 NoteCode 原有语法，避免破坏既有渲染与测试 |

合并时若要统一写格式，属于「替换既有行为」，需要单独立项 + 迁移脚本。

## 5. Intent 契约（未实现，合并前必须补）

约定要求注册三个 action：

- `com.friendcrm.action.OPEN_DIARY`（extra `date`）
- `com.friendcrm.action.OPEN_FRIEND`（extra `friend_id`）
- `com.friendcrm.action.EXPORT`（返回 URI）

NoteCode 侧**现状：未注册**。原因：`android/` 目录由 CI 现场生成，注册 action 还要在原生层转发 Intent 到 Flutter，
属于改 Android 构建链，必须用 APK 流水线验证；当前阶段只推 feature 分支（不出 APK），无法验证，所以放到合并前一次做。

## 6. 已兑现清单

- [x] 导出 JSON 带 `schema` 与 `app` 标识，可导入端分派（F-100）
- [x] 能读 `![[路径|宽度]]` 嵌入语法（F-101）
- [x] 时间格式统一（F-102）
- [ ] 三个 Intent action（见 §5，合并前补）
- [ ] 资源名 `ne_` 前缀（Flutter 侧资源极少，合并时随 manifest 注入一并处理）
