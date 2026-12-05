# NoteCode 交接摘要（HANDOFF）

> 写于 2026-12-04。v0.6.0+2（P8–P18 全部完成）。新会话读这一份即可接上，不必翻旧对话。

## 1. 项目是什么

自用「本地优先」笔记 App，把 Notion（多维表格）+ Obsidian（笔记/文件树）+ Anki（闪卡 FSRS）+ 幕布（大纲导图）合在一起。
数据是纯 Markdown，存手机公开目录，电脑 Typora/Obsidian 可直读。
仓库：https://github.com/Yunyan1024/NoteCode.git （公开，master）

## 2. 当前状态：P1–P18 全部完成

| 内容 | 结果 |
|------|------|
| `core/` 纯 Dart 核心包 | ✅ **323 项** `dart test` 全绿，`dart analyze` 0 问题 |
| `app/` Flutter UI 层 | ✅ **150 项** widget 测试全绿；`flutter analyze` 0 error（info/warning 不拦构建） |
| 版本 | `v0.6.0+2`（`app/pubspec.yaml`） |
| APK（固定链接） | https://github.com/Yunyan1024/NoteCode/releases/download/apk-latest/notecode.apk |
| 带版本号的 Release | `v0.6.0`（App 内「设置 → 检查更新」读它），CI 每次打包自动更新 |

v0.6.0（P17–P18）新增：闪卡页添加入口收进右下角 ＋ 二级菜单（添加卡片 / 新建卡组 / 卡片管理器）；添加卡片改底部弹层（卡组 / 模板 / 标签 / 内容一屏、连续添加）；新增卡片管理器（搜索 / 四筛选 / 排序 / 详情 / 改内容·卡组·标签·暂停·搁置·删除·打开来源笔记 / 多选批量）；core 新增 `card_query.dart`（27 项测试，搜索筛选排序全在纯 Dart 层）。

v0.5.0（P8–P15）新增：图片/视频插入与排版（长按工具栏、拖角缩放、宽度侧车）、全屏视频播放器（倍速/书签/长按 2×）、Live 实况照片、图片遮挡卡、卡片折叠面板、复习页 Anki 化改造、附件管理（扫描/引用/压缩/清理）、版本更新（检查/下载/安装/忽略）。

## 3. 硬约束（每次都要记得）

- **APK 签名**：`app/android-keys/notecode-release.jks`（alias `notecode`，口令 `notecode2026`）由 CI 注入到现场生成的 Android 工程里。**这个文件和口令必须一直留着**，换掉就再也覆盖安装不上了；`build.yml` 的「校验 APK 签名」步骤调用 `.github/scripts/verify_signing.py` 把证书 SHA-256 **断言**为 `CF:E4:99:10:21:2E:44:CA:96:51:DD:B0:0E:DE:34:54:7A:BF:87:23:96:3C:9A:92:71:28:D1:5C:79:E6:31:D1`，对不上直接让构建失败（以前只打印指纹，注入失效也能“成功”）。历史上 v0.5.0–v0.6.0 用的是随机 debug 签名，所以从 v0.6.1 起老用户需要**先卸载一次**，之后才能一直覆盖安装。

- **本机无法编译 Flutter**：aarch64 proot，官方无 arm64 Linux Flutter。UI 只能写代码 → push → GitHub Actions 验证（3–6 分钟；新增原生插件后第一次打包会更久）。
- 核心逻辑可本机验证：`cd core && /opt/dart-arm64/dart-sdk/bin/dart test`（296 项，约 1 秒）。
- 查 CI 结果：token 在 `/root/.notecode_token`、`/tmp/ghtok`；`/tmp/poll_ci.sh <sha> 900` 轮询某个提交。
- 拉失败日志：`curl -sL -H "Authorization: Bearer $T" .../actions/runs/<id>/logs -o l.zip` → unzip → grep `❌`。
- Dart SDK：`/opt/dart-arm64/dart-sdk/bin/dart`（PATH 里默认没有）。

