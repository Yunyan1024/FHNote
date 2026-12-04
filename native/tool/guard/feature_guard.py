#!/usr/bin/env python3
"""原生版功能护栏：G 编号 ↔ 测试文件，基线只增不减。

规则（见 FUSION.md 与《FriendCRM-融合约定》§6）：
1. guard/coverage.json 里每个 G 编号必须登记测试文件，且文件首行区有 `covers: Gxx`；
2. guard/baseline.json 记录的测试文件与用例数只能增不能减；
3. 测试里出现 `skip` / `@Disabled` 直接失败。
用法：
  python3 tool/guard/feature_guard.py            检查
  python3 tool/guard/feature_guard.py --update   刷新基线
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
COVERAGE = ROOT / "guard" / "coverage.json"
BASELINE = ROOT / "guard" / "baseline.json"
UPDATE = "--update" in sys.argv
FORCE = "--force" in sys.argv

problems = []
notes = []


def read_json(p, default):
    if not p.exists():
        return default
    return json.loads(p.read_text(encoding="utf-8"))


coverage = read_json(COVERAGE, {"features": {}})
baseline = read_json(BASELINE, None)

# 1. 每个功能都要有测试文件，且文件里写明 covers
case_counts = {}
for fid, entry in coverage.get("features", {}).items():
    files = entry.get("files", [])
    if not files:
        problems.append(f"[无测试] {fid} 没有登记测试文件")
        continue
    if not entry.get("note", "").strip():
        problems.append(f"[台账不完整] {fid} 缺少 note 说明")
    for rel in files:
        p = ROOT / rel
        if not p.exists():
            problems.append(f"[文件不存在] {fid} 指向 {rel}")
            continue
        text = p.read_text(encoding="utf-8")
        if not re.search(r"covers:.*\b" + re.escape(fid) + r"\b", text):
            problems.append(f"[缺少 covers] {rel} 里没有 `covers: {fid}`")
        if re.search(r"\bskip\b|@Disabled", text):
            problems.append(f"[跳过测试] {rel} 里有 skip/@Disabled")
        case_counts[rel] = len(re.findall(r"\bcheck\(", text))

# 2. 基线只增不减
if baseline:
    for rel, n in baseline.get("files", {}).items():
        now = case_counts.get(rel, 0)
        if now < n:
            problems.append(f"[缩减] {rel} 用例数 {n} → {now}")
    before = set(baseline.get("features", {}).keys())
    for fid in before:
        if fid not in coverage.get("features", {}):
            problems.append(f"[缩减] 功能 {fid} 从台账里消失了")

if UPDATE:
    blocking = [p for p in problems if p.startswith(("[缩减]", "[文件不存在]", "[缺少 covers]"))]
    if blocking and not FORCE:
        print("拒绝写基线：先修好缩减/缺失问题（或加 --force 并说明原因）")
        sys.exit(1)
    BASELINE.write_text(
        json.dumps(
            {
                "note": "自动生成，勿手改。刷新：python3 tool/guard/feature_guard.py --update",
                "features": {f: e.get("files", []) for f, e in coverage["features"].items()},
                "files": case_counts,
                "totals": {"features": len(coverage["features"]),
                           "files": len(case_counts),
                           "cases": sum(case_counts.values())},
            },
            ensure_ascii=False,
            indent=2,
        ) + "\n",
        encoding="utf-8",
    )
    print("已写入基线 guard/baseline.json")

print("功能护栏 · NoteCode 原生版")
print(f"功能 {len(coverage.get('features', {}))} 个 · 测试文件 {len(case_counts)} 个 · 断言 {sum(case_counts.values())} 条")
if problems:
    print(f"\n✗ {len(problems)} 个问题：")
    for p in problems:
        print("  " + p)
    sys.exit(1)
print("\n✓ 全部通过")
