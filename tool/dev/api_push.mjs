#!/usr/bin/env node
// 备用推送通道：github.com 的 443 连不上（国内网络常见）时，走 api.github.com
// 把本地提交推上去。api.github.com 通常还能通，用它逐层建 blob / tree / commit，
// 最后更新 master 指针。
//
// 什么时候用：
//   1. `git push origin master` 报 Failed to connect / GnuTLS recv error
//   2. `curl -sS -o /dev/null -w '%{http_code}' https://api.github.com/` 返回 200
//
// 用法：
//   node tool/dev/api_push.mjs            # 推送（自动算出上次推送到哪）
//   node tool/dev/api_push.mjs --dry      # 只看要推几个提交、要传几个 blob
//
// 前提：token 在 ~/.git-credentials 里（`git config credential.helper store` 留下的那个）。
//
// ⚠ 它会让远端的提交 SHA 和本地不同（父提交被改成远端 head、author date 照抄）。
//   网络恢复后建议收敛：
//     git fetch origin && git reset --hard origin/master
//   然后继续用普通 git push，别再走这条路。
//
// 状态文件：.git/api_push_state.json（记录 lastPushedLocal / remoteHead，不提交）

import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { execSync } from 'node:child_process';
import { homedir } from 'node:os';
import path from 'node:path';

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '../..');
const REPO = process.env.NOTECODE_REPO || 'Yunyan1024/NoteCode';
const BRANCH = process.env.NOTECODE_BRANCH || 'master';
const STATE = path.join(ROOT, '.git/api_push_state.json');
const dry = process.argv.includes('--dry');

const credsFile = `${homedir()}/.git-credentials`;
if (!existsSync(credsFile)) {
  console.error(`找不到 ${credsFile}：先用 git 登录一次（token 存进去）再用本脚本。`);
  process.exit(1);
}
const token = readFileSync(credsFile, 'utf8').match(/https:\/\/[^:]+:([^@]+)@github\.com/)?.[1];
if (!token) {
  console.error('~/.git-credentials 里没有 github.com 的 token。');
  process.exit(1);
}

const sh = (cmd, opts = {}) =>
  execSync(cmd, { cwd: ROOT, maxBuffer: 512 * 1024 * 1024, ...opts }).toString();

async function api(p, method = 'GET', body) {
  for (let attempt = 1; attempt <= 4; attempt++) {
    try {
      const res = await fetch(`https://api.github.com${p}`, {
        method,
        headers: {
          Authorization: `Bearer ${token}`,
          Accept: 'application/vnd.github+json',
          'Content-Type': 'application/json',
          'User-Agent': 'notecode-api-push',
        },
        body: body ? JSON.stringify(body) : undefined,
      });
      const text = await res.text();
      const json = text ? JSON.parse(text) : {};
      if (!res.ok) throw new Error(`${method} ${p} → ${res.status}: ${json.message || text.slice(0, 300)}`);
      return json;
    } catch (e) {
      if (attempt === 4) throw e;
      console.error(`  重试 ${attempt}：${e.message}`);
      await new Promise((r) => setTimeout(r, 2500 * attempt));
    }
  }
}

const state = existsSync(STATE) ? JSON.parse(readFileSync(STATE, 'utf8')) : {};
const remote = await api(`/repos/${REPO}/git/ref/heads/${BRANCH}`);
const remoteHead = remote.object.sha;

// 上次推到哪：没有状态就取「与远端内容一致的本地提交」，没有就退化成远端 head 的同名提交
let baseLocal = state.lastPushedLocal;
if (!baseLocal) {
  console.error('还没有推送状态。先手动设一次：把「远端 head 内容对应的本地提交」写进 .git/api_push_state.json 的 lastPushedLocal。');
  process.exit(1);
}

const commits = sh(`git rev-list --reverse ${baseLocal}..HEAD`).trim().split('\n').filter(Boolean);
console.log(`远端 ${BRANCH}：${remoteHead.slice(0, 7)}`);
console.log(`本地待推送：${commits.length} 个（${baseLocal.slice(0, 7)} 之后）`);
if (!commits.length) {
  console.log('没有新提交。');
  process.exit(0);
}

const remoteTree = await api(`/repos/${REPO}/git/trees/${remoteHead}?recursive=1`);
const haveBlobs = new Set(remoteTree.tree.filter((e) => e.type === 'blob').map((e) => e.sha));

const parseTree = (commit) =>
  sh(`git ls-tree -r -z ${commit}`)
    .split('\0')
    .filter(Boolean)
    .map((entry) => {
      const [meta, p] = entry.split('\t');
      const [mode, , sha] = meta.split(' ');
      return { path: p, mode, sha };
    });

const needed = new Set();
for (const c of commits) for (const e of parseTree(c)) if (!haveBlobs.has(e.sha)) needed.add(e.sha);
console.log(`新 blob：${needed.size}`);
if (dry) process.exit(0);

let n = 0;
for (const sha of needed) {
  const b64 = execSync(`git cat-file blob ${sha} | base64 -w0`, { maxBuffer: 512 * 1024 * 1024 }).toString();
  const r = await api(`/repos/${REPO}/git/blobs`, 'POST', { content: b64, encoding: 'base64' });
  if (r.sha !== sha) throw new Error(`blob 哈希不一致：本地 ${sha} 远端 ${r.sha}`);
  if (++n % 20 === 0) console.log(`  已上传 ${n}/${needed.size}`);
}

let parent = remoteHead;
for (const c of commits) {
  const entries = parseTree(c).map((e) => ({ path: e.path, mode: e.mode, type: 'blob', sha: e.sha }));
  const tree = await api(`/repos/${REPO}/git/trees`, 'POST', { tree: entries });
  const message = sh(`git log -1 --format=%B ${c}`).replace(/\n+$/, '\n');
  const author = {
    name: sh(`git log -1 --format=%an ${c}`).trim(),
    email: sh(`git log -1 --format=%ae ${c}`).trim(),
    date: sh(`git log -1 --format=%aI ${c}`).trim(),
  };
  const commit = await api(`/repos/${REPO}/git/commits`, 'POST', {
    message,
    tree: tree.sha,
    parents: [parent],
    author,
    committer: author,
  });
  console.log(`✓ ${c.slice(0, 7)} → ${commit.sha.slice(0, 7)}  ${message.split('\n')[0]}`);
  parent = commit.sha;
}

const ref = await api(`/repos/${REPO}/git/refs/heads/${BRANCH}`, 'PATCH', { sha: parent, force: true });
writeFileSync(
  STATE,
  JSON.stringify(
    {
      note: '本地与远端 SHA 不同（远端历史被改写）。普通 git 恢复后用 git fetch && git reset --hard origin/master 收敛。',
      lastPushedLocal: sh('git rev-parse HEAD').trim(),
      remoteHead: ref.object.sha,
    },
    null,
    2
  ) + '\n'
);
console.log(`\n远端 ${BRANCH} 已更新：${ref.object.sha}`);
