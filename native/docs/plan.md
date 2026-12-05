# 方恒笔记 开发计划（v0.15）

| 项目 | 内容 |
|---|---|
| 当前版本 | **v0.15** |
| 对应 PRD | v0.15（`native/docs/PRD.md`） |
| 状态 | 已交付 |
| 对应功能日志 | `native/guard/coverage.json`（G01–G38） |
| 执行方式 | 不跑 Gradle：`bash native/build.sh` 直接 aapt + javac + d8 + apksigner；出包前必过四道机器检查 |

> 写法：每发一版，在下面加一节，按「目标与不做 / 功能拆解 / 涉及文件 / 分步顺序 / 受影响旧功能 / 验证回归 / 风险回滚」写。
> 当前版本放最前面，历史版本往下排；App 里的更新公告指向该版冻结的 `native/docs/v<版本>/plan.md`。

## 0. 发版规则（v0.02 起）

1. **每出一份安装包就升一级**：`app/pubspec` 那套不适用本 App，改 `AndroidManifest` 的 `versionName` 与 `build.sh` 的 `VERSION`
2. `versionCode` 只增不减（否则装不上覆盖安装）
3. 同一条提交里做三件事：升版本号 → `docs/changelog.md` 顶部加一节（带 `@prd` / `@plan`）→ 冻结 `docs/v<版本>/PRD.md`、`plan.md`
4. 出包前 `bash build.sh` 必须全绿：功能护栏 / 代码卫生 / 清单一致性 / 版本一致性 / 签名

## 1. v0.15（当前）· 首页顶栏改搜索框 + 文件夹置顶

### 1.1 目标与不做

- 目标一：文档主页的「方恒笔记」标题位置换成常驻搜索框，页面顶部只剩一条通栏
- 目标二：首页文件夹永远排在笔记 / 导图 / 多维表上面，手动排序不越过这条规矩
- 不做：不动搜索算法（标题优先、正文片段仍是 `util/Search`）；不动文件夹页（进文件夹后仍显示面包屑）

### 1.2 功能拆解

| 项 | 做法 |
|---|---|
| 顶栏放搜索框 | `Design` 新增 `topBarBare(c)`（不塞标题的空顶栏），`topBar()` 复用它；`HomeHead` 只造框和提示，框本身交给页面放 |
| 页面拼装 | `DocsActivity.normalBar()`：首页把 `head.field()` 直接加进顶栏（高 36dp、占满剩余宽度），⇅ / ⋮ 照旧在右侧 |
| 打字不被打断 | `renderTopBar()` 按「选择模式 + dir」算指纹，没变就不重建；只有进出文件夹、进出多选时才换父亲 |
| 面包屑 | 首页 `crumbHolder` 直接 `GONE`（第一格原来就是「方恒笔记」），进文件夹才显示 |
| 文件夹置顶 | `util/Order.groupFirst()`（G38）+ `HomeData.rows()` 在 `order.json` 之后再过一遍，文件夹整组提前，组内顺序不变 |

### 1.3 涉及文件

`docs/DocsActivity.java`、`docs/HomeHead.java`、`docs/HomeData.java`、`ui/Design.java`、
`util/Order.java`、`test/java/TestMain.java`、`guard/coverage.json`、`guard/baseline.json`、
`docs/PRD.md`、`docs/plan.md`、`docs/changelog.md`、`docs/v0.15/`、`app/AndroidManifest.xml`、`build.sh`。

### 1.4 受影响旧功能

| 编号 | 功能 | 影响 |
|---|---|---|
| G19 | 首页搜索 | 同一个 `EditText` 实例换位置，搜索逻辑原样；首页打字不再触发顶栏重建 |
| G24 | 手动顺序 | `order.json` 仍然生效，但只在文件夹组、文件组内部生效（这是本版用户要求） |
| G22 | 首页条目拆分 | 不变：`Databases/` 与 `Mindmaps/` 仍然各拆一行 |
| G06 | 面包屑层级 | 仅首页隐藏；文件夹页的分段与点击跳转不变 |

### 1.5 验证与回归

- `bash native/test/run_all.sh`：211 → 215 条断言（新增 G38 四条：文件夹排最前 / 文件相对顺序不变 / 不丢条目 / 全是文件夹时原样）
- `bash native/build.sh`：护栏 / 卫生 / 清单 / 版本 / 签名五道全绿
- 真机：首页顶栏是搜索框、搜得到；进文件夹有面包屑和返回；新建笔记后文件夹仍在最上面

