#!/usr/bin/env python3
"""清单与代码一致性检查（防「点开就闪退」）。

Android 里 `.Foo` 是「相对包名」写法，会展开成 <package>.Foo；
如果 Java 类的包名和清单的 package 不一致，装上去能装，但一启动就
ClassNotFoundException（这就是 0.8.2 打不开的原因）。
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "app" / "AndroidManifest.xml"
JAVA = ROOT / "app" / "java"

text = MANIFEST.read_text(encoding="utf-8")
pkg = re.search(r'package="([^"]+)"', text).group(1)
names = re.findall(r'<activity[^>]*android:name="([^"]+)"', text)
app_name = re.search(r'<application[^>]*android:name="([^"]+)"', text)
if app_name:
    names = names + ["(application) " + app_name.group(1)]

problems = []
for name in names:
    label = name
    if name.startswith("(application) "):
        name = name[len("(application) "):]
    full = pkg + name if name.startswith(".") else name
    path = JAVA.joinpath(*full.split(".")).with_suffix(".java")
    if not path.exists():
        problems.append(f"清单声明 {label} → 解析为 {full}，但找不到 {path.relative_to(ROOT)}")

if problems:
    print("✗ 清单与代码不一致：")
    for p in problems:
        print("  " + p)
    sys.exit(1)
print(f"✓ 清单里 {len(names)} 个 Activity 都能在代码里找到（package={pkg}）")
