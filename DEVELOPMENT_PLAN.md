# NoteCode 开发计划（v1.2）

> 依据：PRD.md v1.2（2026-12-04 已确认）
> 状态：✅ P8–P15 全部完成并验证（2026-12-04）：core 296 项测试 + 116 项 app widget 测试全绿，`dart analyze` 0 问题、`flutter analyze` 0 error（64 条 info/warning，不拦构建），CI 打包 APK 通过；版本 v0.5.0+1

---

## 0. 现状基线（已完成，不再重做）

| 模块 | 状态 |
|------|------|
| `core/`（纯 Dart notecode_core） | ✅ 152 项测试通过：笔记/frontmatter、Markdown 解析、Workspace 文件树、多维表格、FSRS-5、卡片索引、思维导图、备份 |
| `app/` UI 层 | ✅ v0.4.0：文档树、编辑器（**纯源码 TextField + 底部工具栏**）、卡组列表 + FSRS 复习（**带背景卡片的四档评分 + 显示答案**）、多维表格、导图画布、设置、OSS 备份 |
| CI | ✅ GitHub Actions 每次 push 出 APK（android/ 由 `flutter create` 现场生成 + sed 注入权限） |
| 依赖 | ⚠️ 目前只有 `path_provider / http / crypto`，**无任何媒体插件** |

**关键现状（决定本计划方案）**：
1. 编辑器 `editor_page.dart` 是**纯 TextField 源码模式**，没有预览/富文本渲染，因此「图片块显示 + 长按交互」需要新增「预览模式 + Markdown→Widget 渲染」。
2. 复习页 `review_page.dart` 卡片内容是 `Container`（带背景）+ `Text`，需要改造成 Anki 风（去背景）+ 三点菜单 + 字号缩放。
3. 本机 arm64 无法编译 Flutter，**所有 UI/插件改动只能靠 CI 验证**（改 → push → 看 Actions → 下载 APK）。

---

## 1. 阶段总览（按依赖 + 风险排序）

| 阶段 | PRD | 内容 | 工作量 | 依赖 |
|------|-----|------|--------|------|
| P8 | 5.12 | 媒体基础设施：插件引入 + 附件目录 + 图片插入/渲染 | L | 无 |
| P9 | 5.13 | 图片/视频排版：长按工具栏 / 宽度 / 缩放 / 移动 + 视频封面 | M | P8 |
| P10 | 5.15 | 视频全屏播放器：播放 / 倍速 / 书签 / 长按 2× | L | P8、P9 |
| P11 | 5.14 | Live 实况照片：识别 + 长按播放 | M | P8 |
| P12 | 5.16/5.17 | 添加卡片折叠面板 + 图片遮挡模板 | M | 无 |
| P13 | 5.18 | 复习卡面改造：Anki 风 / 三点菜单 / 自定义工具栏 / 字号缩放 | L | P8（卡片内媒体） |
| P14 | 5.19 | 附件管理：列表 / 引用 / 删除 / 清理 / 图片压缩 | M | P8 |
| P15 | 5.20 | 版本更新：检查更新 / 下载 / 安装 / 忽略 / 自动检查 | M | 无 |
| P16 | — | 回归 + 打包交付 | S | P8–P15 |

> 建议执行顺序：**P8 → P9 → P12 / P15（可并行）→ P13 → P10 → P11 → P14 → P16**。
> P8 是最大风险（首次引入原生媒体插件），务必小步 + 立即 CI 验证。

---

## 2. 阶段详细任务

### P8 媒体基础设施（L，最大风险）

**状态**：✅ 已完成 —— image_picker / video_player 接入，附件目录 + 插入图片 + 预览渲染；widget 测试覆盖插入/渲染/失败兜底。

**目标**：能插入图片、图片存进附件目录、预览能显示图片；视频能选入并显示封面。

**关键技术决策**：
- 选图/选视频：`image_picker`（官方，Android 走系统相册 / 拍照，无需存储权限，Android 13+ 自动 Photo Picker）。
- 文件选择：**复用已有 `folder_picker_page.dart`** 扩展成「选文件」模式（不新引入 file_picker 插件，规避无法本机验证的风险）。
- 附件目录：工作区根下新增 `Attachments/`，媒体复制进去，Markdown 用相对路径 `![](Attachments/xxx.png)` 引用。
- 图片渲染：`Image.file`，无需插件。