### 1.6 风险与回滚

- 风险：输入框换父亲导致焦点丢失 —— 已用顶栏指纹规避，只有进出文件夹/多选才重建；回滚只需恢复 `renderTopBar()` 无条件重建 + `HomeHead.view()`。
- 风险：文件夹置顶打乱用户手动顺序 —— 组内顺序保留，用户要求的就是这条规矩；回滚删掉 `HomeData.rows()` 里的 `Order.groupFirst()`。

## 2. v0.14 · 圆角 + 思维导图修好

### 1.1 目标与不做

- 目标一：思维导图「打开像一张白纸」这个真机问题修掉，并把操作补齐到能正常用
- 目标二：整体 UI 从「一律方角」改成一套圆角档位（卡片 / 输入框 / 弹层 / 首页行 / 胶囊）
- 不做：不改导图的数据格式（`Mindmaps/<名>.md` + 侧车仍然原样，老导图直接能开）

### 1.2 问题定位

| 现象 | 根因 |
|---|---|
| 打开导图像白纸 | 气泡底色取 `Ui.ELEV`，亮色下就是 `#FFFFFF`；画布底色也是 `#FFFFFF`，且只有「选中」的气泡才描边 → 没选中时只剩文字和细线 |
| 首屏找不到图 | 画布从 `(0,0)` 按比例 1 画，节点坐标是画布坐标；没有做「整幅图塞进屏幕」的适配 |
| 用不起来 | 加子节点必须「先点气泡（弹改名框）→ 关掉 → 再点＋子节点」；没有删除气泡的入口 |
| 圆角永远是方的 | `Ui.round()` 把半径硬夹到 4dp，页面里传的 20 / 24 全被压平 |

### 1.3 功能拆解

| 项 | 做法 |
|---|---|
| 气泡可读 | `MindmapActivity.node()` 实底 + 1px `Ui.BORDER` 描边，选中再叠 2px 强调色描边 |
| 自适应视图 | 新增纯逻辑 `util/Viewport.fit()`（G37）：按外框算缩放与平移，夹在 0.45–1.25 倍；`onSizeChanged` 首次自动居中 |
| 操作入口 | 点气泡出底部弹层：编辑气泡 / ＋子节点 / 删除；顶栏补「居中」；`onPause` 自动保存 |
| 圆角档位 | 新增 `util/Radius.java`（G36）：CARD 18 / FIELD 16 / SHEET 22 / ROW 20 / CHIP 18 / MAX 26，`Ui.round()` 改用它 |
| 圆角落地 | 首页列表改圆角卡片行（左右 10dp、行间 7dp 透明分隔）；底部弹层圆角 22 + 四周 8dp 留白；确认框 / 分组卡 18；按钮改胶囊；水波纹按圆角裁切 |

### 1.4 涉及文件

`mm/MindmapActivity.java`、`util/MindTree.java`（加子节点 / 删节点 / 取外框）、
`util/Radius.java`（新）、`util/Viewport.java`（新）、`ui/Ui.java`、`ui/Design.java`、
`docs/EntriesAdapter.java`、`docs/DocsActivity.java`、`docs/HomeHead.java`、
`cards/CardManagerActivity.java`、`cards/AddCardDialog.java`、`db/DatabaseActivity.java`、
`docs/EditorToolbar.java`、`docs/PreviewView.java`、`settings/*`、`res/values/strings.xml`、
`test/java/TestMain.java`、`guard/coverage.json`、`docs/v0.14/`

### 1.5 受影响的旧功能

| 编号 | 影响 | 怎么确认没坏 |
|---|---|---|
| G12 | 导图解析 / 写回 / 自动布局 | 原用例全保留，另加 6 条增删与外框用例 |
| G22 | 首页条目展平（表格 / 导图单行） | 列表只改外观（背景 / 边距），数据来源没动 |
| G19 | 首页搜索 | 搜索框只改圆角，回调没动 |
| G24 | 首页手动顺序 | 拖动排序走 ListView 的触摸事件，行背景不影响 |

### 1.6 验证与回归

- `bash native/test/run_all.sh`：211 条断言全绿、代码卫生通过、清单一致、护栏 37 个功能
- `bash native/build.sh`：四道机器检查 + 签名，出 `FHNote-0.14.apk`
- 真机：打开导图看气泡有没有框、双击空白是否居中、点气泡菜单三项是否都能用；首页看圆角卡片行

