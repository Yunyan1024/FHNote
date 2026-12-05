# NoteCode 开发计划（v1.12）

> 依据：PRD.md v1.12（2026-12-05 已确认）
> 状态：✅ P8–P19 全部完成并交付 v0.6.0+2（core **323** 项测试 + app **150** 项 widget 测试全绿，`dart analyze` 0 问题，CI 验证与打包双绿），见 §7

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

---

# 7. v1.3 增量开发计划（P17–P19，目标 v0.6.0+2）

> 依据 PRD.md v1.3：5.16（添加卡片改造）、5.21（卡片管理器）、6.5（FAB 统一形态）、7.4（闪卡页）、7.9（卡片管理器页）、8（流程 D / F / G）、12（9 条已定决策）。
> 界面基准：`preview/v08-preview.html`（可点交互样品，实现时逐屏对照）。

## 7.0 范围与不做

**做**：
- 闪卡页去掉常驻添加表单与右上角 ＋，改右下角 ＋ FAB + 底部三步菜单（添加卡片 / 新建卡组 / 卡片管理器）。
- 添加卡片改底部弹层：卡组、模板、标签、内容一屏；连续添加；遮挡卡进出框选页。
- 新建卡片管理器页：搜索、四个筛选、详情、七项单张操作、多选批量、空状态。
- 术语统一「卡组」；core 新增可本地测试的卡片查询模块。

**不做（本增量明确排除）**：
- 不改复习页任何交互逻辑（只在文案层面把「移动牌组」改成「移动卡组」）。
- 不做「按创建时间排序」（卡片无该字段，PRD §11 已记开放问题）。
- 不做卡组重命名 / 删除 / 排序 / 子卡组。
- 不做卡片「标记 / 旗帜」（复习页里本来也是占位提示）。
- 不做遮挡卡的「编辑框选」替换（第一版为重新框选 → 生成新卡，旧卡保留由用户删除）。

## 7.1 阶段总览

| 阶段 | PRD | 内容 | 主要文件 | 工作量 | 依赖 | 预估 |
|------|-----|------|----------|--------|------|------|
| P17 | 5.16 / 7.4 / 6.5 | 闪卡页入口改造：FAB + 三步菜单 + 添加卡片弹层 | `app/lib/pages/cards_page.dart`、`app/lib/widgets/add_card_sheet.dart`（新） | M | 无 | 1.5 h |
| P18 | 5.21 / 7.9 | 卡片管理器：core 查询模块 + 页面 + 详情 + 操作 + 批量 | `core/lib/src/fsrs/card_query.dart`（新）、`app/lib/pages/card_manager_page.dart`（新）、`app/lib/widgets/card_detail_sheet.dart`（新）、`app/lib/widgets/card_dialogs.dart`（新） | L | P17 | 3 h |
| P19 | — | 回归 + 版本号 + 更新记录 + APK 交付 | `app/pubspec.yaml`、`app/lib/changelog.dart`、`HANDOFF.md` | S | P17、P18 | 0.5 h |

**执行顺序**：P17-1 → P17-2 → P17-3 → **push#1** → P18-1（core，本地可验）→ **push#2** → P18-2…P18-6 → **push#3** → P18-7 → **push#4** → P19 → **push#5**。

## 7.2 前置准备（开工前必做）

```bash
cd /sdcard/dshGo_App/NoteCode
git status                       # PRD.md、preview/v08-preview.html 已有本地改动
git add -A && git commit -m "docs: PRD v1.3 + 闪卡/管理器交互样品"
cd core && /opt/dart-arm64/dart-sdk/bin/dart analyze && /opt/dart-arm64/dart-sdk/bin/dart test
```

- 基线：core **296** 项测试、`dart analyze` 0 问题；app 116 项 widget 测试（只能 CI 跑）。
- 本机无 Flutter：**app 改动一律 push 后用 `bash /tmp/poll_ci.sh <sha> 900` 等结论**；`verify.yml` 与 `build.yml` 都要绿。
- 分支：直接在 `main` 上小步提交（与 P8–P16 一致），每个任务一个 commit，push 即出 APK。
- 已知踩坑（照做，别再踩）：ListTile 必须包在 `Material(color:)` 里；底部弹层一律包 `SingleChildScrollView`；不要用 `CircularProgressIndicator` 挡异步；长菜单测试要改窗口高度（800×1400）。

## 7.3 P17 闪卡页入口改造（M）

### P17-1 新增「添加卡片」弹层 `app/lib/widgets/add_card_sheet.dart`

对外入口：

```dart
/// 打开添加卡片弹层；返回建卡成功后的提示文案（null = 用户取消）。
/// 遮挡卡：先把弹层关掉，再回调 [onOcclusion] 由页面推框选页。
Future<String?> showAddCardSheet(
  BuildContext context, {
  required AppState state,
  required void Function(String imageUrl, String deck) onOcclusion,
});
```

实现要点：