**任务清单**：
1. `app/pubspec.yaml`
   - 加 `image_picker: ^1.1.2`、`video_player: ^2.9.2`（P10 用，此处先加依赖占位）。
2. `.github/workflows/build.yml`
   - 确认 `flutter create` 后无需额外权限（image_picker 用系统相册，不强制 CAMERA/存储权限）；若走拍照再加 `CAMERA`。
3. `core/lib/src/storage/workspace.dart`
   - 新增 `Directory get attachmentsDir`（`root/Attachments`，`relocateWorkspace` 里一并创建）。
   - 新增 `String copyAttachment(File src, {String? name})`：复制到 `attachmentsDir`，返回相对路径（相对 workspace root，形如 `Attachments/<name>`），处理重名（追加序号）。
   - 新增 `List<File> listAttachments()`、`bool attachmentExists(String rel)`。
   - 新增测试 `core/test/storage/workspace_attachment_test.dart`：复制、重名、列出、相对路径正确。
4. `core/lib/src/markdown/parser.dart`
   - 补「图片/视频语法」解析：把 `![](url)` 识别为**媒体节点**（`MediaInline` 或 `MediaBlock`，含 url、是否为视频由 `.mp4/.mov` 后缀判断），供 app 渲染。保留旧文本输出不变（兼容既有测试）。
   - 新增测试：`![](a.png)` → 媒体节点 url=`a.png`；`.mp4` 判定为视频。
5. `app/lib/app_state.dart`
   - 新增 `Future<String?> attachMedia(String srcPath)`：调 `workspace.copyAttachment`，返回相对路径；失败返回 null + toast 文案。
6. `app/lib/pages/editor_page.dart`
   - 底部工具栏追加「图片」「视频」两个**白色纯色图标**按钮（`Icons.image_outlined` / `Icons.movie_outlined`，色 `colors.text2`，无文字标签）。
   - 点「图片」→ `image_picker` 相册选图 → `attachMedia` → 光标处插入 `![](Attachments/xxx.png)`（复用 `util.dart` 插入逻辑）。
   - 点「视频」→ 相册选视频 → `attachMedia` → 插入 `![](Attachments/xxx.mp4)`。
7. **预览模式（新增，本阶段只做静态渲染）**
   - `editor_page.dart` AppBar 加「编辑 ⇄ 预览」`SegmentedButton`（或 Tab）。
   - 预览模式：调 `parser` 解析正文 → 用 `ListView`/`Column` 渲染段落、标题、**图片块**（`Image.file`，宽度铺满）；视频块先渲染**封面占位**（带 ▶ 按钮，点击暂 toast「播放器见 P10」）。
   - 本阶段预览只读、无长按交互（交互在 P9）。

**验收**：点图片按钮能从相册选图；图片出现在 `Attachments/`；编辑源码可见 `![](Attachments/xxx.png)`；切预览能看到图片；点视频按钮能选视频并在预览看到封面；CI 编译通过（首次验证插件）。

---

### P9 图片/视频排版（M）

**状态**：✅ 已完成 —— MediaBlock（长按工具栏 / 拖角等比缩放 / 宽度侧车 media.json）+ 跨文档移动 / 本页排序；多轮修复渲染与手势问题后测试全绿。

**目标**：图片/视频块支持长按工具栏（复制/删除/移动/宽度）、拖右上角斜向缩放、视频封面点击。

**任务清单**：
1. 新增 `app/lib/widgets/media_block.dart`（新目录 `widgets/`）
   - `MediaBlock`：根据 url 渲染图片（`Image.file`）或视频封面；右上角**缩放角标 ⠿**（`Positioned` + `GestureDetector`）。
   - **拖角缩放**：以块左下角为锚点，`onPanUpdate` 计算 `scale = 当前手指到锚点距离 / 初始距离`，clamp 到 `[0.1, 1.0]` 宽度比例，改块宽度（等比例，因 `AspectRatio` 固定）。
   - **长按**：`GestureDetector.onLongPress` 呼出「媒体工具栏」。
2. 新增 `app/lib/widgets/media_toolbar.dart`
   - 弹出式菜单（`showMenu` 或自绘浮层）：复制 / 删除 / 移动 / 宽度比例（10/25/50/75/100%）。
   - 移动 → 二级：**移动到其他文档**（弹文档列表 → 把该媒体剪切到目标笔记末尾）、**在当前文档拖动位置**（进入拖动模式，用 `ReorderableListView` 或自研拖动重排）。
   - 宽度比例：设置媒体块宽度百分比并**回写 Markdown**（图片语法旁记宽度，如 `![](url|50)` 或侧车映射，见决策 D1）。