## 4. 目录速查

```
/sdcard/dshGo_App/NoteCode/
├── core/lib/src/        fsrs/ markdown/ media/ models/ storage/ database/ sync/ update/
├── core/test/           296 项测试
├── app/lib/             main.dart app_state.dart theme.dart changelog.dart
│   ├── update_service.dart     检查更新/下载/安装
│   ├── video_engine.dart       播放引擎接口 + FileVideoEngine
│   ├── media_picker.dart       相册选图（测试可注入）
│   ├── pages/          docs cards review editor video_player occlusion attachments update settings …
│   └── widgets/        editor_preview media_block media_toolbar live_image
├── .github/workflows/  build.yml（打包 APK + 发 Release）verify.yml（core 测试 + widget 测试 + analyze）
├── PRD.md              v1.2 需求（5.12–5.20 已全部实现）
├── DEVELOPMENT_PLAN.md P8–P16 计划与验收（已全部勾完）
└── preview/            设计稿
```

## 5. 踩过的坑（别重犯）

1. `theme.dart` 的常量不能叫 `dark`/`light`（与 `ThemeData.dark()` 重名），已改名 `darkColors`/`lightColors`。
2. `app/` 没有 `android/` 目录，由 CI 用 `flutter create --platforms=android` 现场生成后再 sed 注入权限（INTERNET / MANAGE_EXTERNAL_STORAGE / REQUEST_INSTALL_PACKAGES）。
3. `AppState.readPrefs` 必须返回可变副本（`Map.from`），否则改 `const {}` 会崩。
4. 自定义存储根存在 App 私有目录 `getExternalStorageDirectory()/.notecode_root`。
5. 导图：正文是 Markdown 大纲，坐标/颜色/形状存侧车 `.notecode/mindmaps/<name>.json`；媒体宽度 / Live 配对存 `.notecode/media.json`；视频书签存 `.notecode/bookmarks.json`。
6. 底部面板 / 弹层全要包 `SingleChildScrollView` 防溢出（倍速菜单踩过）。
7. **ListTile 不能直接放在带背景色的 `Container`/`DecoratedBox` 里**，Flutter 会报 `ListTile background color or ink splashes may be invisible`，要用 `Material(color:)`。
8. 画布类手势（框选）用 `Listener`（原始指针）比 `GestureDetector.onPan*` 稳，没有 18px 触摸容差。
9. widget 测试里 `Image.file` / 真实文件 IO 别指望完成，页面要有 `errorBuilder` 和非阻塞兜底（不要用转圈动画挡着）。
10. 测试窗口默认 800×600，长菜单会被裁掉：需要长菜单的测试把 `tester.view.physicalSize` 调到 800×1400。
11. 内存模式的附件是 `_memoryAttachments`（带 `_memoryAttachmentSizes`），不是 `_files`（那是文档）。
12. CI 的 `flutter analyze` 只记录不拦路；`dart analyze` 是硬门槛（core 必须 0 问题）。

## 6. 下一步候选

1. 用户手测 v0.5.0 报的 bug —— 优先修，修完 push 即可出新 APK（固定链接自动覆盖）。
2. 厂商私有 Live 格式（Google XMP 微视频 / 三星 Motion Photo）。
3. 视频压缩（需系统硬编码，PRD 5.19 已标第二版）。
4. 复习页「标记笔记 / 添加旗帜」的真实动作（现在先 toast 占位）。
5. 白板（PRD 标 v1.5 暂缓）、桌面版。

## 7. 新会话第一条消息可以这样写

> 读 `/sdcard/dshGo_App/NoteCode/HANDOFF.md`，然后按第 6 节继续。

---

## 9. 功能护栏（2026-12-04 夜，防止「加新功能把旧功能改坏」）

### 现在有什么