| 项 | 做法 |
|----|------|
| 承载 | `showModalBottomSheet<String>(isScrollControlled: true, useSafeArea: true, backgroundColor: elev, shape: 顶部圆角 16)` |
| 键盘 | 外层 `Padding(bottom: MediaQuery.of(context).viewInsets.bottom)` + `SingleChildScrollView`（项目约定：弹层一律可滚） |
| 结构 | 拖动条 → 顶部「添加卡片 / 保存到：<卡组> / 完成」→ 卡组 chips（含「＋ 新建」）→ 模板 chips → 内容区 → 标签区 → 主按钮 |
| 内部状态 | `_deck`（默认 `state.cardIndex.deckNames().firstOrNull ?? '默认'`）、`_template`（默认 `kCardTemplates.first`）、`_tags`、四个 `TextEditingController`（cloze / front / back / tag），`dispose` 全部释放 |
| 建卡 | `state.cardService!.createCard(type:…, deck:_deck, source:'手动添加', anchor:…, tags:…)` → `await state.persistCards()` |
| 成功后 | **弹层不关**：清空内容输入；保留卡组 / 模板 / 标签；`toast('已添加 1 张填空题到「X」')`（问答 / 遮挡同理改词） |
| 填空校验 | 空 → `toast('先写点内容')`；不含 `==` → `toast('要用 ==双等号== 标出挖空的部分')` |
| 问答校验 | 正面为空 → `toast('正面不能为空')`；两面都填才建卡，`anchor = nc.joinBasicAnchor(front, back)` |
| 标签 | 输入 + 「加」按钮，去重；chip 上 `onDeleted` 可移除 |
| 新建卡组 | chips 末尾「＋ 新建」→ `promptText(title:'新建卡组')` → `state.createDeck`，空名/重名分别提示，成功后选中新卡组 |
| 遮挡 | 「选一张图片开始框选」→ 附件里筛 `nc.isImagePath` → `SimpleDialog` 选图（无图时 `toast('先去笔记里插入一张图片，再来做遮挡卡')`）→ `Navigator.pop` 关弹层 → `onOcclusion(image, deck)` |
| 完成 | 右上「完成」= `Navigator.pop(ctx)` |

测试用 Key（固定，不许改名）：`add-sheet`、`add-deck-<名>`、`add-new-deck`、`add-template-cloze|basic|occ`、`add-cloze-input`、`add-front-input`、`add-back-input`、`add-tag-input`、`add-tag-confirm`、`add-submit`、`add-done`、`add-pick-image-<url>`。

### P17-2 重写 `app/lib/pages/cards_page.dart`

- 保留：卡组列表 `_DeckCard`、`_createDeck()` 的表单逻辑、空状态、点击进 `ReviewPage`。
- **删除**：`_expandedPanel`、`_template`、`_tags`、`_tagInput`、`_buildAddPanel()`、`_panel()`、`_addCard()`、`_addClozeCard()`、`_addBasicCard()`、`_addOcclusionCards()`、`_addTag()`、`_templateShort` 及 AppBar 的「＋」按钮。
- 新增：

```dart
floatingActionButton: FloatingActionButton(
  key: const Key('cards-fab'),
  onPressed: _showAddMenu,
  child: const Icon(Icons.add),
),
```

- `_showAddMenu()`：`showModalBottomSheet` + `SafeArea`，三个 `ListTile`（各自包在 `Material(color: colors.elev)` 语义内，避免 ink 断言）：
  - `Key('menu-add-card')` 添加卡片 / 「选卡组、模板，写好内容直接建卡」
  - `Key('menu-new-deck')` 新建卡组 / 「按科目或主题分开整理」
  - `Key('menu-manager')` 卡片管理器 / 「搜索、筛选、批量整理全部卡片」
  - 每项 `leading: Icon`、`title: Text`、`subtitle: Text`、`onTap: () => Navigator.pop(ctx, 'add'|'deck'|'manager')`，按返回值分发。
- `_openAddSheet()` → `showAddCardSheet(...)`，拿到文案后 `toast(context, msg)` + `setState(() {})`；`onOcclusion` 里 `Navigator.push(OcclusionPage(imageUrl:, source:'手动添加', deck: deck))`，返回后 `setState`。
- `_openManager()` → `Navigator.push(CardManagerPage(state: widget.state))`，`.then((_) => setState(() {}))`。
- 列表 `padding` 改 `EdgeInsets.fromLTRB(16, 12, 16, 96)`（FAB 不挡最后一行）。
- 空状态文案按 PRD：引导去文档用 `==文字==` 制卡，或「点右下角 + 手动添加」。
- 本页所有 UI 文案统一「卡组」。

### P17-3 测试：迁移 + 新增

- **新增** `app/test/cards_add_sheet_test.dart`（把 `cards_add_panel_test.dart` 的 8 条用例逐条迁移，功能点一条不丢）：

| 原用例（cards_add_panel_test.dart） | 新用例（cards_add_sheet_test.dart） |
|---|---|
| 折叠面板一次只展开一个 | 弹层打开后三块（卡组/模板/标签/内容）同屏可见 |
| 选模板后按钮文案跟着变 | 切模板 → 主按钮「添加问答卡片 / 选一张图片开始框选」 |
| 填空题缺 `==` 提示 | 同（断言 toast + 不建卡） |
| 填空题建卡 | 同（anchor + toast + 输入被清空 + 弹层仍在） |
| 问答正反面进锚点 | 同（`splitBasicAnchor` 断言 front/back） |
| 标签带进新卡 | 同（加 chip → 建卡 → `cards.single.tags == ['英语']`） |
| 图片遮挡无图提示 | 同 |
| 图片遮挡选图进框选页 | 同（选图后断言 `find.byType(OcclusionPage)`） |
| 卡组选中副标题显示已选 | 改成：选卡组 chip → 顶部「保存到：X」更新 + 新卡进该卡组 |

- **重写** `app/test/cards_page_test.dart`：① FAB 存在且 AppBar 无 ＋；② 点 FAB 菜单三项齐全；③ 空状态文案；④ 卡组行统计与点击进复习；⑤ 菜单「新建卡组」建组后出现在列表；⑥ 菜单「卡片管理器」能进 `CardManagerPage`。
- **删除** `app/test/cards_add_panel_test.dart`（用例已迁移，不是砍覆盖）。
- 断言要点：弹层每次打开后 `await tester.pumpAndSettle()`；toast 用 `find.text(...)`；不要在弹层里用 `CircularProgressIndicator`。

