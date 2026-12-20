#!/usr/bin/env bash
# 构建正式签名产物，按统一命名复制到 dist/ 并打印校验值。
#
# 用法：
#   FLUTTER=/path/to/flutter scripts/build_release.sh
#
# 产物：
#   dist/yayaji-<version>-arm64-v8a-release.apk
#   dist/yayaji-<version>-release.aab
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