| 文件 | 作用 |
|---|---|
| `FEATURES.md` | 功能台账，编号 `F-xx` 只增不删；🅿️ 已替换必须写替代编号 |
| `guard/coverage.json` | `F-xx → 守护它的测试文件 / CI 守卫`，每条必须写 `note` |
| `guard/baseline.json` | 自动生成的不缩减基线（测试文件、每文件用例数、每功能的测试） |
| `guard/allow-untested.json` | 暂时没测试的功能，必须写 `why` + `plan`（欠债清单，每次运行都会打印） |
| `tool/guard/feature_guard.mjs` | 纯 Node 校验脚本，几秒跑完，CI 第一步执行 |
| `.githooks/pre-commit` | 提交前跑护栏（`/sdcard` 存不了可执行位，本机用 `git check` 别名） |
| `templates/project-guard/` | 新项目开工模板：`node scaffold.mjs <新项目>` 一次装好全套 |

### 常用命令

```bash
node tool/guard/feature_guard.mjs               # 检查（CI 跑的就是这个）
node tool/guard/feature_guard.mjs --explain F-46 # 看某个功能被哪些用例守着
node tool/guard/feature_guard.mjs --update      # 加了测试后刷基线
git check                                        # 本机等价于 pre-commit（/sdcard 没可执行位）
```

护栏会拦的：功能没登记、测试文件不存在、空测试文件、用例数减少、功能编号消失、
`skip:` / `.only(` / `focusedTest:`、`🅿️` 没写替代编号、台账 `note` 为空。

### 本轮补的测试（10 条，CI 已验证 9 条绿）

- `app/test/changelog_page_test.dart`：更新记录倒序 + 未读红点 + **版本号必须等于 pubspec 版本**（发版漏写公告会红）
- `app/test/settings_theme_test.dart`：主题三态循环 + 每步写 prefs + 深色真的用 darkTheme
- `app/test/editor_make_cards_test.dart`：编辑器 ✨ 一键制卡（F-12）UI 端到端
- `app/test/mindmap_make_cards_test.dart`：导图整图制卡（F-34）UI 端到端

顺带修了一个真 bug：`app/lib/changelog.dart` 停在 0.6.1，0.6.2 发版没写公告，已补。

### 已知欠债：F-32 导图拖拽

widget 测试里拖气泡：模型坐标会变并写进侧车，但屏幕上节点位置不动，断言稳不住。
已在 `guard/allow-untested.json` 记录原因与 plan，**护栏每次运行都会把 F-32 打印出来**。
**待真机确认**：在导图里拖气泡，是气泡跟着走，还是整个画布在平移？
- 只会平移画布 → 真 bug（InteractiveViewer 抢手势），先修产品再补 integration_test
- 气泡能动 → 测试环境问题，按 plan 用 integration_test 补

### 推送到 GitHub：网络被墙时的备用通道

`github.com:443` 在国内网络下经常超时，但 `api.github.com` 往往还通。此时用：

```bash
node tool/dev/api_push.mjs --dry   # 看要推几个提交
node tool/dev/api_push.mjs         # 走 REST API 逐层建 blob/tree/commit，最后更新 master
```

⚠ 这条路会让远端提交 SHA 和本地不同（历史被改写）。网络恢复后收敛一次：

```bash
git fetch origin && git reset --hard origin/master
```

之后继续用普通 `git push`。

## 最近自检（2026-12-05 · v0.6.3 交付 + Web 版上线）

| 受影响功能 | 检查项 | 结果 | 原因 |
|---|---|---|---|
| F-87 Web 版 | 浏览器打开、建笔记、编辑、复习 | 已上线待手测 | web 构建 + Pages 部署绿，链接 https://yunyan1024.github.io/NoteCode/ |
| F-87 Web 版 | 刷新后数据还在（localStorage） | 待手测 | 键前缀 `notecode:v1:`，写入失败会静默降级为内存 |
| F-01~F-06 / F-46~F-49 | 存储调用改走垫片后是否回归 | 通过 | `flutter test` 全绿（CI 验证） |
| F-47 复习工具 | 激光轨迹/多指/笔宽/菜单分组 | 通过 | 沿用 v0.6.3 用例 |
| F-81 固定签名 / F-82 打包 | APK 流水线未受影响 | 通过 | 打包 success，签名校验未改 |
| F-84 功能护栏 | 基线 540 用例，F-87 已登记 | 通过 | `node tool/guard/feature_guard.mjs` 全绿 |

