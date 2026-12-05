#!/usr/bin/env python3
"""打包前的闸门：确认「这次提交自己的」验证（测试）是绿的。

为什么要有这个脚本：APK 打包只在手动触发时跑，但以前在 `build.yml` 里又把
core 测试 + widget 测试 + 静态分析整套重跑一遍（约 92 秒），而这些在「验证（测试）」
workflow 里对同一个 SHA 已经跑过了。重复跑纯属浪费，可直接删又会变成「测试没过也能发 APK」。

所以改成：不重复跑，但必须看到同一提交的 verify 结果 ——
  - 已经成功 → 放行
  - 还在跑   → 等（默认最多 15 分钟）
  - 失败/取消 → 直接让打包失败

环境变量：GITHUB_SHA / GITHUB_REPOSITORY / GITHUB_TOKEN（workflow 自带），
可选 WAIT_SECONDS（默认 900）。
"""

import json
import os
import sys
import time
import urllib.request

REPO = os.environ.get("GITHUB_REPOSITORY", "Yunyan1024/NoteCode")
SHA = os.environ.get("GITHUB_SHA", "")
TOKEN = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN") or ""
WAIT = int(os.environ.get("WAIT_SECONDS", "900"))
POLL = 15


def api(path):
    req = urllib.request.Request(
        f"https://api.github.com{path}",
        headers={
            "Authorization": f"Bearer {TOKEN}",
            "Accept": "application/vnd.github+json",
            "User-Agent": "notecode-release-gate",
        },
    )
    with urllib.request.urlopen(req, timeout=30) as resp:
        return json.load(resp)


def latest_verify_run():
    data = api(
        f"/repos/{REPO}/actions/workflows/verify.yml/runs?head_sha={SHA}&per_page=10"
    )
    runs = [r for r in data.get("workflow_runs", []) if r.get("head_sha") == SHA]
    runs.sort(key=lambda r: r.get("created_at", ""), reverse=True)
    return runs[0] if runs else None


def main():
    if not SHA:
        print("✗ 拿不到 GITHUB_SHA")
        return 1
    if not TOKEN:
        print("✗ 拿不到 GITHUB_TOKEN")
        return 1

    deadline = time.time() + WAIT
    while True:
        run = latest_verify_run()
        if run is None:
            if time.time() > deadline:
                print(f"✗ 提交 {SHA[:7]} 没有任何「验证（测试）」运行，拒绝打包")
                return 1
            print("… 还没看到「验证（测试）」运行，等 15 秒")
            time.sleep(POLL)
            continue

        status, conclusion = run["status"], run["conclusion"]
        url = run.get("html_url", "")
        if status == "completed":
            if conclusion == "success":
                print(f"✓ 同一提交的「验证（测试）」已通过，放行打包：{url}")
                return 0
            print(f"✗ 同一提交的「验证（测试）」结果是 {conclusion}，拒绝打包：{url}")
            return 1

        if time.time() > deadline:
            print(f"✗ 等 {WAIT} 秒「验证（测试）」仍未结束（{status}），拒绝打包")
            return 1
        print(f"… 「验证（测试）」{status}，等 15 秒（{url}）")
        time.sleep(POLL)


if __name__ == "__main__":
    sys.exit(main())
