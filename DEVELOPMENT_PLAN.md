# NoteCode 开发计划（v1.1）

> 依据：PRD.md v1.1（2026-12-04 已确认）
> 状态：✅ P1–P7 已全部完成（2026-12-04），152 项 core 测试 + 13 项 widget 测试全绿，APK 已发布到 apk-latest 固定链接

---

## 0. 现状基线（已完成，不再重做）

| 模块 | 状态 |
|------|------|
| `core/`（纯 Dart 核心包 notecode_core） | ✅ 132 项测试通过：笔记/frontmatter、Markdown 解析（双向链接/标签/高亮/代码/引用/待办）、文件树 Workspace、多维表格 schema、FSRS-5、卡片索引、思维导图大纲模型、备份（CloudStorage 抽象） |
| `app/` UI 层 | ✅ v0.2.0 已接 core：文档树真实读写、编辑器读写+高亮制卡、卡组列表+FSRS 复习、多维表格（建表/加行/改标题与单选）、导图（大纲文本编辑+制卡）、设置（主题/OSS 备份恢复） |
| CI | ✅ GitHub Actions 每次 push 自动打包 APK，固定下载链接 |

**说明**：本计划只覆盖 PRD v1.1 新增/变更的部分，不重复已完成的。

---

## 1. 阶段总览（按依赖排序）

| 阶段 | 内容 | 工作量 | 依赖 |
|------|------|--------|------|
| P1 | 闪卡「新建卡组」 | S | 无 |
| P2 | 笔记编辑器工具栏（悬浮+自定义） | M | 无 |
| P3 | 自定义本地存储文件夹 | M | 无 |
| P4 | 多维表格增强（画廊/筛选/排序/类型） | M | 无 |
| P5 | 设置 → 更新记录 | S | 无 |
| P6 | 思维导图自由画布（无边记式） | L | 无 |
| P7 | 回归 + 打包交付 | S | P1–P6 |

> 阶段间相互独立，可并行推进；建议先做 S 级（P1、P5）快速见效，再攻 L 级（P6）。

---

## 2. 阶段详细任务

### P1 闪卡「新建卡组」（S）

**核心模型改动**：`CardIndex` 目前卡组名由卡片反推（`deckNames()` 遍历 cards），空卡组无法存在。需引入**卡组登记表**。

**任务清单**：
1. `core/lib/src/fsrs/card_index.dart`
   - 新增字段 `List<String> decks`（卡组名登记表，去重）。
   - `toJson()/fromJson()` 增加 `decks` 字段（兼容旧数据：缺省为空表）。
   - 新增 `addDeck(String name)`（重名返回 false/抛错）、`removeDeck(String name)`。
   - `deckNames()` 改为「登记表 ∪ 卡片反推」的并集，保证旧数据仍能显示。
   - `deckStats(deck)` 对空卡组返回全 0。
2. `core/lib/src/fsrs/card_service.dart`
   - 新增 `addDeck(String name)` / `deckNames()` 透传（或直接经 index）。
3. `core/test/fsrs/card_index_test.dart`（或新增 `deck_test.dart`）
   - 新增用例：建空卡组→deckNames 含它且 stats=0；重名报错；删除卡组；旧 cards.json 无 decks 字段仍正常读。
4. `app/lib/app_state.dart`
   - 新增 `createDeck(String name)`（调 cardService，持久化 `persistCards()`）。
5. `app/lib/pages/cards_page.dart`
   - AppBar 加「＋ 新建卡组」按钮 → `promptText` 输入名 → `createDeck` → 刷新列表 → `toast`。
   - 空卡组卡片显示「新 0 · 学 0 · 复 0」。

**验收**：闪卡页点 ＋ 建卡组，列表立即出现（0 张）；重名有提示；笔记制卡时下拉能选到该卡组；重启 App 卡组仍在（持久化）。

---

### P2 笔记编辑器工具栏（M）

**交互**：编辑器底部悬浮一横条（可左右滑），按钮 = 撤销/重做/小标题/加粗/倾斜/删除线/高亮/行内代码/引用块/插入链接/无序列表/有序列表/待办切换/缩进/取消缩进/分割线；末尾 ⚙ 二级菜单勾选显隐。图标统一灰调。

