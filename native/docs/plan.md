# 方恒笔记 开发计划（v0.03）

> 对应 PRD：v0.03　·　状态：已交付　·　更新日期：2026-12-05
> 执行方式：不跑 Gradle，`native/build.sh` 直接 aapt + javac + d8 + apksigner 出包；
> 每一步都要过功能护栏、代码卫生、清单一致性三道机器检查。

## 1. 目标

把 NoteCode 原生版 1.12.1 收敛成「方恒笔记 0.01」这一款新软件：功能不减，
界面从「玻璃设计稿」换成 Anki 那种工具界面，版本号和安装包名重新起。

## 2. 交付物

| 项 | 位置 |
|---|---|
| 安装包 | `FHNote-0.01.apk`（签名与老版本一致，可直接覆盖安装） |
| 本版 PRD 快照 | `assets/docs/v0.01/PRD.md` |
| 本版开发计划快照 | `assets/docs/v0.01/plan.md` |
| 更新记录 | `assets/docs/changelog.md`（0.01 一节 + 历史折叠区） |
| 历史资料 | `assets/docs/history/`（旧更新记录 / 旧 PRD / 旧开发计划） |

## 3. 步骤

**P1 视觉底座**（`ui/Ui.java`、`ui/Design.java`）

- 调色板改 Anki：白底、`#E0E0E0` 分隔线、Anki 蓝 `#1976D2`、三色计数
- `round()` 圆角统一收口到 4dp；`glass()` / `glassCard()` 改平涂 + 1px 边框；
  `background()` 改纯色；`lift()` 改空实现（保留方法名，避免牵动 30 多处调用点）
- 顶栏 / 标签栏 / 底部弹层 / 确认框 / 空状态重画

**P2 图标**（`ui/Icons.java` 新增、`tool/make_icon.py` 新增）

- Canvas 自绘书架 / 卡片 / 齿轮，替掉 `▤ ▦ ⚙` 字符
- 桌面图标用纯标准库生成 5 个密度的书架 PNG（不引入 PIL）

**P3 列表与卡组**

- `EntriesAdapter`：去掉卡片底与投影，改通栏行
- `DocsActivity`：列表改 1px 分隔线、两边不留白
- `CardsActivity`：卡组行右侧改三个带色数字

**P4 更新公告改版**（`util/Changelog.java`、`settings/ChangelogActivity.java`）

- 解析 `@prd` / `@plan` 两类元信息行，旧格式（只有 `- ` 条目）仍然兼容
- 公告卡片底部挂「PRD / 开发计划」入口，点开走 `DocViewerActivity`
- 页面最下面加「历史版本资料」折叠块

**P5 文档与版本**

- 新建 `native/docs/`：本版 PRD、开发计划、更新记录、`v0.01/` 快照、`history/` 归档
- `build.sh` 改为整目录同步文档；版本号 `0.01`；包名 `FHNote-0.01.apk`；
  `versionCode` 从 37 提到 38（覆盖安装不能降级）

**P6 自检**

- 功能护栏（G 编号 ↔ 测试，新增 G34）
- 代码卫生（≤500 行/文件、≤80 行/方法、硬编码中文不增加）
- 清单一致性（16 个 Activity 都能在代码里找到）
- 版本一致性（`build.sh` 与 `AndroidManifest` 都是 0.01）
- 签名校验（SHA-256 `cfe49910…`）

**P7 0.02 返工**

- 底栏：图标固定 22dp 方框、`setIncludeFontPadding(false)`、2dp 间距
- 切换动画：删 `FLAG_ACTIVITY_NO_ANIMATION`，改用 `overridePendingTransition(nc_fade_in, nc_fade_out)`
- 发版规则：每份安装包升一级版本号，`versionCode` 只增不减

**P8 0.03 回滚动画方案**

- 撤掉 `overridePendingTransition`，回到系统默认 Activity 转场（真机不再闪屏）
- 删掉 `res/anim/` 下不再引用的两个 alpha 动画

## 4. 受影响旧功能与隔离

| 受影响 | 处理 |
|---|---|
| 所有页面的配色与间距 | 只改 `Ui` / `Design` 两个文件，页面代码不动，出问题回滚这两个文件即可 |
| 列表行（文档首页） | `EntriesAdapter` 只改外观，tag 复用逻辑一行没动（闪退修复保留） |
| 更新记录页 | 新格式向后兼容：老公告没有 `@prd` 就只显示条目 |
| 设置页里的「更新记录」红点 | 仍读 `Changelog.latest()`，改成 0.01 后一样生效 |

## 5. 验证与回归

- `python3 test/run_all.sh`：190+ 条断言（新增 3 条：公告挂文档 / 无文档不算有 / 旧格式兼容）
- `bash build.sh` 全绿出包
- 真机：装包 → 看图标是书架、首页是白底列表、闪卡页三个彩色数字、
  设置 → 更新记录 → 0.01 能点开 PRD / 开发计划、最下面能展开历史资料

## 6. 风险与回滚

| 风险 | 回滚 |
|---|---|
| 白底 + 深色模式某些页面字看不见 | 回滚 `Ui.apply()` 的深色分支；颜色都集中在那一处 |
| 自绘图标画歪 / 不显示 | 回滚 `Design.bottomNav()` 与 `Icons.java`，恢复字符图标 |
| 覆盖安装失败（版本号降级） | `versionCode` 必须 ≥ 37，本次取 38；不要改小 |
| 公告页解析出错导致白屏 | `Changelog.parse` 空内容返回空列表，页面照常显示空态；回滚只动两个文件 |