**当前分支与状态**
- `master`：v0.6.3 + Web 版（F-87）已合并推送；APK 在 `/sdcard/Download/DSH-Go/notecode-v0.6.3.apk`
- `feature/web`：内容已全部进 master，可删
- 网页版：`d49f823` 起 Pages 生效；**只改了 .md 的推送不会重建网页版**（`paths-ignore`）

**Web 版实现要点（接手必读）**
1. `core`：`Workspace` 有 IO（`workspace.dart`）和内存（`workspace_memory.dart`）两套同 API 实现，`notecode_core.dart` 用 `dart.library.js_interop` 条件导出；`backup` 同理。
2. `app/lib/platform/`：7 个垫片（`local_fs` / `platform_paths` / `video_source` / `file_opener` / `media_copy` / `local_store` / `caps`），Web 端一律条件导入，`dart:io` 不进 Web 构建。
3. `AppState._mem => inMemory || kIsWeb`：网页版全走内存分支，写 `localStorage`（`notecode:v1:f:<相对路径>` / `notecode:v1:m:<元数据名>`），`init()` 里 `_restoreFromStore()` 读回。
4. 网页版隐藏：插入图片/视频、附件管理、存储位置、云备份、检查更新（`caps.dart` 的四个开关）。
5. `flutter build web` 只认 `app/web/`（不是仓库根 `web/`）；`kIsWeb` 要显式从 `foundation.dart` 导入。

**在途分支（2026-12-05）**
- `feature/docs-page`：文档页重做 v0.7.0 第一版（F-95~F-99，PRD v1.8 §18），**不推 master**
- `feature/fusion-prep`：**当前主线**（v0.7.0 + 融合前置 F-100~F-102 + v0.7.1 F-103~F-106）；
  最新提交 `790bfca`，`verify` 与 `web` 两个 workflow 手动触发后**全绿**（592 用例 / PRD v1.10.1）
- 演示方式：推分支 → 手动触发 `verify.yml` / `web.yml`（`workflow_dispatch` ref=分支），
  Pages 直接出分支构建；APK 流水线只认 master，所以不会出新 APK
- 分支演示前置条件：`github-pages` 环境的部署分支策略要允许 `feature/*`（已加）

**下一步（按顺序）**
1. v0.7.0 演示验收（文件夹子页面 / 面包屑 / 子条目 ⋮ / 新建位置 / 排序模式 / 空首页按钮）
2. v0.7.1 找得到：首页搜索 + 类型筛选 + 最近打开（这版出高保真设计稿）
3. v0.7.2 写得安心：自动保存 + 顶栏保存状态
4. 全部验收后合并 master、一次性升版本号（pubspec + changelog）再推送

**环境提醒**：`git config --local http.proxy` 仍指向 `127.0.0.1:7890`（Clash）。VPN 没开时直连可用，
用 `git -c http.proxy= push ...` 覆盖即可。

## 11. 原生版试验（2026-12-05，已放弃 —— 用户决定）

**结论：放弃原生 Java 版，回到 Flutter。** 原因不是技术不可行，是我自己做砸了：

- 好处确实有：无 Gradle 构建 **3 秒出包**，本机能改能编（`aapt+javac+d8+apksigner`，脚本在 `feature/native-skeleton` 分支的 `native/`）
- 但 **UI 没法对齐**：本机没有模拟器/截图能力，我改了三版渐变一次，用户看到的是「更丑了」
- 12 轮做出 18 个功能块、110 条断言、141 KB APK，**功能都在，但观感不达标 = 用不了**

