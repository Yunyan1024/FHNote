#!/usr/bin/env node
// 手动出包：触发「打包 APK」workflow，并打印这次的运行链接。
//
// 「打包 APK」已改成只在手动触发时跑（每次 push 都打一次纯属浪费 6 分钟），
// 所以出包时用这个脚本，或者在 GitHub 网页 Actions 里点 Run workflow。
//
// 用法：
//   node tool/dev/release.mjs                # 在 master 上打包
//   node tool/dev/release.mjs --ref feature/x
//   node tool/dev/release.mjs --dry-run      # 只打印将要做什么，不真的触发
//
// Token：环境变量 GH_TOKEN / GITHUB_TOKEN，或仓库惯用的 /tmp/ghtok。

import { readFileSync } from 'node:fs';
import { request } from 'node:https';

const REPO = 'Yunyan1024/NoteCode';
const WORKFLOW_FILE = 'build.yml';

function arg(name, fallback) {
  const i = process.argv.indexOf(`--${name}`);
  if (i < 0) return fallback;
  const v = process.argv[i + 1];
  return v && !v.startsWith('--') ? v : true;
}

function token() {
  for (const p of ['/tmp/ghtok', '/root/.notecode_token']) {
    try {
      const t = readFileSync(p, 'utf8').trim();
      if (t) return t;
    } catch {
      /* 下一个 */
    }
  }
  return process.env.GH_TOKEN || process.env.GITHUB_TOKEN || '';
}

function api(method, path, body) {
  return new Promise((resolve, reject) => {
    const req = request(
      {
        host: 'api.github.com',
        path,
        method,
        headers: {
          Authorization: `Bearer ${token()}`,
          Accept: 'application/vnd.github+json',
          'User-Agent': 'notecode-release',
          'Content-Type': 'application/json',
        },
      },
      (res) => {
        let data = '';
        res.on('data', (c) => (data += c));
        res.on('end', () => {
          if (res.statusCode >= 200 && res.statusCode < 300) {
            resolve(data ? JSON.parse(data) : null);
          } else {
            reject(new Error(`HTTP ${res.statusCode}: ${data.slice(0, 300)}`));
          }
        });
      },
    );
    req.on('error', reject);
    if (body) req.write(JSON.stringify(body));
    req.end();
  });
}

const dryRun = Boolean(arg('dry-run', false));
const ref = arg('ref', 'master');

if (!token() && !dryRun) {
  console.error('✗ 找不到 GitHub token：写进 /tmp/ghtok，或设 GH_TOKEN 环境变量');
  process.exit(1);
}

console.log(`触发「打包 APK」: ${REPO} @ ${ref}${dryRun ? '（dry-run，不真的触发）' : ''}`);
if (dryRun) process.exit(0);

api('POST', `/repos/${REPO}/actions/workflows/${WORKFLOW_FILE}/dispatches`, { ref })
  .then(async () => {
    // 等两秒再查，避免拿到上一次的运行
    await new Promise((r) => setTimeout(r, 2500));
    const data = await api(
      'GET',
      `/repos/${REPO}/actions/workflows/${WORKFLOW_FILE}/runs?per_page=1`,
    );
    const run = data?.workflow_runs?.[0];
    if (!run) {
      console.log('✓ 已触发（没查到运行链接，去 Actions 页面看）');
      return;
    }
    console.log(`✓ 已触发：${run.html_url}`);
    console.log(`  出包后固定下载链接：https://github.com/${REPO}/releases/download/apk-latest/notecode.apk`);
  })
  .catch((e) => {
    console.error(`✗ 触发失败：${e.message}`);
    process.exit(1);
  });