### 1.7 风险与回滚

- 风险：`ListLayout` 开了 `clipToPadding(false)`，列表行可能画到底栏下面 → 已保留底部 96dp 内边距
- 回滚：`Ui.MAX_RADIUS` 改回 4f 即回到方角；`MindmapActivity` 单文件回退到 0.13 版本的画布即回到旧交互

## 2. v0.13 · 新建不再问名字

### 1.1 目标与不做

- 目标：＋ 菜单四项都「一点即建」，不再弹输入框；名字用默认值，事后用行菜单重命名
- 不做：不改重命名流程（仍然弹框改名）

### 1.2 功能拆解

| 项 | 做法 |
|---|---|
| 笔记 | `repo.create("未命名笔记")`（内部已按重名加序号）→ 刷新 → 直接打开 |
| 文件夹 | `repo.createFolder(dir, "新建文件夹")` → 刷新 |
| 表格 | 先算唯一名（未命名表格 / 未命名表格 2 …），`DatabaseStore.create` → 打开 |
| 导图 | 同上（未命名导图）→ `MindmapStore.create` → 打开 |
| 清理 | 删掉只为建文件取名用的 `ask()` / `Callback`；`prompt()` 保留给重命名 |

### 1.3 涉及文件

`docs/DocsDialogs.java`、`app/res/values/strings.xml`、`docs/v0.13/`

### 1.4 分步顺序

1. 四个新建方法去掉弹层
2. 表格/导图补唯一名
3. 升版本 → 出包 → 真机连点几次 ＋ 确认不重名、不覆盖

### 1.5 受影响旧功能与隔离

重命名、行菜单、批量操作都没动。

### 1.6 验证与回归

`test/run_all.sh`、`build.sh` 四道检查；真机连建 3 篇笔记 + 2 张表格，确认名字自动加序号。

### 1.7 风险与回滚

| 风险 | 回滚 |
|---|---|
| 默认名一堆「未命名笔记」 | 用户可随时改名；如需要可在后续版本改成日期名 |
| 表格/导图重名覆盖 | 已用 `unique()` 加序号，不会覆盖 |

## 2. v0.12 · 新建菜单补回表格与导图

### 1.1 目标与不做

- 目标：右下角 ＋ 有四项，能直接新建多维表格与思维导图，建完直接打开
- 不做：不改表格/导图内部功能；新建位置固定在根目录的 `Databases/` 与 `Mindmaps/`

### 1.2 功能拆解

| 项 | 做法 |
|---|---|
| 表格 | `DatabaseStore.create(name)` 写 `Databases/<名字>/_schema.md`（名称列 + 标签 + 备注），再打开 `DatabaseActivity` |
| 导图 | `MindmapStore.create(name)` 写 `Mindmaps/<名字>.md`（中心主题 + 一个子节点），再打开 `MindmapActivity` |
| 菜单 | `DocsDialogs.createMenu` 从 2 项扩到 4 项 |
| 文案 | 新增文案进 `strings.xml`；`_schema.md` 里的中文用反斜杠 u 转义（不增加硬编码中文计数） |

### 1.3 涉及文件

`docs/DocsDialogs.java`、`data/DatabaseStore.java`、`app/res/values/strings.xml`、`docs/v0.12/`

### 1.4 分步顺序

1. `DatabaseStore.create`
2. 菜单两项 + 两个输入弹层 + 打开对应 Activity
3. 升版本 → 出包 → 真机新建各一个

### 1.5 受影响旧功能与隔离

只加菜单项与两个新建方法，原有新建笔记/文件夹路径没动。

### 1.6 验证与回归

`test/run_all.sh`、`build.sh` 四道检查；真机：＋ → 新建表格 → 自动进表格页；＋ → 新建导图 → 自动进导图页。

### 1.7 风险与回滚

| 风险 | 回滚 |
|---|---|
| 同名表格/导图已存在 | 当前会直接覆盖 schema；后续版本再加「已存在」提示 |
| 在子文件夹里点新建 | 表格/导图固定建在根目录（设计如此），列表会显示在首页 |

## 2. v0.11 · 首页减法 + 笔记目录独立

### 1.1 目标与不做

- 目标 1：首页删掉「全部/笔记/表格/导图」筛选 chips 与「最近打开」横排
- 目标 2：笔记单独放一个文件夹，默认目录改成 `/sdcard/FHNote`
- 不做：不改搜索、不改列表本身