### P17-4 术语统一（全仓，1 个 commit）

```bash
grep -rn "牌组" app/lib app/test core/lib core/test
```

- `review_page.dart` 菜单「移动牌组」→「移动卡组」；对应测试字符串同步改。
- `cards_page.dart` 旧折叠面板文案随重写消失；`changelog.dart` 历史条目**不改**（历史记录保留原样）。

### P17-5 验收（DoD）

- [ ] 闪卡页：标题栏无按钮、右下角 ＋、列表不被 FAB 遮挡。
- [ ] ＋ 菜单三项都能进；新建卡组空名/重名提示正确。
- [ ] 添加弹层：四种校验（空内容 / 缺 `==` / 正面空 / 无图片）文案正确；三种模板都能建卡。
- [ ] 建卡后弹层不关、内容清空、卡组数字更新；「完成」退出。
- [ ] `cards_add_sheet_test` 9 条 + `cards_page_test` 6 条全绿（CI `verify.yml`）。
- [ ] push 后 `verify.yml` 绿，`build.yml` 出 APK。

## 7.4 P18 卡片管理器（L）

### P18-1 core 查询模块 `core/lib/src/fsrs/card_query.dart`（本地可验，先做）

```dart
enum CardSortField { due, deck, state, reps }
enum CardStatusFilter { all, suspended, buried }

class CardFilter {
  const CardFilter({
    this.query = '',
    this.deck,
    this.type,
    this.states = const <CardState>{},
    this.status = CardStatusFilter.all,
  });
  final String query;
  final String? deck;
  final CardType? type;
  final Set<CardState> states;   // 空 = 不按状态筛
  final CardStatusFilter status;
}

List<CardInfo> filterCards(Iterable<CardInfo> cards, CardFilter filter, {DateTime? now});
List<CardInfo> sortCards(List<CardInfo> cards, CardSortField field);

String cardSearchText(CardInfo card);   // 内容 + 卡组 + 标签 + 来源，小写
String cardPreviewText(CardInfo card);  // 列表摘要
String cardStateLabel(CardState state); // 新 / 学习 / 复习（relearning 归「学习」）
bool isBuried(CardInfo card, {DateTime? now});
```

规则（写进文档注释 + 测试）：
- `query` 按空格切词，**全部命中**（AND），忽略大小写与空词；命中范围 = `cardSearchText`。
- `cardPreviewText`：`cloze` → `anchor` 原文（保留 `==`，高亮由 UI 做）；`basic` → `splitBasicAnchor(anchor).front`；`occlusion` → `图片遮挡卡 · <图片文件名>`；`anchor` 为空 → `（无内容）`。
- `isBuried`：`buriedUntil != null && buriedUntil.isAfter(now ?? DateTime.now())`。
- `sortCards`：`due` 升序、`due == null` 排最后；`deck` 按名称再按 due；`state` 顺序 `new < learning < relearning < review` 再按 due；`reps` 降序。
- 导出：`core/lib/notecode_core.dart` 加 `export 'src/fsrs/card_query.dart';`。

**测试** `core/test/fsrs/card_query_test.dart`（约 22 条，见 §7.6）。本地必须绿：

```bash
cd core && /opt/dart-arm64/dart-sdk/bin/dart analyze && /opt/dart-arm64/dart-sdk/bin/dart test
```

### P18-2 页面骨架 `app/lib/pages/card_manager_page.dart`

```
CardManagerPage(state)
├─ AppBar：返回 /「卡片管理器」/ TextButton「选择」⇄「完成」
├─ 搜索框（Key('cm-search')，TextEditingController + onChanged → setState）
├─ 筛选行（横向 SingleChildScrollView）：ActionChip ×4
│    Key('cm-filter-deck'|'cm-filter-type'|'cm-filter-state'|'cm-filter-sort')
│    文案「卡组：全部」「模板：全部」「状态：全部」「排序：到期」，非默认时 `selected: true`
├─ 统计行（Key('cm-summary')）：「共 N 张 · 新 x · 学 y · 复 z」或「筛选出 N 张（全部 M 张）」
├─ Expanded：ListView.builder → _CardRow（Key('card-row-<id>')）
└─ 选择模式时 bottomNavigationBar：操作条（Key('cm-selbar')）
```

- 列表数据：`filterCards(state.cardIndex.cards, filter)` → `sortCards(..., field)`（纯同步，数千张也 OK）。
- 行内容：模板图标、`cardPreviewText`、第二行「卡组 · 状态 · 到期」+ 标签、暂停/搁置徽标；暂停/搁置行整体 `opacity 0.6`。
- 到期文案：`due == null` → 「未排」；今天及以前 → 「今天到期」/「逾期 N 天」；以后 → 「N 天后」。放在 `app/lib/util.dart` 或页面私有函数，测试可直接调。
- 点行：选择模式 → 切换选中；否则 → 打开详情弹层。

### P18-3 详情弹层 `app/lib/widgets/card_detail_sheet.dart`

```dart
Future<void> showCardDetailSheet(BuildContext context, {
  required nc.CardInfo card,
  required Future<void> Function() onEditContent,
  required Future<void> Function() onMoveDeck,
  required Future<void> Function() onEditTags,
  required Future<void> Function() onToggleSuspend,
  required Future<void> Function() onToggleBury,
  required Future<void> Function() onOpenSource,
  required Future<void> Function() onDelete,
  required void Function() onRerender,
});
```