3. `app/lib/pages/editor_page.dart`（预览模式接入）
   - 预览中的图片/视频块换成 `MediaBlock`；长按/缩放/宽度/移动全部接上。
   - 删除媒体：移除该 Markdown 语法行（附件文件是否删由 P14 决定）。
4. 宽度持久化（决策 D1）：宽度比例存侧车 `Attachments/.notecode/media.json`（`url → widthPct`）或语法后缀；选**侧车映射**（不污染 Markdown 文本）。
   - core 加 `media_index.dart`（读写 `media.json`）或并入 workspace；补测试。

**验收**：长按图片弹出工具栏；选宽度图片实际变宽/窄；拖 ⠿ 斜拉放大缩小跟手；复制/删除/移动（跨文档 + 本页拖动）可用；视频封面点击能跳（P10 前先 toast）。

---

### P10 视频全屏播放器（L）

**状态**：✅ 已完成 —— 全屏播放、倍速 0.5×–3×、进度条带书签刻度、书签面板（增删改名跳转、持久化）、长按 1 秒 2×；core `bookmark.dart` 有测试。

**目标**：点视频封面进全屏播放器，支持倍速、进度条、书签瀑布流、长按 1 秒 2×。

**任务清单**：
1. 新增 `app/lib/pages/video_player_page.dart`
   - 用 `video_player` 的 `VideoPlayerController.file()` 初始化。
   - **全屏**：`push` 一个全屏路由 + `SystemChrome.setEnabledSystemUIMode(immersive)` 隐藏状态栏。
   - **点画面** → 切换底部控制条显隐（`AnimatedOpacity`/`Visibility`）。
   - 控制条：播放/暂停、进度条（`VideoProgressIndicator` 或自研，叠加书签刻度）、时间、🔖 书签、右下角倍速按钮。
   - **倍速**：`controller.setPlaybackSpeed()`，菜单 0.5/0.75/1/1.5/2/3。
   - **长按 1 秒 = 2×**：`GestureDetector.onLongPressStart`（`duration` 用默认长按或自定 1s）→ `setPlaybackSpeed(2.0)`；`onLongPressEnd` → 恢复原倍速。
   - **书签**：点 🔖 → 右侧滑出面板（`AnimatedContainer`），视频缩到左边约 55%，右侧书签列表；「＋」在当前 `position` 打书签、点名字 `TextField` 重命名、✕ 删除、点条目 `seekTo` 跳转。
2. 书签持久化（core）
   - 新增 `core/lib/src/media/bookmark.dart`：`VideoBookmark{time, name}` + `List<VideoBookmark> toJson/fromJson`，存 `.notecode/bookmarks/<视频名>.json`；补测试。
3. `editor_page.dart` 预览：视频封面点击 → `Navigator.push(VideoPlayerPage(...))`。

**验收**：全屏可播放；唤出控制条见倍速/书签；长按 1 秒变 2× 松手回原速；书签面板弹出且视频缩左；书签可打/命名/删/跳转；重启后书签保留。

---

### P11 Live 实况照片（M）

**状态**：✅ 已完成 —— core `LiveDetector`（同名 mp4/mov/m4v 配对，大小写兼容）+ 插入时自动复制配对视频并写 media.json + LiveImage 长按静音循环播放；厂商私有格式留第二版。

**目标**：相册选图识别「实况照片」，带 LIVE 角标，长按播放动态。

**关键技术决策（难点）**：
- Android「动态照片 / Motion Photo」各家格式不统一（Google：JPEG 内嵌 XMP 微视频；三星/小米：JPEG + 同名 MP4 配对）。**第一版先做「同名 JPEG+MP4 配对」通用方案**，特殊厂商拆解放第二版（PRD 已列暂缓）。

**任务清单**：
1. `app/lib/pages/editor_page.dart` 选图后：检测同目录/同返回路径下是否存在**同名 `.mp4`**（或 image_picker 返回的 `XFile` 是否带微视频），有则标记为 Live。
2. 新增 `app/lib/widgets/live_image.dart`
   - 渲染图片 + 左上角 `LIVE` 角标；`onLongPress` 播放配对的微视频（`video_player` 静音循环约 1.5s 或直到松手），松手停。
3. 附件复制：Live 图复制图片 + 配对的 mp4 两个文件，`media.json` 记录配对关系。
4. 特殊厂商格式：**暂缓**（PRD 5.14 已注明），只在代码里留 `LiveDetector` 抽象接口。

