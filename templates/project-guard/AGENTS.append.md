# 项目规则：需求台账与功能护栏（粘到项目 AGENTS.md 里）

## 一、需求台账（必须遵守）

需求与产品决策以 `PRD.md` 为准，需求变更记录在 `REQUIREMENTS.md`（只增不删），
**已有功能清单在 `FEATURES.md`（编号 `F-xx`，只增不删）**，功能与测试的对应关系在 `guard/coverage.json`。

1. **开工先跑护栏**：任何需求相关改动之前，先跑 `node tool/guard/feature_guard.mjs`，看清要动的 `F-xx` 被哪些测试守着。
2. **只改状态、不删条目**：需求只能改状态（已上线 / 已下线保留 / 搁置 / 放弃），不能整条删除。
3. **删改需求必须先报备**：任何会让某个 `F-xx` 消失或行为变样的改动，必须先向用户贴出：
   - 受影响的功能编号 + 原文
   - 为什么要改
   - 改成什么 / 替代方案
   等用户确认后才能动手。
4. **功能只增不减**：`F-xx` 永久保留，新功能只能新增编号；被替换的标 `🅿️` 并写明替代编号。
5. **没有测试的功能不算做完**：新功能必须带测试，并登记进 `guard/coverage.json`；测试要有行为断言。
6. **测试不许放水**：不允许删除测试、跳过测试、降低断言强度、或用 `--force` 刷基线来让红的变绿。
7. **收尾**：每轮交付后更新 `FEATURES.md` / `REQUIREMENTS.md` 状态、补 `PRD.md` 变更说明、刷新 `guard/baseline.json`。

## 二、护栏命令

```bash
node tool/guard/feature_guard.mjs            # 检查
node tool/guard/feature_guard.mjs --update   # 通过后刷新基线
```

## 三、禁止事项

- 禁止为了让 CI 变绿而删除 / 注释 / 跳过测试。
- 禁止手工修改 `guard/baseline.json`（它只由脚本写）。
- 禁止把「暂时没测」当默认状态；真要留债，写进 `guard/allow-untested.json` 并写清 `why` 和 `plan`。