- 内容区：cloze 一个块（`==答案==` 用 `TextSpan` 高亮）；basic 两块「正面 / 背面」；occlusion 一块（图片文件名 + 「遮挡区 1 个」）。
- 标签行：只读 chips；统计行：`复习 N 次 · 忘记 M 次 · <到期文案>`；来源行：路径 + `↗`。
- 操作列表（`ListTile`，带 Key）：`detail-edit` / `detail-move` / `detail-tags` / `detail-suspend` / `detail-bury` / `detail-source` / `detail-delete`（危险色）。
- 动作执行后：`Navigator.pop` 关弹层 → 回调 → 页面 `setState` + `persistCards`。

### P18-4 对话框与小工具 `app/lib/widgets/card_dialogs.dart`

| 函数 | 说明 |
|---|---|
| `Future<String?> showDeckPicker(context, {required List<String> decks, String? current, String title})` | 底部弹层选卡组，当前项打勾（Key `deck-pick-<名>`） |
| `Future<String?> showEditCardContent(context, {required nc.CardInfo card})` | cloze：单 `TextField` 校验 `==`；basic：正/背两个 `TextField`（Key `edit-front` / `edit-back`）；返回新 anchor（occ 直接返回 null 走重新框选） |
| `Future<List<String>?> showEditCardTags(context, {required List<String> tags})` | 单输入框，逗号/顿号分隔，留空 = 清空 |
| `Future<bool> confirmDeleteCards(context, {required int count})` | 二次确认，文案「只删卡片，来源笔记不受影响」 |
| `String dueLabel(DateTime? due, {DateTime? now})` | 到期文案，页面与详情共用 |

### P18-5 页面动作接线（全部 `await state.persistCards()` 后 `setState`）

- 编辑内容：cloze → `service.updateAnchor(id, text)`（校验文案同 P17）；basic → `updateAnchor(id, nc.joinBasicAnchor(front, back))`；occ → `toast('遮挡卡请重新框选')` + push `OcclusionPage(imageUrl: card.image!, source: card.source, deck: card.deck)`。
- 改卡组：`service.moveToDeck`；改标签：`service.updateTags`。
- 暂停/恢复：`service.setSuspended(id, !card.suspended)`，toast「已暂停，不进复习」/「已恢复」。
- 搁置/取消：`service.buryCard(id)`（默认明天零点）/ `service.unburyCard(id)`。
- 删除：`confirmDeleteCards` → `service.deleteCard(id)` → toast「已删除 1 张卡片」。
- 打开来源笔记：`state.readNote` 对不存在的文件返回空笔记、**不抛异常**，所以先用 `await state.listNotePaths()` 判存在；存在 → push `EditorPage(state:, notePath: card.source)`；不存在 → `toast('来源笔记不存在')`。
- 多选：`Set<String> _selected`；操作条「已选 N 张 · 改卡组 / 暂停 / 删除 / 取消」；批量改卡组用 `showDeckPicker`，批量暂停/删除循环调用 service；执行完清空选择。
- 空结果：`'没有符合条件的卡片'` + 文字按钮「清除筛选」（重置 query/deck/type/state，保留排序）。

### P18-6 接入闪卡页

`cards_page.dart` 菜单第三项 → `_openManager()`（P17-2 已预留）。

### P18-7 测试 `app/test/card_manager_page_test.dart`（约 19 条，见 §7.6）

- 统一用 `AppState(inMemory: true)` + `await state.init()`，先 `state.cardService!.createCard(...)` 造 6–8 张覆盖三模板 + 暂停 + 搁置。
- 断言持久化：动作后 `await state.persistCards()`（内存模式写 `_files`），用 `state.cardIndex.cards` 断言即可。
- 详情弹层动作后要 `pumpAndSettle` 两次（关弹层 + 刷新）。

### P18-8 验收（DoD）

- [ ] 管理器能从 ＋ 菜单进入、返回闪卡页。
- [ ] 搜索 / 四筛选 / 统计行与样品一致；空结果有「清除筛选」。
- [ ] 三种模板卡片详情渲染正确；七项操作都生效且持久化。
- [ ] 多选批量改卡组 / 暂停 / 删除都生效，删除有确认与张数。
- [ ] `card_query_test` 22 条（本地绿）+ `card_manager_page_test` 19 条（CI 绿）。
- [ ] 不动 `review_page.dart` 交互逻辑（只改一句菜单文案）。

## 7.5 P19 回归与交付（S）

1. `core`：`dart analyze` 0 问题 + `dart test` 全绿（≥318 项）。
2. `app`：CI `verify.yml` 全绿（widget 测试 ≥140 项、`flutter analyze` 0 error）。
3. 版本号：`app/pubspec.yaml` `version: 0.6.0+2`。
4. `app/lib/changelog.dart` 顶部插 `ChangelogEntry(version: '0.6.0', date: '2026-12-04', items: [...])`，6 条：
   - 闪卡页：添加入口收进右下角 ＋（文档页同款），菜单＝添加卡片 / 新建卡组 / 卡片管理器
   - 添加卡片：底部弹层一屏完成（卡组 / 模板 / 标签 / 内容），加完可连续添加，内容清空、「完成」退出
   - 卡片管理器：搜索内容/卡组/标签/来源，卡组 / 模板 / 状态 / 排序四筛选，实时统计
   - 卡片详情：看完整内容与统计，改内容 / 改卡组 / 改标签 / 暂停 / 搁置 / 删除 / 打开来源笔记
   - 批量：右上「选择」多选，批量改卡组 / 暂停 / 删除
   - 术语统一「卡组」，添加卡片不再页面上常驻表单
