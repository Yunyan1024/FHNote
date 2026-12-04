#!/usr/bin/env python3
"""代码卫生检查（AGENTS.md 第 9 条）：指标红了不许出包。

硬指标：
  单文件 ≤ 500 行、单方法 ≤ 80 行、util/ 不 import android、
  Activity 里不出现 `new File(`、中文文案进 strings.xml、TODO/FIXME 只减不增。
基线：guard/hygiene_baseline.json（只减不增）
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASE = ROOT / "guard" / "hygiene_baseline.json"
UPDATE = "--update" in sys.argv
FORCE = "--force" in sys.argv

MAX_FILE = 500
MAX_METHOD = 80

problems = []
stats = {"files": 0, "longFiles": [], "longMethods": [], "todo": 0,
         "utilAndroid": [], "activityFileIo": [], "cjkLiterals": []}

def strip_literals(src):
    """去掉字符串/字符字面量与注释，避免里面的花括号干扰方法长度统计。"""
    out = []
    i = 0
    n = len(src)
    while i < n:
        c = src[i]
        if c == '"' or c == "'":
            quote = c
            i += 1
            while i < n:
                if src[i] == "\\":
                    i += 2
                    continue
                if src[i] == quote:
                    i += 1
                    break
                if src[i] == "\n":
                    out.append("\n")
                i += 1
            out.append(" ")
            continue
        if c == "/" and i + 1 < n and src[i + 1] == "/":
            while i < n and src[i] != "\n":
                i += 1
            continue
        if c == "/" and i + 1 < n and src[i + 1] == "*":
            i += 2
            while i + 1 < n and not (src[i] == "*" and src[i + 1] == "/"):
                if src[i] == "\n":
                    out.append("\n")          # 行数必须和原文一一对应
                i += 1
            i += 2
            continue
        out.append(c)
        i += 1
    return "".join(out)


for path in sorted((ROOT / "app" / "java").rglob("*.java")):
    text = path.read_text(encoding="utf-8")
    rel = str(path.relative_to(ROOT))
    lines = text.split("\n")
    clean_lines = strip_literals(text).split("\n")
    stats["files"] += 1

    if len(lines) > MAX_FILE:
        stats["longFiles"].append(f"{rel}:{len(lines)}")

    # 方法长度：从签名行开始算大括号深度，遇到深度归零结束
    for idx, line in enumerate(lines):
        if not re.match(r"^    (public|private|protected)\b", line):
            continue
        if " class " in line or " interface " in line or " enum " in line:
            continue
        if "(" not in line or not line.rstrip().endswith("{"):
            continue
        depth = 0
        seen = False
        end = idx
        for j in range(idx, len(lines)):
            depth += clean_lines[j].count("{") - clean_lines[j].count("}")
            if "{" in clean_lines[j]:
                seen = True
            if seen and depth <= 0:
                end = j
                break
        if end - idx > MAX_METHOD:
            stats["longMethods"].append(f"{rel}:{idx + 1}({end - idx + 1}行)")

    stats["todo"] += len(re.findall(r"\b(TODO|FIXME)\b", text))

    if "/util/" in rel and re.search(r"^import android\.", text, re.M):
        stats["utilAndroid"].append(rel)

    if re.search(r"Activity\.java$", rel) and "new File(" in text:
        stats["activityFileIo"].append(rel)

    # CardQuery 里的中文是「状态标签数据」（要跨端比对，不能进 strings.xml），跳过
    skip_cjk = rel.endswith("util/CardQuery.java")
    for lit in ([] if skip_cjk else re.findall(r'"([^"\n]*[\u4e00-\u9fff][^"\n]*)"', text)):
        if "$" in lit or "\\n" in lit:
            continue
        stats["cjkLiterals"].append(f"{rel}:{lit[:12]}")

if stats["longFiles"]:
    problems.append(f"[超长文件] {len(stats['longFiles'])} 个：" + "、".join(stats["longFiles"]))
if stats["longMethods"]:
    problems.append(f"[超长方法] {len(stats['longMethods'])} 个：" + "、".join(stats["longMethods"][:5]))
if stats["utilAndroid"]:
    problems.append(f"[util 依赖 android] " + "、".join(stats["utilAndroid"]))
if stats["activityFileIo"]:
    problems.append(f"[Activity 直接拼路径] " + "、".join(stats["activityFileIo"]))

baseline = json.loads(BASE.read_text(encoding="utf-8")) if BASE.exists() else None
if baseline:
    if stats["todo"] > baseline.get("todo", 0):
        problems.append(f"[TODO 增加] {baseline.get('todo')} → {stats['todo']}")
    if len(stats["cjkLiterals"]) > baseline.get("cjkLiterals", 0):
        problems.append(
            f"[硬编码中文增加] {baseline.get('cjkLiterals')} → {len(stats['cjkLiterals'])}")

if UPDATE:
    if problems and not FORCE:
        print("拒绝写基线：先修好上面的问题")
        sys.exit(1)
    BASE.write_text(json.dumps({
        "note": "自动生成，只减不增。刷新：python3 test/hygiene_check.py --update",
        "maxFile": MAX_FILE, "maxMethod": MAX_METHOD,
        "todo": stats["todo"], "cjkLiterals": len(stats["cjkLiterals"]),
        "files": stats["files"],
    }, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("已写入 hygiene 基线")

print(f"代码卫生：{stats['files']} 个文件 · TODO {stats['todo']} · 硬编码中文 {len(stats['cjkLiterals'])}")
if problems:
    print(f"✗ {len(problems)} 个问题：")
    for p in problems:
        print("  " + p)
    sys.exit(1)
print("✓ 全部通过")