### 1.2 功能拆解

| 项 | 做法 |
|---|---|
| 筛选 | `HomeHead` 只剩搜索框 + 空结果提示；`filter` 状态与回调一起删掉，取数固定传 `"all"` |
| 最近打开 | 删掉 `setRecent` 与 `HomeData.recentRows` 调用（数据文件还在，不删） |
| 目录 | `WorkspacePaths.DEFAULT_ROOT = /sdcard/FHNote`；`LEGACY_ROOT` 旧默认值自动作废；`root()` 启动时 `mkdirs` |

### 1.3 涉及文件

`docs/HomeHead.java`、`docs/DocsActivity.java`、`data/WorkspacePaths.java`、`docs/v0.11/`

### 1.4 分步顺序

1. 删筛选 chips 与最近打开（含回调、状态、渲染方法）
2. 改默认目录 + 旧值兼容
3. 真机把旧工作区文档归档，建新笔记目录
4. 升版本 → 出包

### 1.5 受影响旧功能与隔离

- 首页搜索：仍可用，只是没有类型筛选
- 最近打开：功能删除，`recent.json` 数据保留（以后想加回来还能用）

### 1.6 验证与回归

`test/run_all.sh`、`build.sh`；真机看首页（只有搜索 + 列表）、设置里的存储位置显示 `/sdcard/FHNote`。

### 1.7 风险与回滚

| 风险 | 回滚 |
|---|---|
| 老用户工作区还在旧路径 | `rootString` 只把「旧默认值」改到新目录；用户自定义路径不受影响 |
| 想恢复最近打开 | `recent.json` 未删，把 `setRecent` 与取数加回即可 |

## 2. v0.10 · 切页效果开关 + 设置排版 + 首页净化

### 1.1 目标与不做

- 目标 1：设置里能切「淡入淡出 / 无效果」，切页与进场都跟着走
- 目标 2：设置页从「十几张浮动卡片」改成分组卡片
- 目标 3：笔记软件首页不显示 `Cards`、`Attachments`、`.notecode` 这类内部目录

### 1.2 功能拆解

| 项 | 做法 |
|---|---|
| 切页效果 | prefs `transition` = `fade`/`none`；`Ui.transitionPref / fadeEnabled / transitionLabel`；`Design.tab` 判断后决定淡出再切还是直接切 |
| 进场动画 | `Ui.fadeIn` 在 `none` 时直接把 alpha 设回 1，不做动画 |
| 设置排版 | 新增 `settings/SettingGroup`：分组标题 + 组内行 + 1px 分隔线；行结构统一「标题 / 值 / ›」 |
| 首页净化 | `FileNoteRepository.isInternalFolder()`：`Cards`、`Attachments`、`.` 开头；`homeEntries()` 跳过 |

### 1.3 涉及文件

`ui/Ui.java`、`ui/Design.java`、`settings/SettingsActivity.java`、`settings/SettingGroup.java`（新增）、
`data/FileNoteRepository.java`、`app/res/values/strings.xml`、`docs/v0.10/`

### 1.4 分步顺序

1. 偏好读写 + `fadeIn` 支持关闭
2. `Design.tab` 两套分支
3. `SettingGroup` + 设置页重排 + 新选项
4. 首页过滤内部目录
5. 升版本 → 出包 → 真机逐项看

### 1.5 受影响旧功能与隔离

- 切页：只影响底栏三页；其他页面进出仍走默认
- 设置页：行结构与分组变了，入口和点击行为不变
- 首页：只过滤内部目录，笔记与文件夹照旧

### 1.6 验证与回归

`test/run_all.sh`（201 条不变）、`build.sh` 四道检查；真机看设置分组、切页效果切换、首页不再出现 Cards/Attachments。

### 1.7 风险与回滚

| 风险 | 回滚 |
|---|---|
| 关掉效果后仍看到淡入 | `Ui.fadeIn` 的 `none` 分支没生效，检查 prefs 名是否一致 |
| 误藏用户自己的同名文件夹 | `isInternalFolder` 只认精确名与 `.` 开头；用户自建 `Cards` 会被一起藏（已记在风险里） |

## 2. v0.09 · 切页淡入淡出（不闪屏）

### 1.1 目标与不做

- 目标：切标签时有「淡出 + 淡入」的观感，并且不再闪屏
- 不做：不改底栏、不改页面内容

### 1.2 功能拆解