5. `HANDOFF.md` 更新到 v0.6.0；本计划 §7 勾选；PRD §9 增量条目状态更新。
6. push → `build.yml` 绿 → 从 Release 下载 APK 到 `/sdcard/Download/DSH-Go/notecode-v0.6.0.apk`，核对大小/时间。
7. 交付手测清单（给用户 8 条）：
   1. 闪卡页只有一个 ＋；点开菜单三项都在。
   2. 添加填空 / 问答 / 遮挡各一张，加完弹层还在，能连加。
   3. 新建卡组空名、重名提示；新建后出现在列表与弹层卡组里。
   4. 管理器搜索「闭包」只剩相关卡；清空复原。
   5. 四个筛选各点一遍，统计行跟着变；无结果有「清除筛选」。
   6. 详情里改内容 / 改卡组 / 改标签，返回列表已变。
   7. 暂停与搁置的小标、变淡；恢复后正常。
   8. 多选两张批量删除，确认框显示 2 张。

## 7.6 测试用例清单（本次新增 / 改写）

**core `test/fsrs/card_query_test.dart`（22）**：空 query 全量；命中内容 / 卡组 / 标签 / 来源；大小写不敏感；多词 AND；单卡组过滤；单模板过滤；states 多选；status=suspended；status=buried（含 buriedUntil 已过期不算）；组合过滤；sort due（升序 + null 最后）；sort deck；sort state 顺序；sort reps 降序；preview cloze；preview basic 正面；preview occ 文件名；preview 空 anchor；cardSearchText 四来源齐全；cardStateLabel（含 relearning）；isBuried 边界。

**app `test/cards_add_sheet_test.dart`（9）**：见 P17-3 表格。

**app `test/cards_page_test.dart`（6）**：FAB 存在 / 菜单三项 / 空状态 / 列表与进复习 / 菜单建组 / 菜单进管理器。

**app `test/card_manager_page_test.dart`（19）**：初始列表与统计；搜索命中；清空；空结果 + 清除筛选；卡组筛选；模板筛选；状态筛选（暂停、搁置）；排序（卡组 / 复习次数）；详情 cloze；详情 basic；详情 occ；编辑内容保存；填空缺 `==` 拦截；改卡组；改标签；暂停恢复；搁置取消；删除（取消 / 确认）；多选批量（改卡组 / 暂停 / 删除）；打开来源笔记（存在 / 不存在）。*（按实际合并约 19 条，覆盖点不减少）*

**目标数量**：core 296 → ≥318；app 116 → ≥140。原有测试只增不删（`cards_add_panel_test.dart` 为迁移，用例点全部落到新文件）。

## 7.7 新增技术决策

| 编号 | 决策 | 理由 |
|------|------|------|
| D9 | 添加卡片用 `showModalBottomSheet(isScrollControlled:true)` + `viewInsets.bottom` + `SingleChildScrollView` | 键盘不挡输入框；符合项目约定「弹层一律可滚」 |
| D10 | 搜索 / 筛选 / 排序全部放 core（`card_query.dart`） | 本机无 Flutter，core 能用 `dart test` 全量验证，UI 只做渲染 |
| D11 | 管理器自带对话框，不重构 `review_page.dart` 的动作逻辑 | 复习页有 13 轮回归测试，本增量不改它，降低回归面；重复逻辑后续统一 |
| D12 | 编辑内容只改 `CardInfo.anchor`，不回写来源笔记 | 与 PRD §12 第 6 条一致；`updateAnchor` 现成 |
| D13 | 暂停 / 搁置复用 `CardService.setSuspended / buryCard / unburyCard` | 语义已实现且有测试，不新增字段 |
| D14 | 管理器入口挂 FAB 菜单第三项 | PRD §12 第 8 条；不占顶栏 |
| D15 | 术语统一「卡组」，含复习页菜单文案 | PRD §12 第 9 条 |
| D16 | 遮挡卡预览显示图片文件名，不显示「区域 N」 | `Occlusion` 没有序号字段，按同图顺序推断会因删卡跳号 |

## 7.8 与 PRD 的落地细则（3 条偏差，均为实现可行性）

1. PRD 5.21 的「图片遮挡卡 · 区域 N」→ 实现为「图片遮挡卡 · 图片名」（见 D16）；如需序号，需给 `Occlusion` 加 `index` 字段（另开增量）。
2. 「打开来源笔记」若来源笔记已被删除 → toast「来源笔记不存在」，不重建笔记。
3. 列表性能：第一版用 `ListView.builder` 直接渲染（无分页）；卡片数 >2000 再考虑分页（§11 开放问题）。

## 7.9 风险与回滚

| # | 风险 | 缓解 |
|---|------|------|
| R7 | 底部弹层 + 键盘在真机被挡 | `isScrollControlled` + `viewInsets` 内边距 + 可滚（D9）；CI 出包后手测第 2 条 |
| R8 | widget 测试里弹层动画 / SnackBar 导致 `pumpAndSettle` 超时 | 弹层内容不用 `CircularProgressIndicator`；toast 用 `ScaffoldMessenger`；必要时 `pump(Duration)` 替代 |
| R9 | 旧 `cards_add_panel_test` 与重写页面冲突 | 先迁移用例再删旧文件，一条功能点都不丢；CI 绿了才算完成 |
| R10 | 大量卡片渲染卡顿 | 查询在 core 纯同步 + `ListView.builder`；先按 1000 张目标手测 |
| R11 | 改 `review_page.dart` 文案触发 P13 测试回归 | 只改 1 处菜单字符串 + 同步测试断言；单独 commit，方便 revert |
| R12 | 只在 CI 验证，报错定位慢 | 每步小步 push；core 先本地全绿；CI 失败先下 `actions/runs/<id>/logs` grep 失败用例名 |