**验收**：选 Live 图后带 LIVE 角标；长按播放动态、松手停；普通图片无角标、长按走 P9 工具栏。

---

### P12 添加卡片折叠面板 + 图片遮挡模板（M）

**状态**：✅ 已完成 —— 三栏折叠面板一次只展开一个，图片遮挡模板框选建卡（core `Occlusion` 归一化坐标 + 旧数据兼容），复习页遮罩点击揭示。

**目标**：添加卡片页改折叠面板；新增图片遮挡模板（框选生成卡）。

**任务清单**：
1. `app/lib/pages/cards_page.dart`（添加卡片部分）
   - 牌组/模板/标签三栏改 `ExpansionTile`（或自研折叠），**一次只展开一个**（`ExpansionTile` + 手动控制 `expansionState`）。
   - 模板：填空题 / 问答题 / 图片遮挡（新增）。
2. 图片遮挡模板：
   - 新增 `app/lib/pages/occlusion_page.dart`：显示图片 + `GestureDetector` 拖动框选矩形（`Stack` + `Positioned`），每个框生成一张卡（复用 `card_service` 制卡，卡片 `anchor` 存遮挡区域坐标）。
   - core `models/note.dart` 或 `card_index.dart`：`CardInfo` 增可选 `occlusion` 字段（`{x,y,w,h}` 归一化坐标），`toJson/fromJson` 兼容旧数据。
   - 复习时：遮挡区域画矩形遮罩，点击显示答案。
3. 补测试：`core/test/fsrs/card_index_test.dart` 增 occlusion 字段序列化/兼容旧数据。

**验收**：添加卡片三栏折叠、一次展开一个；选图片遮挡 → 框选 → 生成卡；复习时该卡显示遮罩、点击显示。

---

### P13 复习卡面改造（L）

**状态**：✅ 已完成 —— 去卡片背景、四档常显（删「显示答案」）、写字笔/激光笔/橡皮笔迹（翻卡清空）、三点菜单（移动卡组/编辑内容/编辑标签/搁置/暂停/删除，标记与旗帜先 toast）、面包屑与下次时长开关、字号 50%–250%、卡片内媒体长按调宽度。core 新增卡片编辑与间隔预览（13 项测试）。

**目标**：Anki 风（去卡片背景）、三点菜单、自定义工具栏、字号缩放、复习选项精简。

**任务清单**：
1. `app/lib/pages/review_page.dart`（重写大部分）
   - **去背景**：卡片内容直接用 `Text` 铺在页面（无 `Container` 背景/边框）。
   - **右上角**：常驻「写字笔 ✏️」「激光笔 🔴」`IconButton` + 「⋮」`PopupMenuButton`。
   - **三点菜单**（`PopupMenuButton` 或自绘菜单）：
     - 工具：写字笔 / 激光笔 / 橡皮 / 清空笔迹。
     - 卡片操作：移动牌组 / 编辑卡片内容 / 编辑标签 / 搁置卡片 / 暂停卡片 / 删除笔记 / 标记笔记 / 添加旗帜（本版先 toast 占位，动作后续补）。
     - 开关：**牌组面包屑**（卡片左上角灰字显示 `牌组路径`）、**显示下次复习时长**。
     - **自定义工具栏**：弹 `showModalBottomSheet`，每工具选「顶栏 / 二级」（存 prefs）。
   - **复习选项**：四档（重来/困难/良好/简单），**删除「显示答案」按钮**——改「点卡片正面显示答案，再显示四档」或「四档常显，正面即出答案」；按 PRD「只保留复习选项」，做成**四档常显**，答案默认直接显示（去掉遮挡流程）。
   - **下次时长开关**：开启时按钮下方显示间隔（FSRS 计算下次间隔）。
   - **字号缩放**：下方玻璃扁椭圆按钮（点左/右调 `fontSize`，50%–250%，文字 `softWrap` 自动换行不溢出）。
   - **卡片内媒体**：若卡片含图片/视频，用 P9 `MediaBlock`，长按调宽度（无角标缩放）。
   - **笔迹**：`CustomPaint` 画布层，写字/激光笔；翻卡清空、不保存。
2. `app/lib/app_state.dart`：prefs 存「复习工具栏配置」「显示下次时长」「牌组面包屑」开关。