| 项 | 做法 |
|---|---|
| 闪屏根因 | 之前用的是**窗口级**转场（`overridePendingTransition` 的 alpha）。前一页窗口先消失、新页窗口从全透明淡上来，中间那几帧露出桌面 → 闪 |
| 新做法 | 窗口全程不透明：`Ui.fadeOut()` 把当前页内容 alpha 打到 0（110ms）→ 切页 → `Ui.fadeIn()` 让新页内容 0→1（220ms）；切页时 `overridePendingTransition(0,0)` 明确不要系统转场 |
| 底色衔接 | `Ui.apply()` 已把窗口底色设成当前主题底色，淡出后露出的就是这块底色，和下一页一致 |
| 防连点 | `Design.tab` 里加 `busy` 标志，淡出期间再点无效 |

### 1.3 涉及文件

`ui/Ui.java`（fadeIn 改成 0→1、新增 fadeOut）、`ui/Design.java`（先淡出再切）、`docs/v0.09/`

### 1.4 分步顺序

1. `fadeIn` 从 0 开始（原来是 0.82，看不出淡入）
2. 新增 `fadeOut(view, runnable)`
3. `Design.tab`：淡出 → startActivity → finish → `overridePendingTransition(0,0)`
4. 升版本 → 出包 → 真机来回切三页

### 1.5 受影响旧功能与隔离

只影响底栏三页的切换；其他页面（编辑器、复习、表格等）仍用系统默认进入方式，没动。

### 1.6 验证与回归

`test/run_all.sh`（201 条不变）、`build.sh` 四道检查；真机：三页来回切，看有没有闪白/闪黑，淡出淡入是否连得上。

### 1.7 风险与回滚

| 风险 | 回滚 |
|---|---|
| 淡出那 110ms 觉得卡 | 把 `fadeOut` 时长改成 60ms 或直接去掉淡出 |
| 某些机型禁用动画时内容不显示 | 动画时长缩放为 0 时 `animate()` 会直接跳到终值，不会卡在透明 |

## 2. v0.08 · 文档表格列宽

### 1.1 目标与不做

- 目标：变更记录恢复成表格（用户要的就是表格），并且日期/类型这种短列不再被挤成竖排
- 不做：不改文档内容；不改其他页面

### 1.2 功能拆解

| 项 | 做法 |
|---|---|
| 根因 | 旧实现拿「内容长度」当 LinearLayout 权重，4 列时「类型」只分到十几像素 → 一个字一行 |
| 新做法 | `DocTable` 先用 12sp `Paint` 量出每列自然宽度，再交给 `MdTable.distribute`：放得下按比例铺满，放不下只从最宽的列里收，每列保底 44dp |
| 变更记录 | 恢复成「版本 / 日期 / 类型 / 摘要」四列表格，按版本倒序 |

### 1.3 涉及文件

`docs/DocTable.java`（重写宽度计算）、`util/MdTable.java`（新增 `distribute`）、`test/java/TestMain.java`（3 条断言）、`docs/PRD.md`、`docs/v0.0x/PRD.md`

### 1.4 分步顺序

1. 写 `distribute`（纯逻辑）并补断言
2. `DocTable` 改成量宽度 + 固定列宽
3. 变更记录恢复成表格并倒序
4. 重排历史快照 → 升版本 → 出包

### 1.5 受影响旧功能与隔离

只影响文档页的表格渲染；普通段落/标题/代码块路径没动。

### 1.6 验证与回归

`test/run_all.sh` 201 条断言；`build.sh` 四道检查；真机看 PRD 变更记录与功能明细两张表。

### 1.7 风险与回滚

| 风险 | 回滚 |
|---|---|
| 表格比屏幕宽 | `distribute` 保证总宽 = 可用宽度，不会更宽 |
| 短列仍嫌窄 | 调 `DocTable` 里的保底 44dp |

## 2. v0.07 · PRD 变更记录可读性

### 1.1 目标与不做

- 目标：PRD 的变更记录按版本**倒序**，一行一条版本标题，摘要等长文占整行，手机上一眼能读
- 目标：`v0.01`–`v0.06` 的历史快照一起按新排版重排（否则从旧公告点进去还是竖排）
- 不做：不改功能代码、不改文档内容本身（只改排版）

### 1.2 功能拆解