## 7.10 交付清单（✅ 已全部完成）

- [x] P17 闪卡页改造完成（FAB + 三步菜单 + 添加弹层），`cards_add_sheet_test` **11** 条 / `cards_page_test` **7** 条绿
- [x] P18 core `card_query.dart` + **27** 条测试，本地 `dart test` 全绿（core 总数 296 → 323）
- [x] P18 卡片管理器页 + 详情 + 7 项操作 + 多选批量，**25** 条 widget 测试绿（app 总数 116 → 150）
- [x] 术语统一「卡组」（lib/test 里 grep 无「牌组」残留，changelog 历史条目保留）
- [x] `pubspec.yaml` 0.6.0+2 + `changelog.dart` 0.6.0 六条 + HANDOFF 更新
- [x] CI `verify.yml` 绿（run 47241783088，commit 8292a94）+ `build.yml` 出 APK
- [ ] 用户手测 8 条（发给用户自测）

**实施备注**：
- FAB 菜单的第三项「卡片管理器」随 P18 一起落地（P17 推送时菜单是两项），避免 P17 引用不存在的页面。
- 实际用例数比计划多：core 27（计划 22）、管理器 25（计划 19）、添加弹层 11（计划 9）。
- 与 PRD 的落地差异按 §7.8 执行：遮挡卡预览显示图片名而不是「区域 N」。

## 7.11 命令速查

```bash
# core（本机可直接跑）
cd /sdcard/dshGo_App/NoteCode/core
/opt/dart-arm64/dart-sdk/bin/dart analyze
/opt/dart-arm64/dart-sdk/bin/dart test

# app（只能靠 CI）
cd /sdcard/dshGo_App/NoteCode && git add -A && git commit -m "P17 …" && git push
bash /tmp/poll_ci.sh $(git rev-parse --short HEAD) 900

# 看失败用例（CI 失败时）
#   gh run view <id> --log-failed  或下载 actions/runs/<id>/logs 的 zip 后 grep "❌\|FAILED"
```

---

## 9. v1.6 开发计划：激光笔轨迹 + 笔宽可调（F-47）

> 依据 `PRD.md` v1.6 §16。样品已确认。状态：待确认后连续实现。

### 9.1 目标与不做

- 目标：激光笔拖动留轨迹（2s、靠宽度消失）、多点独立；写字笔与激光笔粗细可调并持久化；二级菜单按四组重排。
- 不做：不改评分、卡面渲染、字号缩放；不做颜色选择；不改工具栏摆放逻辑。

### 9.2 拆解

| # | 任务 | 文件 |
|---|---|---|
| 1 | 激光点模型（坐标+时间戳）+ Ticker 驱动 | `review_page.dart` |
| 2 | 轮廓生成（法线偏移左右边 + 两端圆头）+ 尾段收细 + 发光层 | `review_page.dart` |
| 3 | 多指独立轨迹（Map<pointerId, List<P>>） | `review_page.dart` |
| 4 | 笔宽偏好 `reviewPenWidth` / `reviewLaserWidth` 读写 | `review_page.dart`（prefs） |
| 5 | 菜单重排为四组 + 两项「粗细」入口 + 底部滑杆弹层 | `review_page.dart` |
| 6 | 测试：轨迹出现、2s 消失、翻卡清空、双指独立、笔宽偏好 | `app/test/review_page_test.dart` |

### 9.3 步序与产出

1. 激光数据结构与 Ticker 生命周期 → 编译通过、空闲停 Ticker
2. 轮廓绘制 → 拖动可见、松手自然消失
3. 多指独立 → 两指互不干扰
4. 笔宽偏好 + 滑杆弹层 → 实时生效、重启保持
5. 菜单四组重排 → 原有项全在
6. 补 5 条测试 → 推 CI 验证；刷 `guard/baseline.json`

### 9.4 受影响旧功能与隔离

| 功能 | 影响 | 风险 |
|---|---|---|
| F-47 复习工具 | 笔迹图层、菜单结构、prefs 字段 | 高（公共工具栏） |
| F-48 复习信息 | 不变，仅回归 | 低 |

隔离：激光逻辑全部在 `case ReviewTool.laser` 分支；写字笔路径只改线宽来源（常量→prefs），默认值与原常量一致。

### 9.5 验证与回归

1. 新用例 5 条全绿；旧复习页用例（写字笔、字号、菜单、评分）继续绿
2. `node tool/guard/feature_guard.mjs` 全绿（用例只增不减）
3. CI 验证绿；真机试：拖动留轨迹、双指画、改笔宽后重启仍保持

### 9.6 风险与回滚

| 风险 | 处理 |
|---|---|
| Ticker 泄漏 / 测试超时 | dispose 停；测试只用 `pump(时长)`，不用 `pumpAndSettle` |
| 每帧重绘影响性能 | 无轨迹且无笔迹时停 Ticker |
| 菜单重排漏项 | 测试断言四个分组标题 + 关键项存在 |
| 回滚 | 单个提交，`git revert` 即回到改动前 |

---

## 10. v1.7 开发计划：Web 版（F-87）

> 依据 `PRD.md` v1.7.1 §17。分支：`feature/web`（已合并回 master）。
> 状态（2026-12-05）：6 步全部完成，网页版已上线 https://yunyan1024.github.io/NoteCode/

### 10.1 目标与不做

- 目标：浏览器打开即用，数据存 localStorage；推送后自动部署 GitHub Pages。
- 不做：同步、PWA 离线、Web 上的多媒体与安装更新。