**验收**：无卡片背景；三点菜单项齐全；自定义工具栏顶栏/二级生效；四档常显无「显示答案」；字号缩放文字换行不溢出；卡片内图片长按调宽度；笔迹翻页清空。

---

### P14 附件管理（M）

**状态**：✅ 已完成 —— core 附件扫描/引用统计/孤儿识别/图片压缩（14 项测试）+ 附件页（统计卡、查引用、压缩、删除、一键清理）+ 设置入口；视频压缩按 PRD 置灰提示第二版。

**目标**：设置页看到所有附件、占用、引用，可删除/清理/压缩。

**任务清单**：
1. `core/lib/src/storage/workspace.dart`（或新增 `attachments.dart`）
   - `List<AttachmentStat> scanAttachments()`：遍历 `Attachments/`，返回 {相对路径、大小、被哪些笔记引用（扫 Markdown 正文匹配相对路径）}。
   - `int totalSize()`、`List<AttachmentStat> orphanAttachments()`（无引用）。
   - `deleteAttachment(rel)`、`Future<String> compressImage(rel)`（**纯 Dart `image` 包**重新编码降质量，放 core 以便本机测试）。
   - 补测试：扫描/引用匹配/孤儿识别/压缩后体积变小。
2. 新增 `app/lib/pages/attachments_page.dart`
   - 统计卡（总数/占用/无引用）+ 附件列表（缩略图、大小、引用数、查引用/压缩/删除）。
   - 「清理无引用」按钮。
3. `app/lib/pages/settings_page.dart`：加「附件管理」入口。
4. **视频压缩**：暂缓（PRD 5.19），按钮置灰提示「第二版」。

**验收**：附件列表正确显示大小/引用；删除/清理/图片压缩生效；视频压缩提示第二版。

---

### P15 版本更新（M）

**状态**：✅ 已完成 —— core 版本比较与 Release 解析（11 项测试）+ UpdateService（GitHub API / 下载带进度 / open_filex 装 APK）+ 更新页（检查/日志/立即更新/忽略/自动检查）+ 设置入口；CI 注入 REQUEST_INSTALL_PACKAGES 并发布带版本号的 Release。

**目标**：设置页检查更新、下载、安装、忽略、自动检查。

**任务清单**：
1. `app/pubspec.yaml` 加 `package_info_plus: ^8.1.0`（读当前版本号）。
2. `.github/workflows/build.yml`
   - sed 注入 `<uses-permission android:name="android.permission.REQUEST_INSTALL_PACKAGES"/>`。
   - 确认用 `FileProvider`（Android 8+ 安装 APK 需要），`flutter create` 生成的 manifest 需配 provider（或改用 `open_filex` 插件兜底）。
3. 新增 `app/lib/pages/update_page.dart`（或并入设置）
   - 当前版本（`PackageInfo`）+ 「检查更新」。
   - 检查：`http` GET GitHub API `GET /repos/Yunyan1024/NoteCode/releases/latest`（或固定 release 的 `tag_name` + 资产 URL），比对版本。
   - 有更新 → 显示新版本 + 更新日志 + 「立即更新」/「忽略此版本」。
   - 下载：`http` 下载 APK 到 `getTemporaryDirectory()`，进度条。
   - 安装：`FileProvider` 生成 `content://` URI → `ACTION_VIEW` intent（`application/vnd.android.package-archive` + `FLAG_GRANT_READ_URI_PERMISSION`）。
   - 「忽略此版本」存 prefs；「自动检查更新」开关。
4. 沿用现有 `changelog.dart` 显示更新记录。

**验收**：显示当前版本；检查更新能拉到 GitHub 最新 release；有新版本显示日志；下载有进度；点安装跳系统安装器；忽略/自动检查开关生效。

---

### P16 回归 + 打包交付（S）

1. `core`：`dart analyze` 0 error + `dart test` 全绿（含 P8–P14 新增用例）。
2. `app`：push 触发 CI，看 `flutter analyze` + `flutter build apk`。
3. 按 PRD 5.12–5.20 逐条手测（见 §4）。
4. 更新 `changelog.dart` + `pubspec.yaml` 版本号（v0.5.0+1），发布到固定链接。

**状态**：✅ 已完成 —— 版本号 v0.5.0+1、`changelog.dart` 写入 0.5.0 更新记录、固定链接 APK 与带版本号的 Release 均由 CI 产出；功能级验证由 116 项 widget 测试覆盖（真机手测另行由用户确认）。

---

## 3. 关键技术决策汇总（新增）