| 项 | 做法 |
|---|---|
| 变更记录 | 7 列表格 → 条目式：`#### v0.07 · 2026-12-05 · 文档` + 摘要/功能编号/影响旧功能/废弃替代 四条 |
| 排序 | 从新到旧（0.07 → 0.01），版本与日期同一行 |
| 历史快照 | 生成脚本按「该版本及更早」截断变更记录与版本需求清单，重写 `docs/v0.01…v0.06/PRD.md` |

### 1.3 涉及文件

`docs/PRD.md`、`docs/plan.md`、`docs/changelog.md`、`docs/v0.01–v0.07/PRD.md`、`AndroidManifest.xml`、`build.sh`

### 1.4 分步顺序

1. 重排 PRD 变更记录（倒序、条目式）
2. 写快照生成逻辑：按版本截断 + 改写「当前版本」
3. 重排 `v0.01`–`v0.06` 快照，新增 `v0.07` 快照
4. 升版本 → 出包 → 真机点开 0.01 与 0.07 两条公告看 PRD

### 1.5 受影响旧功能与隔离

只影响 App 内「项目文档」页展示的文本；解析器无需改动（条目式用的是 `####` 标题 + `-` 列表，本来就支持）。

### 1.6 验证与回归

- 检查每份快照第一行「当前版本」与目录名一致
- 检查变更记录里出现的版本号都 ≤ 该快照版本
- `bash native/build.sh` 四道检查全绿

### 1.7 风险与回滚

| 风险 | 回滚 |
|---|---|
| 快照截断把某版内容漏掉 | 脚本按版本元组比较，漏了会同时在 PRD/计划里看出来；回滚 = `git checkout` 旧快照 |
| 条目式在文档页太散 | 可退回 3 列表格（版本/日期/摘要），其余信息挪到摘要里 |

## 2. v0.06 · 无闪屏淡入 + 文档表格渲染

### 1.1 目标与不做

- 目标 1：切页要「淡入」的观感，但不能再出现闪屏
- 目标 2：项目文档页里 PRD / 开发计划的表格要能看（之前竖线糊一片）
- 不做：不改底栏布局；不改文档内容

### 1.2 功能拆解

| 项 | 关键做法 |
|---|---|
| 为什么不闪 | 闪屏根因是**窗口级**转场：前一页先消失、新页从全透明淡上来，中间露出桌面。现在不动窗口，只动内容 |
| 窗口底色 | `Ui.apply()` 里先 `setBackgroundDrawable(ColorDrawable(Ui.BG))`，切页那一帧就是同一个底色 |
| 淡入 | `Ui.fadeIn(root)`：alpha 0.82→1，160ms，decelerate；三个标签页 onCreate 调用 |
| 表格 | 纯逻辑 `util/MdTable.java`（G35，有 5 条断言）+ 视图 `docs/DocTable.java`：识别整块 `|` 行、跳过 `|---|` 分隔行、按列最长内容分权重、表头 700 粗体、每行底部 1px 线 |
| 接入 | `PreviewView.render` 里表格块走 `DocTable`，其余仍走 `blockView` |

### 1.3 涉及文件

`ui/Ui.java`（fadeIn + 窗口底色）、`ui/Design.java`（去掉 overridePendingTransition）、
`docs/DocsActivity.java`、`cards/CardsActivity.java`、`settings/SettingsActivity.java`（调用 fadeIn）、
`util/MdTable.java`（新增，纯逻辑）、`docs/DocTable.java`（新增视图）、`docs/PreviewView.java`（接表格）、删除 `app/res/anim/`、`docs/v0.06/`

### 1.4 分步顺序

1. 查闪屏根因（窗口转场 vs 内容动画）
2. `Ui.apply` 刷窗口底色 + 加 `Ui.fadeIn`
3. 三个标签页接淡入；`Design.tab` 去掉窗口转场；删 `res/anim`
4. `DocTable` + `PreviewView` 接入
5. 升版本 → 出包 → 真机看切页与文档页

### 1.5 受影响旧功能与隔离

- 切页动效：只改 `Design.tab` 一次调用与三处 `fadeIn`，回滚删掉即可
- 文档渲染：`DocTable` 只接管「整块都是 `|` 行」的块，普通段落/标题/代码块不受影响

### 1.6 验证与回归

`bash native/test/run_all.sh`（193 条不变）、`bash native/build.sh` 四道检查全绿；
真机：三页互切看是否闪、项目文档里 PRD 变更记录表是否成表格、长表格能否横向不挤。

### 1.7 风险与回滚