### 10.2 拆解与顺序

| 步 | 任务 | 产出 |
|---|---|---|
| 1 | core 增加 `WorkspaceBackend` 接口；把 `Workspace` 的 IO 调用改为走后端 | core 编译过，IO 行为不变 |
| 2 | 新增 `IoWorkspaceBackend`（现逻辑）与 `WebWorkspaceBackend`（localStorage） | 两套实现 |
| 3 | `notecode_core.dart` 条件导出，`backup.dart` 在 Web 上不导出 | Web 构建不拉 `dart:io` |
| 4 | app：`app_state.dart` 平台选择后端；`kIsWeb` 隐藏不支持入口（相册/视频/更新/选文件夹/附件/备份） | 网页可跑 |
| 5 | 新增 `web/index.html` 与 `web.yml`（build web → deploy gh-pages） | 固定链接 |
| 6 | 测试与护栏：core 测试全绿；新增 Web 后端单元测试；F-87 用 ciChecks 登记 | CI 双绿 |

### 10.3 受影响旧功能

| 功能 | 影响 | 隔离 |
|---|---|---|
| F-01~F-06 文档首页 | 存储调用改走后端 | 后端默认实现与旧行为逐行对齐 + 回归 |
| F-46~F-49 闪卡复习 | 数据读写路径变化 | 复习页测试必须继续绿 |
| F-81 签名 / F-82 CI | 不动 APK 流水线 | 新流水线独立文件 |
| 现有 524 条测试 | 新增测试只增不减 | `feature_guard` 拦 |

### 10.4 验证

1. `flutter test` 全绿（本机无 Flutter → CI）
2. Web 构建成功并部署，手机浏览器打开可用
3. APK 流水线仍绿，签名指纹不变
4. `feature_guard` 全绿（F-87 登记）

### 10.5 风险与回滚

| 风险 | 处理 |
|---|---|
| 存储抽象改动面大，可能弄坏手机端 | 后端接口只做机械替换；旧测试即回归网；单步提交 |
| localStorage 5MB 上限 | PRD 已写明；写入失败给提示 |
| Web 构建下载依赖慢 | 只有新流水线受影响，不阻塞 APK |
| 回滚 | 逐个提交可 revert；`web.yml` 独立文件，删掉即回到单平台 |

### 10.6 交付结果（2026-12-05）

| 步 | 结果 |
|---|---|
| 1–3 core | `Workspace` 拆出 `workspace_types` + 内存实现；`backup` 拆出 `backup_types` / `backup_web`；条件导出，Web 构建不再拉 `dart:io` |
| 4 app | 新增 `app/lib/platform/` 七个垫片；9 个原 `dart:io` 文件全部改走垫片；`AppState._mem` 统一内存分支；网页版隐藏图片/视频/附件/存储位置/云备份/检查更新 |
| 5 CI | `app/web/` 入口 + `web.yml`（构建 → Pages 部署）；Pages 首次需在仓库设置里开启（Source: GitHub Actions） |
| 6 测试与护栏 | core 新增 11 条 `[F-87]` 用例（共 352）；widget 测试全绿；F-87 登记 + `ciChecks`；基线 540 用例 |
| 验收 | Web 构建 + 部署成功；APK 流水线仍绿；`flutter test` / `feature_guard` 全绿 |

已知坑（下次别再踩）：
1. `flutter build web` 只认 `app/web/`，仓库根的 `web/` 会报 “not configured for the web”。
2. `kIsWeb` 要从 `package:flutter/foundation.dart` 显式导入（`material.dart` 不带出来）。
3. `ui.instantiateImageCodec` 要 `Uint8List`，垫片的 `readBytes` 不能声明成 `List<int>`。
4. Page 部署 404 = 仓库没开 Pages，不是 workflow 写错。

---

## 11. v0.7.0 开发计划：文档页交互重做第一版（F-95 ~ F-99）

> 依据 `PRD.md` v1.8 §18。分支：`feature/docs-page`（不推 master，先用网页版演示）。

### 11.1 目标与不做

- 目标：把「进去 / 建在里面 / 改它 / 排序」这四件事补齐，让文档页能正常用。
- 不做：搜索、自动保存（拆到 v0.7.1 / v0.7.2）；多选批量、拖进文件夹（v0.8.0 待定）。

### 11.2 拆解

| 步 | 任务 | 产出 |
|---|---|---|
| 1 | `AppState` 加「最近动过」：`readRecent` / `touchRecent`（`.notecode/recent.json`），`writeNote` 自动记账 | 排序有数据来源 |
| 2 | `AppState` 加 `readSortMode` / `writeSortMode`（prefs：`auto` / `manual`） | 排序方式可持久 |
| 3 | core 加 `sortEntriesByRecent`（纯函数，3 条测试） | 两端共用排序规则 |
| 4 | 首页改成「目录导航」：`_dir` 当前目录 + 面包屑 + 顶栏返回 + `PopScope` 返回上一层 | F-95 |
| 5 | 子条目复用同一套行组件（含 ⋮ 菜单） | F-98 |
| 6 | 新建落到 `_dir`，菜单顶部显示位置 | F-96 |
| 7 | 排序模式：右上角 ⇅ → `ReorderableDragStartListener`（不用长按）→ 写 `order.json` + `manual` | F-97 |
| 8 | 空状态加「新建笔记」主按钮 | F-99 |
| 9 | 测试与护栏：2 个新测试文件 + 3 条 core + 1 条首页用例；F-03/F-04 移入已替换 | 564 用例 |

### 11.3 受影响旧功能