**处置**：
- 代码全部封存在分支 `feature/native-skeleton`（已推 GitHub），**不合并进 master**
- 工作区回到 `feature/fusion-prep`（Flutter：v0.7.0 文档页重做 + 融合前置）
- `master` 从未被污染，仍是 v0.6.3 + 网页版
- `/sdcard/Download/DSH-Go/notecode-native-*.apk` 是废弃产物，别再装

**教训（下次换栈前先问自己）**：
1. 没有可视化验证手段（模拟器/截屏）时，不要接「UI 还原」类的迁移
2. 性能/出包速度不是唯一指标，「能不能改对」才是

## 12. v0.7.1 交付状态（2026-12-05）

**已完成**（`feature/fusion-prep`，最新 `790bfca`，CI 全绿）
- F-103 首页全文搜索：标题命中优先、正文命中给上下文片段、每条显示所在目录、搜不到有提示；逻辑在 `core/lib/src/markdown/search.dart`
- F-104 类型筛选：全部 / 笔记 / 表格 / 导图，同时作用于目录列表与搜索结果
- F-105 最近打开：首页顶部横排 5 条（`recent.json`），只在根目录 + 未搜索 + 未筛类型时出现；卡片名带 `↩` 前缀，避免与列表标题重复
- **F-106（v0.7.0 遗留 bug）**：真机布局的表格是 `Databases/<名字>/_schema.md`（文件夹 + 侧车），首页扁平化只拆 `.md`，导致**表格在首页从来不可见**、类型筛选点「表格」是空的。已修，两种布局都认

**踩坑（新会话别重犯）**
1. 加常驻搜索框后，文档页有两个 `TextField`，老测试里 7 处 `find.byType(TextField)` 会匹配到两个 → 已改成「弹窗内的输入框」（`find.descendant(of: AlertDialog…)`），断言未改（用户已确认）
2. **本机编不了 Flutter Web**：官方只有 x86_64 的 Linux SDK（`flutter_linux_*-stable.tar.xz`），arm64 proot 没有
3. **不用等 Pages 也能本地试用**：`web.yml` 的 `github-pages` artifact 可以下载解包，
   `python3 -m http.server 8765 --bind 127.0.0.1` 起在 `/tmp/webserve`，目录名要用 `NoteCode`（构建带 `--base-href /NoteCode/`），
   浏览器打开 `http://127.0.0.1:8765/NoteCode/`；改了要换构建，用无痕窗口（service worker 会缓存）

**下一步**
1. 用户手测 v0.7.1（搜索 / 筛选 / 最近打开 / 表格可见）
2. v0.7.2 写得安心：自动保存 + 顶栏保存状态
3. 全部验收后再合并 master、一次性升版本号（pubspec + changelog）

## 13. v0.7.2 正式发布（2026-12-05）

**状态：已合并 master 并发版**，`master` = `b18f1ff`，`version: 0.7.2+6`

| 内容 | 结果 |
|---|---|
| core 测试 | ✅ 371 项 |
| app widget 测试 | ✅ 225 项（含 v0.7.1/v0.7.2 新增 10 项） |
| 功能护栏 | ✅ 67 功能 / 63 有测试 / 4 CI 守卫 / 596 用例 |
| APK | ✅ 60,596,784 字节，签名指纹与固定密钥一致（CF:E4:99:…:31:D1，可覆盖安装） |
| Release | `v0.7.2`（App 内检查更新读它）+ `apk-latest`（固定下载链接） |
| 网页版 | ✅ https://yunyan1024.github.io/NoteCode/ 已部署同版本 |

**这一版给用户的 8 条**（也是 `kChangelog` 的 0.7.2 条）：
文档页重做（子页面 + 面包屑 + 子条目 ⋮ + 新建落当前文件夹）、排序模式、首页搜索、类型筛选、
最近打开、表格在首页可见的修复、编辑器自动保存、顶栏保存状态。

**新功能编号**：F-103 搜索 / F-104 类型筛选 / F-105 最近打开 / F-106 表格文件夹显示 /
F-107 自动保存 / F-108 顶栏保存状态

