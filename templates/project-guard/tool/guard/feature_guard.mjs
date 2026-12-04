#!/usr/bin/env node
// 功能护栏（feature guard）
//
// 职责：把「FEATURES.md 里的功能编号」和「真实存在的测试」绑死，让「新功能把旧功能改坏 / 测试被悄悄删掉」变成 CI 红灯，而不是等用户某天发现。
//
// 四项检查：
//   1. 台账一致：FEATURES.md 里每个 ✅ 在用 的 F-xx，都必须在 guard/coverage.json 里有登记
//   2. 覆盖落地：登记了的测试文件必须真实存在，且文件里真的有 test/testWidgets 用例
//   3. 不缩减：guard/baseline.json 记录过的测试文件、每个文件的用例数、每个功能的测试，只能增不能减
//   4. 替换完整性：🅿️ 已替换 的编号必须写明「被谁替代」，且替代编号真实存在
//
// 用法：
//   node tool/guard/feature_guard.mjs            # 只检查，失败退出码 1
//   node tool/guard/feature_guard.mjs --update   # 检查通过后刷新基线（发现缩减会拒绝写入）
//   node tool/guard/feature_guard.mjs --update --force  # 明知缩减仍要写基线（需要充足理由）

import { readFileSync, writeFileSync, existsSync, readdirSync, statSync } from 'node:fs';
import path from 'node:path';

const HERE = path.dirname(new URL(import.meta.url).pathname);
const ROOT = path.resolve(HERE, '../..');
const PROJECT = path.basename(ROOT);

const FEATURES_MD = path.join(ROOT, 'FEATURES.md');
const COVERAGE = path.join(ROOT, 'guard/coverage.json');
const BASELINE = path.join(ROOT, 'guard/baseline.json');
const ALLOW = path.join(ROOT, 'guard/allow-untested.json');
const CONFIG = path.join(ROOT, 'guard/config.json');

const argv = process.argv.slice(2);
const UPDATE = argv.includes('--update');
const FORCE = argv.includes('--force');

const explainIdx = argv.indexOf('--explain');
const EXPLAIN = explainIdx >= 0 ? argv[explainIdx + 1] : null;

const problems = [];
const notes = [];
const fail = (msg) => problems.push(msg);

function read(file) {
  return readFileSync(file, 'utf8');
}

function readJson(file, fallback) {
  if (!existsSync(file)) return fallback;
  try {
    return JSON.parse(read(file));
  } catch (e) {
    fail(`JSON 解析失败：${path.relative(ROOT, file)} —— ${e.message}`);
    return fallback;
  }
}

// ---------- 解析 FEATURES.md ----------