**任务清单**：
1. `app/lib/pages/editor_page.dart`
   - 底部加 `SingleChildScrollView(horizontal)` 工具条，按钮项为 `TextEditingController` 光标处的 Markdown 插入/包裹：
     - 加粗 `**选中**`、倾斜 `*…*`、删除线 `~~…~~`、高亮 `==…==`、行内代码 `` `…` ``、引用块行首 `> `、链接 `[text](url)`、无序 `- `、有序 `1. `、待办 `- [ ] `、缩进（行首加 `\t`/两个空格）、取消缩进、分割线 `\n---\n`、小标题 `## `。
   - 选中文字处理：若 `TextSelection` 有选区则包裹选区，否则插光标处。
   - 撤销/重做：用 Flutter 内置 `UndoHistory`（`UndoHistoryController` 包住 TextField）或维护文本快照栈（工具栏每次操作压栈 + 输入防抖压栈）。
   - 末尾 ⚙ → 弹出 `showModalBottomSheet`，每项一个 `SwitchListTile`，勾选决定按钮显隐。
2. `app/lib/app_state.dart`
   - 新增 `Future<List<String>> loadToolbarConfig()` / `saveToolbarConfig(...)`，存 `.notecode/prefs.json` 的 `toolbar` 键（隐藏按钮的 key 列表）。
3. `app/lib/util.dart`
   - 新增 `insertMarkdown(TextEditingController, {before, after, linePrefix, block})` 通用插入函数（减少重复）。
4. 图标统一灰调：工具条按钮颜色用 `NoteColors.text2`，不用彩色 emoji/黄色。

**验收**：每个按钮能在光标处/选区插入正确 Markdown；⚙ 里关掉某按钮 → 工具条即时消失；重启后配置保留；工具条可横向滑动；图标统一灰调。

---

### P3 自定义本地存储文件夹（M）

**关键技术决策**：采用「所有文件访问」权限（`MANAGE_EXTERNAL_STORAGE`）+ **自研目录浏览器**（用 `dart:io` `Directory.list()`，不引入第三方选择器插件，规避无法本机验证插件的问题）。

**任务清单**：
1. `app/android` 平台（CI 生成后 sed 注入）
   - 在 `.github/workflows/build.yml` 的 manifest 注入步骤里，追加：
     `<uses-permission android:name="android.permission.MANAGE_EXTERNAL_STORAGE"/>`
2. `app/lib/pages/folder_picker_page.dart`（新增）
   - 目录浏览器：从 `/sdcard` 起，`Directory.list()` 列出子目录；点进子目录、返回上级；顶部显示当前路径 + 「选这里」按钮；支持手动输入路径。
3. `app/lib/pages/settings_page.dart`
   - 「存储」组加「存储位置」项 → 显示当前 `state.ws.rootPath` → 点击进 `FolderPickerPage`。
4. `app/lib/app_state.dart`
   - 新增 `Future<void> relocateWorkspace(String newRoot)`：校验可写 → 在 `newRoot` 建 `Notes/Databases/Mindmaps/.notecode` → 切换 `workspace` 实例 + 重载 `cardIndex` → `notifyListeners`。
   - 新增权限判断（用 `dart:io` 试探写 `newRoot/.notecode/.probe`，失败则提示去系统开「所有文件访问」）。
   - 持久化当前 root 到 `.notecode/prefs.json` 或一个固定位置（注意：root 变了 prefs 位置也变，需处理——见风险 R2）。
5. 首次进入 App 或首次改路径时，弹提示「请到 设置→应用→NoteCode→所有文件访问 开启」。

**验收**：能浏览并选定任意文件夹；选定后新笔记写到新位置（电脑 USB 可直读真实 .md）；未开权限时有明确引导；重启后仍记住所选文件夹。

---

### P4 多维表格增强（M）

**任务清单**：
1. `core/lib/src/database/schema.dart`
   - `ViewType` 增加 `gallery`；`viewTypeFromString` 支持 `'gallery'`。
   - 新增 `List<DatabaseRow> filterRows(rows, column, predicate)`（或按列值等值过滤 + 空值处理）；`sortRows` 已存在，补 UI 调用。
