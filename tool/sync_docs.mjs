#!/usr/bin/env node
// 把仓库根的文档复制进 app/assets/docs/，供 App 内「项目文档」只读浏览（F-88）。
//
// 为什么要复制：Flutter 只能从打包进 App 的资源里读文本，读不到仓库根的 .md；
// 但仓库根的那份才是唯一来源，所以这里保持单向复制 + 一致性校验。
//
// 用法：
//   node tool/sync_docs.mjs           复制并打印结果
//   node tool/sync_docs.mjs --check   只检查是否过期（CI 用；过期 exit 1）
import { readFileSync, writeFileSync, mkdirSync, existsSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(dirname(fileURLToPath(import.meta.url)));
const targetDir = join(root, 'app', 'assets', 'docs');

/** 要同步的文档（仓库根文件名 → 备注）。 */
const DOCS = [
  ['PRD.md', '产品需求文档'],
  ['DEVELOPMENT_PLAN.md', '开发计划'],
];

const checkOnly = process.argv.includes('--check');
mkdirSync(targetDir, { recursive: true });

let stale = 0;
for (const [name] of DOCS) {
  const src = join(root, name);
  const dst = join(targetDir, name);
  const want = readFileSync(src, 'utf8');
  const have = existsSync(dst) ? readFileSync(dst, 'utf8') : null;
  if (have === want) {
    console.log(`✓ ${name} 已同步（${want.length} 字符）`);
    continue;
  }
  if (checkOnly) {
    console.error(`✗ ${name} 与仓库根不一致：先跑 node tool/sync_docs.mjs`);
    stale++;
    continue;
  }
  writeFileSync(dst, want);
  console.log(`→ ${name} 已复制（${want.length} 字符）`);
}

if (stale > 0) process.exit(1);