**v0.7.2 实现要点（下一版别踩）**
1. 自动保存 = 停手 600ms（`_autoSaveDelay`）；`_savedText` 比对，正文没变不写盘
2. 兜底三处：`_saveAndClose`（返回箭头）、`didChangeAppLifecycleState`（paused/inactive）、`dispose` 里的 `_flushSave()`
3. **Timer 必须在 `dispose` 里 cancel**，否则 widget 测试报「A Timer is still pending」
4. 顶栏状态文案：未保存 / 保存中… / 已保存 / 保存失败；失败点状态条重试（`editor-save-status`）
5. v1.4 的「改完不点保存就不落盘」已被替换，对应用例改写为「停手后自动落盘」（PRD §21.3）

**已知取舍**：网页版数据在 `localStorage`，与 APK 工作区不互通；自动保存只保正文，媒体宽度等侧车改动仍按原路径即时写。

## 14. CI 提速与「手动出包」（2026-12-05）

**实测数据（同一份代码，GitHub Actions）**

| 步骤 | 最初 | 只加缓存 | 最终（去掉重复测试 + 闸门） |
|---|---|---|---|
| 安装 Flutter | 42s | 22s | 21s |
| 重跑测试（core+widget+analyze） | 92s | 92s | **0s**（改为查 verify 结果） |
| 构建 release APK | 254s | 199s | **164s** |
| 预热 Gradle（恢复） | — | 15s | 14s |
| Post 保存 Gradle 缓存 | — | 6s | 20s |
| **整趟总计** | **396s** | 357s | **241s（-39%）** |

**做了什么**
1. `gradle/actions/setup-gradle@v6`：缓存 Gradle User Home（依赖 / wrapper 发行版 / transform / 本地 build cache）。
   冷缓存那趟会多花 ~26s 建缓存，属于一次性开销。
2. `flutter build apk --release --target-platform android-arm64`：只编自己手机的架构。
   **APK 从 60.7MB 降到 21.5MB**。将来要装模拟器或老机器就把这参数去掉。
3. Flutter 版本三个 workflow 全部钉死 `3.50.2`：浮动 stable 通道一升级 SDK 缓存全废。升级时改这三处。
4. **打包 APK 只手动触发**（`on:` 只有 `workflow_dispatch`），平时 push 只跑验证 + 网页版（各 ~2 分钟）。
   出包：`node tool/dev/release.mjs`（支持 `--ref` / `--dry-run`）。
5. **打包前不再重跑测试**，改为 `.github/scripts/require_verify_green.py`：查同一 SHA 的 verify 结果，
   成功放行 / 在跑就等（最多 15 分钟）/ 失败直接让打包红。**不重复跑，也发不出没测过的包。**
6. `android/gradle.properties` 加 `org.gradle.caching=true` + `parallel`。
   ⚠️ **别开 `org.gradle.configuration-cache`** —— Flutter 的 Gradle 插件不兼容，实测直接
   "Configuration cache problems found in this build" 构建失败。

**剩下的 164 秒是什么**：Dart AOT 编译 + R8 + Gradle 组装，源码每次变、缓存救不了。
想再快只能换更快的机器（付费 runner / 自己电脑做自托管），或者继续减少打包次数。

## 16. 交付节奏（用户定的，每次都要守）

1. 改完代码 → push（只跑 **验证（测试）+ 打包网页版**，各约 2 分钟，**不出 APK**）
2. 用户用网页版（https://yunyan1024.github.io/NoteCode/ 或本机 8765）验收，提意见 → 回到第 1 步
3. **用户说「打包」之后**才：升版本号 + `kChangelog` 公告 + `node tool/dev/release.mjs` → APK + Release
4. 迭代期间不升版本、不写公告；别为演示/测速反复打包

技术前提：本机 arm64 没有 Flutter SDK，网页版也必须由 CI 编，所以「改完」这一步仍需要 push 一次。