2. `app/lib/pages/database_page.dart`
   - **加列**：表头最右「＋」→ `showModalBottomSheet` 选列类型（单选/多选/日期/文本/数字/勾选）→ 输入列名 → 更新 `_schema.md`（`DatabaseSchema.toFrontmatter()` 写回）。
   - **加行**：表格最底「＋ 新增行」（去掉顶部独立加行按钮，或保留其一，按 PRD 用表底行）→ 已具备，确认交互位置。
   - **筛选**：顶部「筛选」入口 → 选列 + 选值 → 过滤行（用 `filterRows`）。
   - **排序**：顶部「排序」入口 → 选列 + 升/降 → `sortRows`。
   - **画廊视图**：`ViewType.gallery` 时渲染卡片网格（每行一张卡：标题 + 字段 chip），暂不做封面图。
   - **单选/多选/日期单元格**：单选/多选点选选项（已部分实现，补多选）；日期用日期选择器 `showDatePicker`。
3. `core/test/database/schema_test.dart`
   - 新增：gallery 视图序列化/解析；filterRows 等值过滤/空值处理。

**验收**：加列可选类型；加行在表底；筛选/排序生效；表格/画廊可切；日期可弹日历选；单选/多选正确。

---

### P5 设置 → 更新记录（S）

**任务清单**：
1. `app/lib/changelog.dart`（新增）：常量 `List<ChangelogEntry>`（版本 + 日期 + 简述数组），从 v0.1.0 到当前版本。
2. `app/lib/pages/changelog_page.dart`（新增）：按时间倒序列表，每条显示版本/日期/条目。
3. `app/lib/pages/settings_page.dart`：「关于」组加「更新记录」项（未读时红点）→ 进 `ChangelogPage`。
4. 未读红点：`prefs.json` 存 `lastSeenVersion`，当前版本 > lastSeen 则显示红点；进过更新记录页后写回。
5. 每次发版时：更新 `app/pubspec.yaml` 版本号 + 在 `changelog.dart` 顶部插一条新记录。

**验收**：设置页出现「更新记录」；有未读时红点；点开是倒序公告；看过后红点消失。

---

### P6 思维导图自由画布（L，最大）

**交互**（PRD 5.6）：无限画布双指缩放/单指平移；气泡可拖、点选编辑；选中气泡浮出文字工具栏；右下角 🎨 样式（颜色/形状二级菜单）+ 大纲⇄画布切换；平滑连线不被裁剪；默认有骨架。

**关键技术决策**：
- 画布：Flutter `InteractiveViewer`（内置缩放/平移），内部 `Stack` + `Positioned` 放气泡。
- 连线：`CustomPainter` 画平滑贝塞尔，随气泡位置实时重绘。
- 位置持久化：节点坐标存配套文件 `.notecode/mindmaps/<name>.json`（保持 Markdown 纯净，符合「配套小文件」原则）；Markdown 正文仍存大纲文本（`- ` 缩进），供大纲模式用。

**任务清单（拆 4 个子步骤）**：
1. **P6a 数据模型**（core）
   - `core/lib/src/models/mindmap.dart`：`MindNode` 增加 `double x, y`（可选，缺省 0）；`MindMap` 增加 `Map<String,(double,double)> positions` 或节点内联坐标；`toJson/fromJson` 供侧车文件存取；兼容旧大纲文本（无坐标→自动布局兜底）。
   - 新增 `core/test/models/mindmap_test.dart`：坐标序列化/解析/兜底。
2. **P6b 画布与气泡**（app）
   - `app/lib/pages/mindmap_page.dart` 重写：`InteractiveViewer` + `Stack`，气泡 = `Positioned(left:x,top:y)` 的可编辑小部件（`GestureDetector` 拖动 + `TextField`/`EditableText` 点选编辑）。
   - 双指缩放/单指平移由 `InteractiveViewer` 提供；单指拖动气泡用 `GestureDetector.onPanUpdate` 更新 x/y。
3. **P6c 连线 + 样式菜单 + 工具栏**
   - `CustomPainter` 画连线（平滑曲线，坐标直接使用，缩放由 InteractiveViewer 处理，不裁剪）。
   - 选中气泡 → 顶部/旁浮出文字工具栏（复用 P2 的部分按钮逻辑：加粗/倾斜/删除线/高亮/字号/删除）。
   - 右下角 🎨 → 二级菜单（气泡颜色色块 + 形状圆角/胶囊/方形），作用于选中气泡或全部。
   - 右下角「大纲⇄画布」切换圆钮。
4. **P6d 默认骨架 + 制卡 + 持久化**
   - 打开导图时若无坐标 → 自动布局生成骨架（左→右树布局，叶子占位、父居中）。
   - 整图生成闪卡（复用现有 `makeClozeFromMindmap`）。
   - 拖动/编辑/换色后写入侧车 JSON 持久化。

