# NoteCode 交接摘要（HANDOFF）

> 写于 2026-12-04，v0.4.0+1 已交付并安装到手机。新会话读这一份即可接上，不必翻旧对话。

## 1. 项目是什么

自用「本地优先」笔记 App，把 Notion（多维表格）+ Obsidian（笔记/文件树）+ Anki（闪卡 FSRS）+ 幕布（大纲导图）合在一起。
数据是纯 Markdown，存手机公开目录，电脑 Typora/Obsidian 可直读。
仓库：https://github.com/Yunyan1024/NoteCode.git （公开，master）

## 2. 当前状态：P1–P7 全部完成

| 内容 | 结果 |
|------|------|
| `core/` 纯 Dart 核心包 | ✅ 152 项 `dart test` 全绿，`dart analyze` 0 问题 |
| `app/` Flutter UI 层 | ✅ 13 项 widget 测试 + `flutter analyze` + CI build APK 全绿 |
| 版本 | `v0.4.0+1`（`app/pubspec.yaml`） |
| APK | https://github.com/Yunyan1024/NoteCode/releases/download/apk-latest/notecode.apk （固定链接，push 自动覆盖） |
| 手机安装 | 已下载安装到本机，**待用户手测反馈** |

v0.4.0 新增：思维导图自由画布、自定义本地存储文件夹、设置→更新记录（红点）。

## 3. 硬约束（每次都要记得）

- **本机无法编译 Flutter**：aarch64 proot，官方无 arm64 Linux Flutter，aapt2 只有 x64。UI 只能写代码 → push → GitHub Actions 验证（3–6 分钟）。
- 核心逻辑可本机验证：`/opt/dart-arm64/dart-sdk/bin/dart test`（在 `core/` 下跑）。
- 查 CI 结果：token 在 `/root/.notecode_token`、`/root/.git-credentials`，可
  `curl -H "Authorization: token $T" https://api.github.com/repos/Yunyan1024/NoteCode/actions/runs?per_page=3`
- Dart SDK：`/opt/dart-arm64/dart-sdk/bin/dart`（本机 PATH 默认没有）。

## 4. 目录速查

```
/sdcard/dshGo_App/NoteCode/
├── core/lib/src/        fsrs/ markdown/ models/ storage/ database/ sync/
├── core/test/           152 项测试
├── app/lib/             main.dart app_state.dart theme.dart changelog.dart pages/
├── .github/workflows/build.yml   CI：dart test → flutter analyze → build apk → 发布 apk-latest
├── PRD.md               v1.1 需求（已全部实现）
├── DEVELOPMENT_PLAN.md  P1–P7 计划与验收（已勾完）
└── preview/             UI 原型
```

## 5. 踩过的坑（别重犯）

1. `theme.dart` 的常量不能叫 `dark`/`light`（与 `ThemeData.dark()` 重名），已改名 `darkColors`/`lightColors`。
2. `app/` 没有 `android/` 目录，由 CI 用 `flutter create --platforms=android` 现场生成后再注入权限。
3. `AppState.readPrefs` 必须返回可变副本（`Map.from`），否则改 `const {}` 会崩。
4. 自定义存储根存在 App 私有目录 `getExternalStorageDirectory()/.notecode_root`，`relocateWorkspace` 建 Notes/Databases/Mindmaps 骨架并写探针测可写性。
5. 导图：正文仍是 Markdown 大纲，坐标/颜色/形状存侧车 `.notecode/mindmaps/<name>.json`。
6. 底部面板全要包 `SingleChildScrollView` 防溢出。
7. CI 里 `flutter create` 后 sed 注入 `MANAGE_EXTERNAL_STORAGE`/`INTERNET` 权限与 label=NoteCode。

## 6. 下一步候选（按 PRD 里「暂缓」项排）

1. 用户手测 v0.4.0 报的 bug —— 优先修，修完 push 即可出新 APK。
2. 白板（PRD 标 v1.5 暂缓）。
3. 旧数据迁移（app 私有目录 → 公开目录，第一版特意没做）。
4. 桌面版（代码/数据格式已预留，需 x64 环境）。

## 7. 新会话第一条消息可以这样写

> 读 `/sdcard/dshGo_App/NoteCode/HANDOFF.md`，然后按第 6 节继续。
