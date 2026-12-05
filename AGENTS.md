# NoteCode 项目规则

## 需求台账（必须遵守）

需求与产品决策以 `PRD.md` 为准，需求变更记录在 `REQUIREMENTS.md`（只增不删），
**已有功能清单在 `FEATURES.md`（功能编号 F-xx，只增不删）**。

1. **开工先跑护栏**：任何需求相关改动之前，先跑 `node tool/guard/feature_guard.mjs`，它会告诉你「这次要动的 `F-xx` 被哪些测试守着」；同时读 `FEATURES.md`、`REQUIREMENTS.md` 和 `PRD.md` 对应章节。
2. **只改状态、不删条目**：`REQUIREMENTS.md` 里的需求只能改状态（已上线 / 已下线保留 / 搁置 / 放弃），不能整条删除。
3. **删改需求必须先报备**：任何改动如果会让某条已有需求消失或被替换，必须先向用户贴出：
   - 将删除 / 替换的需求原文
   - 为什么删除
   - 替代方案是什么
   等用户确认后才能动手。
4. **功能只增不减**：`FEATURES.md` 里的功能编号永久保留；新功能只能新增编号，不能顶替旧编号；被替换的功能标记 `🅿️` 并写明替代编号。
5. **收尾更新**：每轮交付完成后，更新 `FEATURES.md`、`REQUIREMENTS.md` 里的状态，并把新需求补进 `PRD.md`。
6. **测试不许放水**：不允许通过删除测试、跳过测试或降低验收标准让测试通过。

## 功能护栏（机器校验，CI 强制）

台账和测试的对应关系在 `guard/coverage.json`，不缩减基线在 `guard/baseline.json`，
脚本是 `tool/guard/feature_guard.mjs`（纯 Node，几秒跑完）。规则细节见 `guard/README.md`。

7. **没有测试的功能不算做完**：新功能必须写行为断言级测试，并在 `guard/coverage.json` 里登记 `F-xx → 测试文件`；只写了 UI 能打开不算。
8. **加功能四步走**：`FEATURES.md` 加编号 → 写测试（测试名带 `[F-xx]`）→ 登记 `coverage.json` → `node tool/guard/feature_guard.mjs --update` 刷基线。
9. **改老功能先看红灯**：先跑护栏拿到受影响编号；老测试红了就是「正在改变老功能」，必须停下来报备，不许改测试迁就代码。
10. **禁止手改基线**：`guard/baseline.json` 只由脚本写；不许用 `--force` 刷基线掩盖缩减；确实测不了的功能写进 `guard/allow-untested.json` 并写清 `why` 和 `plan`。
11. **发版必须写公告**：改 `app/pubspec.yaml` 的版本号时，同期在 `app/lib/changelog.dart` 顶部加一条 `kChangelog`（有测试守着，漏了 CI 会红）。

## 交付节奏（用户 2026-12-05 定的，默认照这个来）

12. **写完先不打包。** 改完代码推上去，只让它跑「验证（测试）」和「打包网页版」（各约 2 分钟）；
    用网页版验收，**不要自动触发 APK 打包**。
    （技术前提：本机是 arm64、没有 Flutter SDK，网页版也得由 CI 编，所以「改完」这一步仍然要 push 一次。）
13. **「打包」是用户说了才做。** 用户明确说「打包 / 出包 / 上传到 git」之后，才做这四件事：
    升 `app/pubspec.yaml` 版本号 → 同条 `kChangelog` 公告 → `node tool/dev/release.mjs` 触发打包 → 把 APK 交给用户。
14. **迭代期间不升版本号、不写公告**，避免为了一次小改动反复出包；版本号只在出包那一刻动。
15. 验证网页版优先用已部署的 https://yunyan1024.github.io/NoteCode/ （或本机 `http://127.0.0.1:8765/NoteCode/`，无痕窗口避开 service worker 缓存）。
