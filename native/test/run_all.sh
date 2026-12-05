#!/usr/bin/env bash
# 纯逻辑自测 + 功能护栏（不需要 android.jar，也不需要设备）。
set -euo pipefail
cd "$(dirname "$0")/.."

OUT="build/test-classes"
rm -rf "$OUT"; mkdir -p "$OUT"

echo "==> 编译 util（无 android 依赖）"
javac -encoding UTF-8 -d "$OUT" $(find app/java/com/notecode/util -name '*.java') \
  app/java/com/notecode/data/CardInfo.java \
  app/java/com/notecode/data/Entry.java \
  app/java/com/notecode/data/NoteRef.java \
  app/java/com/notecode/data/NoteRepository.java \
  app/java/com/notecode/data/FileNoteRepository.java \
  test/java/TestMain.java

echo "==> 运行自测"
java -cp "$OUT" TestMain

echo "==> 代码卫生"
python3 test/hygiene_check.py

echo "==> 清单一致性"
python3 test/check_manifest.py

echo "==> 功能护栏"
python3 tool/guard/feature_guard.py