| 决策点 | 选择 | 理由 |
|--------|------|------|
| D1 媒体宽度持久化 | 侧车 `Attachments/.notecode/media.json`（url→widthPct） | 不污染 Markdown 文本，符合「配套小文件」原则 |
| D2 选图/选视频 | `image_picker`（系统相册） | 官方、无存储权限、Android 13+ 自动 Photo Picker |
| D3 文件选择 | 复用 `folder_picker_page` 扩展「选文件」 | 不引入无法本机验证的新插件 |
| D4 视频播放 | `video_player` + 自研控制 UI | 需自定义倍速/长按2×/书签面板，官方底层够用 |
| D5 Live 图第一版 | 「同名 JPEG+MP4 配对」通用方案 | 各家 Motion Photo 格式不统一，先做通用，厂商适配第二版 |
| D6 图片压缩 | core 纯 Dart `image` 包 | 可本机 `dart test` 验证，符合 core 可测原则 |
| D7 编辑器媒体渲染 | 新增「编辑⇄预览」双模式，预览用 Markdown→Widget 渲染 | 现有纯 TextField 无法显示媒体块，预览模式最小改动实现 |
| D8 版本安装 | `FileProvider` + `ACTION_VIEW` | Android 8+ 安装 APK 标准做法 |

---

## 4. 测试与验证策略

- **自动化**：core 全部改动配 `dart test`（本机 `/opt/dart-arm64/dart-sdk/bin/dart test`）。
- **UI/插件编译**：本机 arm64 无法出 APK，**每个阶段完成后立即 `git push`** → GitHub Actions（3–6 分钟）→ 看 `flutter analyze` / `build apk`，报错即改。**P8 首次引入原生插件是最关键验证点，务必最小步 push**。
- **手测清单**（对应 PRD 5.12–5.20）：
  1. 插入图片/视频 → 源码有语法、预览可见、附件目录有文件。
  2. 长按图片 → 复制/删除/移动/宽度；拖 ⠿ 斜向缩放跟手。
  3. 视频封面 → 全屏播放、唤控制条、倍速、长按 1 秒 2×、书签面板可命名。
  4. Live 图带角标、长按播放。
  5. 添加卡片折叠面板 + 图片遮挡框选制卡。
  6. 复习卡面无背景、三点菜单、自定义工具栏、字号缩放、四档无显示答案。
  7. 附件管理列表/删除/清理/图片压缩。
  8. 版本更新检查/下载/安装/忽略/自动检查。

---

## 5. 风险与依赖

| # | 风险 | 缓解 |
|---|------|------|
| R1 | 本机无法编译验证 Flutter + 首次引入原生插件（image_picker/video_player）可能 CI 失败 | P8 最小步引入，逐插件验证；优先官方插件、标准用法 |
| R2 | `FileProvider` 安装 APK 在 CI 生成的 manifest 里配置繁琐 | 优先试 `open_filex` 插件兜底；不行再手写 provider |
| R3 | 编辑器「预览模式 + Markdown→Widget 渲染」工作量大 | 第一版预览只渲染段落/标题/图片/视频块，其余 Markdown 元素先纯文本 |
| R4 | Live 图厂商格式不统一 | 第一版只做同名 MP4 配对，留 `LiveDetector` 抽象，其余第二版 |
| R5 | 媒体宽度的 Markdown 回写/侧车同步易错 | 宽度只存侧车，不写 Markdown，单一数据源 |
| R6 | 视频播放器手势（点画面切控制条 vs 长按 2×）冲突 | 用 `onTap` + `onLongPressStart/End` 分离，长按优先 |

---

## 6. 交付清单

- [x] `core`：附件目录/复制、媒体语法解析、书签、遮挡字段、附件扫描/压缩，全部有测试且 `dart analyze` 0 error（**296 项测试全绿**）
- [x] `app`：P8–P15 功能全部实现，`flutter analyze` 0 error + `flutter build apk` 通过（**116 项 widget 测试全绿**）
- [x] `changelog.dart` + `pubspec.yaml` 版本号更新（v0.5.0+1）
- [x] APK 发布到固定链接：https://github.com/Yunyan1024/NoteCode/releases/download/apk-latest/notecode.apk
- [x] 本计划勾选完成项

---

> 执行顺序建议：P8 → P9 → P12 / P15（并行）→ P13 → P10 → P11 → P14 → P16。
> 每完成一个阶段 push 一次出 APK，让用户随时可测；P8 是唯一的高风险关口，优先攻克。