| 风险 | 回滚 |
|---|---|
| 淡入时仍看到底色跳一下 | 去掉 `fadeIn`，回到「窗口直接换、无动画」 |
| 表格列太窄看不清 | 调 `weights()` 的下限（现为 2）或字号（现 12sp） |
| DocTable 误判普通段落 | `matches()` 要求整块每行都以 `|` 开头且 ≥2 行 |

## 2. v0.05 · 底部标签切换改成左右滑动

### 1.1 目标与不做

- 目标：切标签时页面横向滑动，方向跟着标签的左右位置走
- 不做：不改底栏布局、不改页面内容；只在切换瞬间加动效

### 1.2 功能拆解

| 项 | 内容 |
|---|---|
| 动画资源 | `nc_slide_in_right` / `nc_slide_out_left` / `nc_slide_in_left` / `nc_slide_out_right`，各 220ms，decelerate |
| 方向判定 | `index > selected` → 从右进；否则从左进 |
| 接入点 | `Design.tab` 的 `overridePendingTransition` |

### 1.3 涉及文件

`ui/Design.java`、`app/res/anim/nc_slide_*.xml`（4 个）、`docs/v0.05/`

### 1.4 分步顺序

1. 写四个平移动画（进 100%p→0，出 0→∓30%p）
2. `Design.tab` 按方向选动画
3. 升版本 → 出包 → 真机看切换是否跟手、有没有闪

### 1.5 受影响旧功能与隔离

底栏三页导航；只改 `Design.tab` 一行调用，出问题删掉 `overridePendingTransition` 就回到系统默认。

### 1.6 验证与回归

`bash native/test/run_all.sh`（193 条不变）、`bash native/build.sh` 四道检查全绿；真机点三个标签互切。

### 1.7 风险与回滚

| 风险 | 回滚 |
|---|---|
| 滑动时看到白底闪 | 把进出动画的时长调短，或回滚到系统默认（删调用） |
| 方向反了 | `index > selected` 改 `index < selected` |

## 2. v0.04 · 文档按版本化

### 1.1 目标与不做

- 目标：PRD 与开发计划改成「按版本记录」——PRD 有变更记录表 + 各版本需求清单，开发计划每版一节
- 不做：不动任何界面、不动功能代码；不新增 G 编号

### 1.2 功能拆解

| 项 | 内容 |
|---|---|
| PRD 结构 | 头部表（版本/更新日/功能日志/产品形态）+ 变更记录表 + 目标 / 页面结构 / 视觉规范 / 功能明细（G 分组）/ 数据 / 技术 / 验收 / 非功能 / 各版本需求清单 / 暂时不做 |
| 开发计划结构 | 发版规则 + 每版一节（7 小节） |
| 快照 | `docs/v0.04/PRD.md`、`docs/v0.04/plan.md` |
| 公告 | `changelog.md` 顶部 v0.04 一节，挂 `@prd v0.04/PRD.md` `@plan v0.04/plan.md` |

### 1.3 涉及文件

- `native/docs/PRD.md`、`native/docs/plan.md`、`native/docs/changelog.md`
- `native/docs/v0.04/`（新增快照）
- `native/app/AndroidManifest.xml`、`native/build.sh`（版本号 0.04 / 41）

### 1.4 分步顺序

1. 读 FriendCRM 的 PRD / 开发计划模式（变更记录表 + 功能编号 + 每版计划）
2. 重写 PRD.md：补变更记录表、功能明细按 G 分组、新增「各版本需求清单」
3. 重写 plan.md：改成每版一节
4. 加 v0.04 公告一节，冻结快照
5. 升版本 → 出包 → 发布

### 1.5 受影响旧功能与隔离

| 受影响 | 处理 |
|---|---|
| App 内「项目文档」页 | 只换展示内容，`ProjectDocsActivity` / `DocViewerActivity` 代码不动 |
| 公告页的 PRD/计划入口 | 路径不变（仍是 `docs/PRD.md`、`docs/plan.md`），只多一个 v0.04 快照目录 |
| 文档版本 chip | 读「当前版本：v0.04」，格式没变 |

### 1.6 验证与回归

- `python3 -c` 检查 PRD 里 `当前版本：v0.04` 能被 `DocVersion.prd()` 解析出来
- `bash native/test/run_all.sh`：193 条断言不受影响
- `bash native/build.sh`：四道检查全绿
- 真机：设置 → 项目文档 → PRD 顶部 chip 显示 v0.04；更新记录 0.04 那条能点开 PRD 与计划

