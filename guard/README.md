# 功能护栏（guard）

> 一句话：**每个 ✅ 在用的功能，都必须有一条会失败的测试守着；测试和功能都只能增、不能减。**
> 人和文档会忘事，机器不会。这里就是那台机器。

## 为什么要有它

每次加新功能时最常见的翻车方式是：改着改着把老功能的某个行为改了 / 删了，测试也没覆盖到，
等用户某天用到了才发现。文档（`FEATURES.md`）只能证明「曾经有」，不能证明「现在还能用」。

所以这里把三层绑死：

| 层 | 文件 | 谁校对 |
|---|---|---|
| 功能台账 | `FEATURES.md`（F-xx） | 人写，脚本读 |
| 覆盖台账 | `guard/coverage.json`（F-xx → 测试文件） | 人写，脚本校验 |
| 不缩减基线 | `guard/baseline.json`（自动生成） | 脚本写，脚本校验 |

`tool/guard/feature_guard.mjs` 每次 push 先跑，任何一条不满足直接红，APK 出不来。

## 它检查什么

1. **台账一致**：`FEATURES.md` 里每个 ✅ `F-xx` 都必须在 `coverage.json` 里登记；新增功能不登记 → 红。
2. **覆盖落地**：登记的测试文件必须真实存在，且文件里真的有 `test(` / `testWidgets(` 用例（空壳文件糊不过去）。
3. **不许缩减**：基线里记录过的测试文件、每个文件的用例数、每个功能的测试，只能增不能减。删一个测试 → 红。
4. **替换完整性**：🅿️ 已替换的编号必须写「被谁替代」，且替代编号真实存在；一个编号不能同时「在用」和「已替换」。
5. **不许假装有测试**：任何测试文件里出现 `skip:` / `.only(` / `focusedTest:` 直接红——跳过测试等于把护栏拆了。
6. **台账要写清楚**：`coverage.json` 每条必须有 `note`（说明这些测试守的是什么），空着算没登记。

## 怎么用

```bash
# 检查（CI 跑的就是这个）
node tool/guard/feature_guard.mjs

# 查某个功能被哪些测试守着（改老功能之前先跑这个）
node tool/guard/feature_guard.mjs --explain F-21

# 加了新测试 / 新功能，检查通过后刷新基线
node tool/guard/feature_guard.mjs --update
```

## 有些功能没法用 dart 测试测怎么办

比如「固定签名」（靠 CI 脚本比对证书指纹）和「CI 串联跑测试」（靠 workflow 本身）。
这类在 `coverage.json` 里写 `ciChecks`，让脚本去检查文件里必须有某些关键内容：

```json
"F-81": {
  "ciChecks": [
    { "file": "app/android-keys/notecode-release.jks", "mustExist": true },
    { "file": ".github/scripts/verify_signing.py", "mustContain": ["EXPECTED_SHA256"] },
    { "file": ".github/workflows/build.yml", "mustContain": ["inject_signing.py", "verify_signing.py"] }
  ]
}
```

有人把「校验签名」这一步从 workflow 里删掉 → 护栏立刻红。这比写个假测试诚实。

本机没装 Node 也没关系——CI 会跑。想本地跑，`apt-get install -y nodejs` 即可。

## 本机提交钩子（断网也拦得住）

CI 在 GitHub 上，断网时看不到结果。所以仓库里带了 `.githooks/pre-commit`：`git commit` 前就跑一次护栏。

```bash
# 每个 clone 装一次
git config core.hooksPath .githooks
```

装好后删测试、删功能、新功能漏登记，**提交那一步就失败**，不用等 CI。
真需要临时跳过：`git commit --no-verify`（会用红字写进历史，慎用）。

> 手机上的限制：`/sdcard` 是 exFAT/FUSE，**存不了可执行位**，所以钩子在这台手机上不会自动执行
> （`git` 会提示 hook ignored）。本机用别名代替：
>
> ```bash
> git config --local alias.check '!sh .githooks/pre-commit'
> git check      # 提交前手动跑，效果一样
> ```
>
> 在 PC / CI / 正常文件系统里 clone，钩子本身就是可执行的，不用别名。

## 加新功能的标准动作（顺序不能反）

1. `FEATURES.md` 末尾加新编号 `F-84`，状态 ✅。
2. `app/test/` 或 `core/test/` 里写测试，测试名里带上 `[F-84]`。
3. `guard/coverage.json` 里登记 `"F-84": { "files": ["app/test/xxx_test.dart"], "note": "守的是什么" }`。
4. `node tool/guard/feature_guard.mjs --update` 刷新基线。
5. 提交。CI 绿了才算完。

## 改老功能的标准动作

1. 先跑 `node tool/guard/feature_guard.mjs`，看这个 `F-xx` 被哪些测试守着。
2. 跑那些测试。**测试红了** = 你正在改变老功能，不是「顺手优化」。
3. 在对话里贴出：影响哪个编号 / 原来什么行为 / 改成什么 / 谁替代 → 等用户同意。
4. 同意后再改：更新 `FEATURES.md`（旧编号标 🅿️ + 替代编号）、`coverage.json`、基线。

## 暂时没法测的功能

写进 `guard/allow-untested.json`，必须写 `why`（为什么现在测不了）和 `plan`（什么时候补）。
这个文件越长，护栏越虚——它是欠债清单，不是豁免清单。

## 现在的欠债

`coverage.json` 里的盲区会由脚本列出来。补一个删一个，不许只加不还。
