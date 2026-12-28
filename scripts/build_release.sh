#!/usr/bin/env bash
# 构建正式签名产物，按统一命名复制到 dist/，打印校验值并自动上传到 CNB Release。
#
# 用法：
#   FLUTTER=/path/to/flutter scripts/build_release.sh
#
# 产物：
#   dist/yayaji-<version>-arm64-v8a-release.apk
#   dist/yayaji-<version>-release.aab
#
# 构建完成后会调用 scripts/publish_cnb_release.py，用本机 CNB 令牌
#（CNB_TOKEN 或 ~/.cnb/token）创建/更新 v<version> Release 并上传 APK 附件。
# 只构建不上传时设置 SKIP_CNB_UPLOAD=1。
set -euo pipefail

cd "$(dirname "$0")/.."

FLUTTER="${FLUTTER:-flutter}"
VERSION="$(sed -n 's/^version: \([0-9][0-9.]*\)+[0-9][0-9]*$/\1/p' pubspec.yaml)"
if [ -z "$VERSION" ]; then
  echo "无法从 pubspec.yaml 解析版本号" >&2
  exit 1
fi

# 版本常量由 pubspec 生成；打包时 gradle 也会再跑一次，这里先生成便于本地检查。
"$(dirname "$FLUTTER")/dart" run tool/gen_version.dart

"$FLUTTER" build apk --release --target-platform android-arm64 --split-per-abi
"$FLUTTER" build appbundle --release --target-platform android-arm64

APK="dist/yayaji-${VERSION}-arm64-v8a-release.apk"
AAB="dist/yayaji-${VERSION}-release.aab"
mkdir -p dist
cp build/app/outputs/flutter-apk/app-arm64-v8a-release.apk "$APK"
cp build/app/outputs/bundle/release/app-release.aab "$AAB"

echo
for file in "$APK" "$AAB"; do
  bytes="$(wc -c <"$file" | tr -d ' ')"
  if command -v sha256sum >/dev/null 2>&1; then
    sha="$(sha256sum "$file" | cut -d' ' -f1)"
  else
    sha="$(shasum -a 256 "$file" | cut -d' ' -f1)"
  fi
  echo "$file"
  echo "  bytes:  $bytes"
  echo "  sha256: $sha"
done

if [ "${SKIP_CNB_UPLOAD:-0}" = "1" ]; then
  echo
  echo "已跳过 CNB Release 上传（SKIP_CNB_UPLOAD=1）"
else
  echo
  python3 scripts/publish_cnb_release.py --version "$VERSION" --apk "$APK"
fi