### 1.7 风险与回滚

| 风险 | 回滚 |
|---|---|
| 文档太长，App 内渲染卡 | 只影响「项目文档」页，回滚 `docs/PRD.md` 一个文件 |
| 版本号写成对不上（build.sh ≠ Manifest） | 版本一致性检查会直接拦下，不出包 |

## 2. v0.03 · 页面切换改回系统默认转场

**目标与不做**：撤掉自定义淡入淡出（真机闪屏），回到系统 Activity 转场；不动底栏对齐。

**功能拆解**：`Design.tab` 去掉 `overridePendingTransition`，也不加 `FLAG_ACTIVITY_NO_ANIMATION`；删除 `res/anim/nc_fade_in.xml`、`nc_fade_out.xml`。

**涉及文件**：`ui/Design.java`、`app/res/anim/`（删除）、`docs/v0.03/`。

**受影响旧功能**：页面切换动效（v0.02 引入），无其他。

**验证**：真机点三个标签，确认切换不闪屏；四道检查全绿。

**风险与回滚**：想回到动画，把两个 alpha 资源加回来并恢复 `overridePendingTransition` 即可。

## 3. v0.02 · 底栏图标对齐 + 切换动画

**目标**：底部三页标签的图标与文字对齐；补回被删掉的点击切换动画。

**功能拆解**：

- 图标统一装进 22dp 方框（`Icons.of(..., 22)`），三个框一样大
- 文字 `setIncludeFontPadding(false)`、`setGravity(CENTER)`、上边距 2dp
- 动画：删掉 `FLAG_ACTIVITY_NO_ANIMATION`，用 180ms 淡入 / 150ms 淡出（v0.03 被撤掉）

**涉及文件**：`ui/Design.java`、`app/res/anim/nc_fade_*`（后删）、`docs/v0.02/`。

**受影响旧功能**：底部三页的导航与选中态。

**验证**：样品页 `preview/tab-preview.html` 先看效果，再出包真机对；卫生检查（方法长度）不受影响。

**风险与回滚**：动画闪屏 → v0.03 改回系统默认（已发生）。

## 4. v0.01 · 重启为「方恒笔记」

**目标**：把 NoteCode 原生版 1.12.1 收敛成一款新软件；功能不减，界面换 Anki 风格，版本号从 0.01 起。

**功能拆解**：

| 项 | 内容 |
|---|---|
| 视觉底座 | `Ui` 调色板换 Anki 白底/蓝强调/三色计数；`round()` 圆角收口 4dp；`glass()`/`background()` 改平涂；`lift()` 置空 |
| 组件 | `Design` 顶栏、标签栏、底部弹层、确认框、空状态重画 |
| 图标 | 新增 `ui/Icons.java`（Canvas 画书架/卡片/齿轮）；`tool/make_icon.py` 生成 5 个密度的桌面图标 |
| 列表 | `EntriesAdapter` 去卡片底与投影；`DocsActivity` 列表改 1px 分隔线；`CardsActivity` 卡组行改三色计数 |
| 公告 | `Changelog` 支持 `@prd` / `@plan`；`ChangelogActivity` 加文档入口与折叠历史块 |
| 文档 | 新建 `native/docs/`（PRD / 计划 / 公告 / v0.01 快照 / history 归档）；`build.sh` 整目录同步 |
| 修复 | `EntriesAdapter` 的 tag 覆盖导致启动闪退 |

**涉及文件**：`ui/Ui.java`、`ui/Design.java`、`ui/Icons.java`、`docs/EntriesAdapter.java`、`docs/DocsActivity.java`、`cards/CardsActivity.java`、`app/res/values/styles.xml`、`settings/ChangelogActivity.java`、`settings/DocViewerActivity.java`、`util/Changelog.java`、`tool/make_icon.py`、`build.sh`、`AndroidManifest.xml`。

**受影响旧功能与隔离**：全部页面配色与间距只改 `Ui`/`Design` 两个文件，出问题回滚这两个文件即可；公告格式向后兼容（无 `@prd` 的旧公告照常显示）。

**验证**：`test/run_all.sh` 190→193 条断言（新增 G34）；`build.sh` 全绿；真机看图标、首页、闪卡、公告。

**风险与回滚**：深色模式看不见字 → 回滚 `Ui.apply()` 深色分支；自绘图标不显示 → 回滚 `Design.bottomNav()` + `Icons.java`。