function parseFeatures(md) {
  // 按二级标题切段
  const sections = {};
  let current = '';
  for (const line of md.split(/\r?\n/)) {
    const h2 = line.match(/^##\s+(.*)$/);
    if (h2) {
      current = h2[1];
      sections[current] = [];
      continue;
    }
    if (current) sections[current].push(line);
  }

  const pick = (keyword) => {
    const key = Object.keys(sections).find((k) => k.includes(keyword));
    return key ? sections[key] : [];
  };

  const idRe = /^\|\s*(F-\d+)\s*\|\s*([^|]*?)\s*\|/;

  const active = [];
  for (const line of pick('现有功能')) {
    const m = line.match(idRe);
    if (m) active.push({ id: m[1], name: m[2] });
  }

  const replaced = [];
  for (const line of pick('替换') || []) {
    const m = line.match(idRe);
    if (!m) continue;
    const cols = line.split('|').map((s) => s.trim());
    // | 编号 | 原功能 | 现在被谁替代 | 原因 |
    const repl = (cols[3] || '').match(/F-\d+/g) || [];
    replaced.push({ id: m[1], name: m[2], replacements: [...new Set(repl)] });
  }

  const deferred = [];
  for (const line of pick('暂缓')) {
    const m = line.match(/^\|\s*(D-\d+)\s*\|\s*([^|]*?)\s*\|/);
    if (m) deferred.push({ id: m[1], name: m[2] });
  }

  return { active, replaced, deferred };
}

// ---------- 扫描测试 ----------

const CASE_RE = /^[ \t]*(?:testWidgets|test)\s*\(/gm;

function countCases(file) {
  const src = read(file);
  return (src.match(CASE_RE) || []).length;
}

// 提取用例名：支持 '...' 与 "..." 两种引号，取第一个参数
function caseNames(file) {
  const src = read(file);
  const re = /^[ \t]*(?:testWidgets|test)\s*\(\s*(?:'([^']*)'|"([^"]*)")/gm;
  const out = [];
  let m;
  while ((m = re.exec(src))) out.push(m[1] ?? m[2]);
  return out;
}

function listTestFiles() {
  const out = [];
  for (const dir of TEST_DIRS) {
    const abs = path.join(ROOT, dir);
    if (!existsSync(abs)) continue;
    const walk = (d) => {
      for (const entry of readdirSync(d)) {
        const p = path.join(d, entry);
        const st = statSync(p);
        if (st.isDirectory()) walk(p);
        else if (entry.endsWith(TEST_SUFFIX)) out.push(path.relative(ROOT, p).split(path.sep).join('/'));
      }
    };
    walk(abs);
  }
  return out.sort();
}

// 去掉注释和字符串字面量，避免把测试数据里的 "skip: false" 误判成真的跳过
function stripCode(src) {
  const out = [];
  let i = 0;
  const n = src.length;
  while (i < n) {
    const c = src[i];
    if (c === '/' && src[i + 1] === '/') {
      const j = src.indexOf('\n', i);
      i = j < 0 ? n : j;
      continue;
    }
    if (c === '/' && src[i + 1] === '*') {
      const j = src.indexOf('*/', i + 2);
      i = j < 0 ? n : j + 2;
      continue;
    }
    const raw = (c === 'r' || c === 'R') && (src[i + 1] === "'" || src[i + 1] === '"');
    const q0 = raw ? i + 1 : i;
    const q = src[q0];
    if (q === "'" || q === '"') {
      const triple = src.startsWith(q.repeat(3), q0);
      const close = triple ? q.repeat(3) : q;
      let j = q0 + close.length;
      while (j < n) {
        if (!raw && src[j] === '\\') {
          j += 2;
          continue;
        }
        if (src.startsWith(close, j)) {
          j += close.length;
          break;
        }
        j++;
      }
      i = j;
      continue;
    }
    out.push(c);
    i++;
  }
  return out.join('');
}

// 测试被悄悄「跳过 / 独跑」是护栏最大的绕过口子：用例数不变，但根本没跑。
function checkSkipped(file) {
  const src = stripCode(read(file));
  const hits = [];
  if (/\bskip\s*:/.test(src)) hits.push('skip:');
  if (/\.only\s*\(/.test(src)) hits.push('.only(');
  if (/\bfocusedTest\s*:/.test(src)) hits.push('focusedTest:');
  return hits;
}

// ---------- CI 守卫（不是测试，但同样由脚本机器校验） ----------

// entry.ciChecks 例：[{ file: '.github/workflows/verify.yml', mustContain: ['dart test'] }]
// 用于「这个功能的正确性由 CI 脚本保证，不是 dart 测试能覆盖的」的情况（固定签名、CI 串联）。
function checkCi(feature, checks) {
  const bad = [];
  for (const c of checks) {
    const abs = path.join(ROOT, c.file);
    if (!existsSync(abs)) {
      bad.push(`缺少文件 ${c.file}`);
      continue;
    }
    if (Array.isArray(c.mustContain) && c.mustContain.length) {
      const src = read(abs);
      const missing = c.mustContain.filter((k) => !src.includes(k));
      if (missing.length) bad.push(`${c.file} 里找不到：${missing.map((m) => `「${m}」`).join('、')}`);
    }
  }
  if (bad.length) {
    for (const b of bad) fail(`[CI 守卫失效] ${feature.id} ${feature.name} —— ${b}`);
    return false;
  }
  return true;
}

// ---------- 主流程 ----------

const md = read(FEATURES_MD);
const { active, replaced, deferred } = parseFeatures(md);

if (active.length === 0) fail('FEATURES.md 里没解析到任何 ✅ 在用 的功能编号，检查表格格式。');

const config = readJson(CONFIG, {});
const TEST_DIRS = config.testDirs || ['test', 'app/test', 'core/test'];
const TEST_SUFFIX = config.testFileSuffix || '_test.dart';

const coverage = readJson(COVERAGE, { features: {} });
const allow = readJson(ALLOW, {});
const baseline = readJson(BASELINE, null);
const files = listTestFiles();
const counts = Object.fromEntries(files.map((f) => [f, countCases(path.join(ROOT, f))]));

const activeIds = active.map((f) => f.id);
const activeSet = new Set(activeIds);

// 1 + 2：台账一致 + 覆盖落地
const covered = [];
const ciGuarded = [];
const untested = [];
for (const f of active) {
  const entry = coverage.features?.[f.id];
  if (!entry) {
    fail(`[台账缺登记] ${f.id} ${f.name} —— guard/coverage.json 里没有这个编号，新增功能必须补测试并登记`);
    continue;
  }
  if (!String(entry.note || '').trim()) {
    fail(`[台账不完整] ${f.id} ${f.name} —— guard/coverage.json 里 note 为空，必须写一句「这些测试守的是什么」`);
  }
  const list = Array.isArray(entry.files) ? entry.files : [];
  const missingFile = list.filter((p) => !counts[p]);
  for (const p of missingFile) {
    if (!files.includes(p)) fail(`[文件不存在] ${f.id} 登记的测试文件找不到：${p}`);
    else fail(`[空测试文件] ${f.id} 登记的 ${p} 里没有任何 test/testWidgets 用例`);
  }
  const ok = list.filter((p) => counts[p]);

  const ciList = Array.isArray(entry.ciChecks) ? entry.ciChecks : [];
  const ciOk = ciList.length > 0 && checkCi(f, ciList) && ok.length === 0;

  if (ok.length > 0) {
    covered.push(f);
  } else if (ciOk) {
    ciGuarded.push(f);
  } else {
    untested.push(f);
    if (!allow[f.id] || !String(allow[f.id].why || '').trim()) {
      fail(`[无测试守护] ${f.id} ${f.name} —— 没有任何测试或 CI 守卫；要么补测试，要么在 guard/allow-untested.json 写明 why 和计划`);
    }
  }
}

// 跳过 / 独跑 = 假装有测试，直接红
for (const file of files) {
  const hits = checkSkipped(file);
  if (hits.length) fail(`[跳过测试] ${file} 里出现 ${hits.join('、')} —— 不许用跳过/独跑让护栏和 CI 变绿`);
}

// 台账里登记了 FEATURES.md 里没有的编号 → 过期条目
for (const id of Object.keys(coverage.features || {})) {
  if (!activeSet.has(id)) fail(`[过期条目] guard/coverage.json 里的 ${id} 在 FEATURES.md 里不是 ✅ 在用 状态`);
}

// 4：替换完整性
const allKnown = new Set([...activeIds, ...replaced.map((r) => r.id)]);
for (const r of replaced) {
  if (r.replacements.length === 0) fail(`[替换未写明] ${r.id} ${r.name} —— 「现在被谁替代」一栏没有写 F-xx 编号`);
  for (const rep of r.replacements) {
    if (!allKnown.has(rep)) fail(`[替换指向不存在] ${r.id} 指向 ${rep}，但 FEATURES.md 里没有这个编号`);
  }
}
for (const id of activeSet) {
  if (replaced.some((r) => r.id === id)) fail(`[状态冲突] ${id} 同时出现在「在用」和「已替换」里`);
}

// 3：基线不缩减
const shrink = [];
if (baseline) {
  for (const id of Object.keys(baseline.features || {})) {
    if (!activeSet.has(id)) {
      shrink.push(`功能 ${id} 从「在用」清单里消失了`);
      continue;
    }
    const before = baseline.features[id] || [];
    const now = new Set((coverage.features?.[id]?.files) || []);
    for (const p of before) {
      if (!now.has(p)) shrink.push(`${id} 不再登记测试文件 ${p}`);
    }
    const ciBefore = baseline.ciFiles?.[id] || [];
    const ciNow = new Set(((coverage.features?.[id]?.ciChecks) || []).map((c) => c.file));
    for (const p of ciBefore) {
      if (!ciNow.has(p)) shrink.push(`${id} 不再由 ${p} 守卫`);
    }
  }
  for (const [file, n] of Object.entries(baseline.testFiles || {})) {
    if (!(file in counts)) shrink.push(`测试文件被删除：${file}`);
    else if (counts[file] < n) shrink.push(`${file} 的用例数从 ${n} 降到 ${counts[file]}`);
  }
  let added = 0;
  for (const p of files) {
    if (!(p in (baseline.testFiles || {}))) {
      notes.push(`新增测试文件：${p}`);
      added += counts[p];
    } else if (counts[p] > baseline.testFiles[p]) {
      added += counts[p] - baseline.testFiles[p];
    }
  }
  if (added > 0) notes.push(`基线落后 ${added} 条用例：记得 node tool/guard/feature_guard.mjs --update`);
} else if (!UPDATE) {
  notes.push('还没有 guard/baseline.json，先跑一次 --update 生成基线');
}

for (const s of shrink) fail(`[缩减] ${s} —— 删测试/删功能必须走用户确认，不能静默通过`);

// ---------- --explain：某个编号被哪些测试守着 ----------

if (EXPLAIN) {
  const f = active.find((x) => x.id === EXPLAIN);
  if (!f) {
    console.log(`${EXPLAIN} 不在「✅ 在用」清单里（拼错了？或已被替换）`);
    process.exit(1);
  }
  const list = coverage.features?.[EXPLAIN]?.files ?? [];
  console.log(`${EXPLAIN} ${f.name}`);
  console.log(`说明：${coverage.features?.[EXPLAIN]?.note ?? '（未登记）'}`);
  if (!list.length) console.log('  ⚠ 没有测试守着这个功能');
  for (const p of list) {
    if (!counts[p]) {
      console.log(`  ✗ ${p}（文件不存在或没有用例）`);
      continue;
    }
    console.log(`  ${p} —— ${counts[p]} 条`);
    for (const name of caseNames(path.join(ROOT, p))) console.log(`    · ${name}`);
  }
  console.log('');
}

// ---------- 报告 ----------

const totalCases = Object.values(counts).reduce((a, b) => a + b, 0);
const lines = [];
lines.push(`功能护栏 · ${PROJECT}`);
lines.push(
  `在用功能 ${active.length} 个（有测试 ${covered.length}，CI 守卫 ${ciGuarded.length}，无守护 ${untested.length}）· 测试文件 ${files.length} 个 · 用例 ${totalCases} 条 · 已替换 ${replaced.length} · 暂缓 ${deferred.length}`
);
const debts = Object.keys(allow).filter((k) => k !== '_说明');
if (debts.length) notes.push(`欠债 ${debts.length} 个功能在 allow-untested.json 里（没测试但有书面理由）：${debts.join('、')}`);

if (notes.length) {
  lines.push('');
  for (const n of notes) lines.push(`· ${n}`);
}
if (problems.length) {
  lines.push('');
  lines.push(`✗ ${problems.length} 个问题：`);
  for (const p of problems) lines.push(`  ${p}`);
} else {
  lines.push('');
  lines.push('✓ 全部通过');
}

console.log(lines.join('\n'));

// ---------- 写基线 ----------

if (UPDATE) {
  // 台账与代码不一致时，基线不能写：否则会把「登记了但文件不存在」这种脏状态固化成基线。
  const BLOCKING = ['[缩减]', '[台账缺登记]', '[过期条目]', '[文件不存在]', '[空测试文件]', '[替换', '[CI 守卫失效]', '[跳过测试]', '[台账不完整]'];
  const shrinkProblems = problems.filter((p) => BLOCKING.some((b) => p.startsWith(b)));
  if (shrinkProblems.length && !FORCE) {
    console.log(`\n拒绝写基线：有 ${shrinkProblems.length} 个缩减/一致性问题，先修好（或加 --force 并说明原因）。`);
    process.exit(1);
  }
  const out = {
    note: '自动生成，勿手改。刷新方式：node tool/guard/feature_guard.mjs --update',
    features: Object.fromEntries(active.map((f) => [f.id, coverage.features?.[f.id]?.files ?? []])),
    ciFiles: Object.fromEntries(
      active
        .filter((f) => (coverage.features?.[f.id]?.ciChecks || []).length)
        .map((f) => [f.id, coverage.features[f.id].ciChecks.map((c) => c.file)])
    ),
    testFiles: counts,
    totals: { features: active.length, testFiles: files.length, cases: totalCases },
  };
  writeFileSync(BASELINE, JSON.stringify(out, null, 2) + '\n');
  console.log(`\n已写入基线：guard/baseline.json（${active.length} 功能 / ${files.length} 文件 / ${totalCases} 用例）`);
}

process.exit(problems.length ? 1 : 0);