**验收**：可缩放/平移；气泡可拖、点选改字；选中出工具栏；样式菜单换颜色/形状；连线平滑不裁剪；大纲/画布可切且数据互通；重启后位置/颜色保留；整图制卡正常。

---

### P7 回归 + 打包交付（S）

1. `core`：`dart analyze` 0 error + `dart test` 全绿（含新增用例）。
2. `app`：push 触发 CI，看 `flutter analyze` 与 `flutter build apk`。
3. 按 PRD 逐条手测清单（见 §4），有问题回对应阶段修。
4. 更新 `changelog.dart` + 版本号，发布到固定下载链接。

---

## 3. 关键技术决策汇总

| 决策点 | 选择 | 理由 |
|--------|------|------|
| 存储权限 | `MANAGE_EXTERNAL_STORAGE` | 满足「电脑 USB 直读真实 Markdown」 |
| 文件夹选择 | 自研目录浏览器（dart:io） | 不引入无法本机验证的插件，规避 CI 风险 |
| 卡组登记 | `CardIndex.decks` 列表持久化 | 兼容旧 cards.json（并集反推） |
| 导图位置 | 侧车 JSON（`.notecode/mindmaps/<name>.json`） | 保持 Markdown 纯净，符合「配套小文件」原则 |
| 画布 | Flutter `InteractiveViewer` | 内置缩放/平移，避免自研手势 |
| 连线 | `CustomPainter` 贝塞尔 | 平滑、随位置实时重绘 |
| 撤销/重做 | `UndoHistory` / 快照栈 | 内置，无第三方依赖 |
| 更新记录 | 内置常量 + 版本比对 | 简单可靠，随打包更新 |

---

## 4. 测试与验证策略

- **自动化**：core 全部改动配 `dart test`（本机 `/opt/dart-arm64/dart-sdk/bin/dart test`）。
- **UI 编译**：本机 arm64 无法出 APK，每次改完 `git push` → GitHub Actions（3–6 分钟）→ 看 `flutter analyze` / `build` 结果，报错即改。
- **手测清单**（每阶段验收 = 上表验收 + 此清单对应项）：
  1. 新建笔记→写 `==高亮==`→制卡→复习。
  2. 工具栏每个按钮插入正确、⚙ 自定义生效。
  3. 换存储文件夹后新笔记出现在目标目录、电脑可读。
  4. 建空卡组、制卡选该卡组。
  5. 多维表加列/加行/筛选/排序/画廊切换。
  6. 导图缩放/拖气泡/改字/换样式/大纲切换/整图制卡。
  7. 更新记录红点出现与消除。

---

## 5. 风险与依赖

| # | 风险 | 缓解 |
|---|------|------|
| R1 | 本机无法编译验证 Flutter UI | 每次改动只做小步 + 立即 CI 验证；UI 尽量用标准 API |
| R2 | 切换存储根后 prefs/卡片索引路径跟着变 | 把「当前 workspace root」存到 App 私有固定位置（`getExternalStorageDirectory()` 下的 app 目录），再据此找 prefs；卡片索引随 workspace 走 |
| R3 | `MANAGE_EXTERNAL_STORAGE` 需用户手动开系统开关 | 首次进入/改路径时给出图文引导 |
| R4 | `InteractiveViewer` 手势与气泡拖动冲突 | 气泡用 `GestureDetector`（子级优先），空白处平移交给 InteractiveViewer |
| R5 | 旧数据（app 私有目录）未迁移 | 第一版不自动迁移，PRD 已列「暂缓」；可后续加「导入旧数据」 |

---

## 6. 交付清单

- [x] `core`：新增/修改用例全部通过，`dart analyze` 无 error（152 项测试全绿，0 问题）
- [x] `app`：7 个阶段功能全部实现并通过 CI 编译（13 项 widget 测试 + flutter analyze + build apk 全绿）
- [x] 更新 `PRD.md` 若有偏差则同步（无偏差，无需改动）
- [x] `changelog.dart` + `pubspec.yaml` 版本号更新（v0.4.0+1）
- [x] APK 发布到固定链接，用户可覆盖安装：https://github.com/Yunyan1024/NoteCode/releases/download/apk-latest/notecode.apk
- [x] 本计划勾选完成项

---

> 执行顺序建议：P1 → P2 → P5（快速见效）→ P3 → P4 → P6（攻坚）→ P7。
> 每完成一个阶段 push 一次出 APK，让用户随时可测。
