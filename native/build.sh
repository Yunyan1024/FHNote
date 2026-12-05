#!/usr/bin/env bash
# 方恒笔记（FHNote）原生版构建：aapt + javac + d8 + zipalign + apksigner（无 Gradle）
# 约定见仓库根 FUSION.md 与《FriendCRM-融合约定》§5。
set -euo pipefail
cd "$(dirname "$0")"

SDK="${ANDROID_HOME:-/opt/android-sdk}"
BT="$SDK/build-tools/34.0.0"
ANDROID_JAR="$SDK/platforms/android-34/android.jar"
OUT="build"
APP="app"
VERSION="0.13"

# 签名：复用仓库里的 NoteCode 固定密钥，保证能覆盖安装老的 Flutter 版
KS="${ANDROID_KEYSTORE:-../app/android-keys/notecode-release.jks}"
KS_PASS="${ANDROID_KEYSTORE_PASS:-notecode2026}"
KEY_ALIAS="${ANDROID_KEY_ALIAS:-notecode}"
KEY_PASS="${ANDROID_KEY_PASS:-notecode2026}"

echo "==> 功能护栏（G 编号 ↔ 测试）"
python3 tool/guard/feature_guard.py

echo "==> 代码卫生"
python3 test/hygiene_check.py

echo "==> 清单一致性检查"
python3 test/check_manifest.py

echo "==> 版本一致性检查"
MAN_VERSION=$(grep -o 'android:versionName="[^"]*"' "$APP/AndroidManifest.xml" | head -1 | cut -d'"' -f2)
if [ "$MAN_VERSION" != "$VERSION" ]; then
  echo "版本不一致：AndroidManifest=$MAN_VERSION，build.sh=$VERSION" >&2
  exit 1
fi

rm -rf "$OUT"; mkdir -p "$OUT/gen" "$OUT/classes" "$OUT/dex"

echo "==> 同步项目文档到 assets（本版 PRD/计划 + 历史归档）"
rm -rf "$APP/assets/docs"
mkdir -p "$APP/assets/docs/history"
cp -r docs/. "$APP/assets/docs/"
cp ../FUSION.md "$APP/assets/docs/fusion.md"
cp ../PRD.md "$APP/assets/docs/history/PRD-flutter-v1.5.md"
cp ../DEVELOPMENT_PLAN.md "$APP/assets/docs/history/plan-flutter.md"

echo "==> 生成 R.java"
aapt package -f -m -J "$OUT/gen" -M "$APP/AndroidManifest.xml" -S "$APP/res" -A "$APP/assets" -I "$ANDROID_JAR"

echo "==> 编译 Java（classpath 只有 android.jar）"
javac -Xlint:-options -source 8 -target 8 -encoding UTF-8 \
  -classpath "$ANDROID_JAR" -d "$OUT/classes" \
  $(find "$APP/java" "$OUT/gen" -name '*.java')

echo "==> 出 dex"
"$BT/d8" --lib "$ANDROID_JAR" --min-api 24 --output "$OUT/dex" \
  $(find "$OUT/classes" -name '*.class')

echo "==> 打资源包"
aapt package -f -M "$APP/AndroidManifest.xml" -S "$APP/res" -A "$APP/assets" -I "$ANDROID_JAR" -F "$OUT/app-unsigned.apk"
(cd "$OUT" && zip -qj app-unsigned.apk dex/classes.dex)

echo "==> 对齐 + 签名"
zipalign -f 4 "$OUT/app-unsigned.apk" "$OUT/app-aligned.apk"
"$BT/apksigner" sign --ks "$KS" --ks-pass "pass:$KS_PASS" \
  --ks-key-alias "$KEY_ALIAS" --key-pass "pass:$KEY_PASS" \
  --out "$OUT/FHNote-$VERSION.apk" "$OUT/app-aligned.apk"
"$BT/apksigner" verify --print-certs "$OUT/FHNote-$VERSION.apk" | head -3

ls -lh "$OUT/FHNote-$VERSION.apk"
echo "✅ 出包完成：native/$OUT/FHNote-$VERSION.apk"
