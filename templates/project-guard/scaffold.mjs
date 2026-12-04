#!/usr/bin/env node
// 把「开工护栏」装进一个新项目。
//
// 用法：
//   node scaffold.mjs /path/to/新项目
//   node scaffold.mjs /path/to/新项目 --force   # 覆盖已存在的同名文件（谨慎）

import { readFileSync, writeFileSync, existsSync, mkdirSync, copyFileSync, statSync, chmodSync } from 'node:fs';
import { execSync } from 'node:child_process';
import path from 'node:path';

const HERE = path.dirname(new URL(import.meta.url).pathname);
const force = process.argv.includes('--force');
const targetArg = process.argv.slice(2).find((a) => !a.startsWith('--'));

if (!targetArg) {
  console.log('用法：node scaffold.mjs /path/to/新项目 [--force]');
  process.exit(1);
}

const target = path.resolve(targetArg);
if (!existsSync(target) || !statSync(target).isDirectory()) {
  console.log(`目标目录不存在：${target}`);
  process.exit(1);
}

// 模板文件 → 目标路径
const files = [
  ['README.md', 'docs/project-guard.md'],
  ['FEATURES.md', 'FEATURES.md'],
  ['REQUIREMENTS.md', 'REQUIREMENTS.md'],
  ['PRD.md', 'PRD.md'],
  ['guard/README.md', 'guard/README.md'],
  ['guard/config.json', 'guard/config.json'],
  ['guard/coverage.json', 'guard/coverage.json'],
  ['guard/allow-untested.json', 'guard/allow-untested.json'],
  ['tool/guard/feature_guard.mjs', 'tool/guard/feature_guard.mjs'],
  ['.github/workflows/verify-guard.yml', '.github/workflows/verify-guard.yml'],
  ['.githooks/pre-commit', '.githooks/pre-commit'],
];

let wrote = 0;
let skipped = [];

for (const [from, to] of files) {
  const dest = path.join(target, to);
  if (existsSync(dest) && !force) {
    skipped.push(to);
    continue;
  }
  mkdirSync(path.dirname(dest), { recursive: true });
  copyFileSync(path.join(HERE, from), dest);
  if (to.endsWith('.sh') || to.includes('.githooks/')) chmodSync(dest, 0o755);
  wrote++;
}

// 规则片段：追加进 AGENTS.md（带标记，不重复追加）
const agentFile = path.join(target, 'AGENTS.md');
const rule = readFileSync(path.join(HERE, 'AGENTS.append.md'), 'utf8');
const marker = '<!-- project-guard -->';
if (!existsSync(agentFile)) {
  writeFileSync(agentFile, `${marker}\n${rule}`);
  wrote++;
} else if (!readFileSync(agentFile, 'utf8').includes(marker)) {
  writeFileSync(agentFile, `${readFileSync(agentFile, 'utf8')}\n\n${marker}\n${rule}`);
  wrote++;
} else {
  skipped.push('AGENTS.md（规则已存在）');
}

// 顺手装上提交钩子（只在目标是 git 仓库时）
let hookDone = '';
if (existsSync(path.join(target, '.git'))) {
  try {
    execSync('git config core.hooksPath .githooks', { cwd: target, stdio: 'ignore' });
    hookDone = '已安装提交钩子：core.hooksPath = .githooks';
  } catch (e) {
    hookDone = '提交钩子没装上，请手动执行：git config core.hooksPath .githooks';
  }
}

console.log(`已写入 ${wrote} 个文件 → ${target}`);
if (hookDone) console.log(hookDone);
if (skipped.length) console.log(`跳过已存在：${skipped.join('、')}`);
console.log(`
下一步（顺序不能反）：
  1. 改 FEATURES.md：填第一个功能的 F-01
  2. 写第一个测试，测试名带 [F-01]
  3. 改 guard/coverage.json：F-01 指向那个测试文件
  4. 跑 node tool/guard/feature_guard.mjs --update 生成基线
  5. 把 .github/workflows/verify-guard.yml 改成项目的测试命令

之后每次加功能：编号 → 测试 → 登记 → 刷基线 → 提交。
`);