| 功能 | 影响 | 处理 |
|---|---|---|
| F-03 新建只能在根目录 | **被 F-96 替换** | 已向用户报备并同意；旧用例「新建落到根目录」保留（根目录下行为不变） |
| F-04 长按拖动排序 | **被 F-97 替换** | 旧用例改写成「排序模式下直接拖」，用例数只增不减 |
| F-05 每行 ⋮ | 菜单项不变，扩大到子条目 | 旧断言全部保留 |
| F-01 / F-02 / F-06 / F-07 | 不动 | 旧用例全绿 |

### 11.4 验证

1. core：`dart test` 355 条全绿 + `dart analyze` 无问题（本机已验证）
2. app：`flutter test` 564 条（CI 验证）
3. 网页版演示：https://yunyan1024.github.io/NoteCode/（分支构建）
4. `feature_guard` 全绿（F-95~F-99 登记，F-03/F-04 标 🅿️）

### 11.5 风险与回滚

| 风险 | 处理 |
|---|---|
| 首页从「展开」改「进页面」改变老用户习惯 | 面包屑 + 返回键双通道；数据层一行没动 |
| 默认排序从手排改最近修改导致顺序突变 | `order.json` 非空时仍以手排为准，老用户顺序不变 |
| 拖动在手机上误触 | 只有进排序模式才可拖，平时是普通列表 |
| 回滚 | 单分支单提交，`git revert` 或丢弃分支即回到 v0.6.3 行为 |

---

## 12. v0.7.9 开发计划：融合前置（F-100 ~ F-102）

> 依据 `PRD.md` v1.9 §19 与仓库根 `FUSION.md`。分支：`feature/fusion-prep`（叠在 `feature/docs-page` 上）。

| 步 | 任务 | 产出 |
|---|---|---|
| 1 | core 新增 `fusion_format.dart`：`schema`/`app` 常量的导出与解析、时间格式工具 | F-100 / F-102 |
| 2 | core 解析器支持 `![[路径\|宽度]]`（行内 + 独占一行），`Inline`/`MediaRef` 带宽度 | F-101 |
| 3 | `AppState.buildFusionExport` / `saveFusionExport`：收全部 md + 元数据，写 `Download`（网页版返回 null） | F-100 |
| 4 | 设置 → 存储 → 「导出数据」入口（`supportsFileExport` 控制，网页版隐藏） | F-100 |
| 5 | 冻结文档 `FUSION.md`：格式、时间、媒体、Intent 缺口、已兑现清单 | 交付物 |

验证：core 365 条（本机）、app 565 条（CI）、护栏全绿。
风险：导入侧尚未实现（只做导出）——合并时按 `schema` 分派再补；Intent 未注册，写进 `FUSION.md` §5 作为合并前必做项。

---

## 13. v0.7.1 开发计划：找得到（F-103 ~ F-106）

> 依据 `PRD.md` v1.10.1 §20。分支：`feature/fusion-prep`（叠在 v0.7.0 之上，演示期不推 master）。

| 步 | 任务 | 产出 |
|---|---|---|
| 1 | core 新增 `markdown/search.dart`：标题优先、片段截取、路径解析 | F-103 逻辑层（6 条断言） |
| 2 | 首页加常驻搜索框 + 正文缓存 | F-103 |
| 3 | 类型 chips（全部/笔记/表格/导图），同时作用于目录列表与搜索结果 | F-104 |
| 4 | 最近打开横排（复用 recent.json） | F-105 |
| 5 | app 6 条 widget 断言 + 护栏登记 + 基线 590 | 验收 |
| 6 | 修 v0.7.0 遗漏：`Databases/<名字>/` 文件夹也拆成首页一行（F-106），补 2 条断言 | F-106 |

风险：全库读正文在超大工作区可能卡一下 —— 目前先「只读一次 + 内存过滤」，真慢了再加索引文件。

## 14. v0.7.2 开发计划：写得安心（F-107 ~ F-108）

> 依据 `PRD.md` v1.11 §21。分支：`feature/fusion-prep`。

| 步 | 任务 | 产出 |
|---|---|---|
| 1 | 编辑器加 `_savedText` / `_dirty` / `_saving` / `_saveFailed` 与 600ms 防抖 | F-107 基础 |
| 2 | 兜底：返回（`_saveAndClose`）、切后台（`WidgetsBindingObserver`）、销毁（`dispose` 里 flush） | F-107 |
| 3 | 顶栏状态条（未保存 / 保存中… / 已保存 / 保存失败，失败可点重试） | F-108 |
| 4 | 测试：自动落盘、返回兜底、状态流转、失败重试（4 条）；改写被替换的「不点保存就不落盘」 | 验收 |
| 5 | 台账 + 护栏基线 + 文档同步 | 交付 |

风险：自动保存会在测试里留下 Timer —— 统一在 `dispose` 里 cancel，否则 widget 测试会报
「A Timer is still pending」。

## 15. v1.12 开发计划：更新记录页的文档版本条（F-109）

> 依据 `PRD.md` v1.12 §22。

| 步 | 任务 | 产出 |
|---|---|---|
| 1 | 新增 `app/lib/doc_version.dart`：PRD 读「当前版本」，计划读一级标题里的 `（vX.Y）` | 纯函数 + 断言 |
| 2 | 「更新记录」页顶部加「文档版本」两枚 chip（PRD / 开发计划），点开进阅读页 | F-109 |
| 3 | 读不到时显示「—」，保留底部 F-88 入口不动 | 降级 |
| 4 | 4 条断言（解析 2 种写法、位置在公告之上、点开进阅读页、缺失降级）+ 台账基线 | 验收 |
