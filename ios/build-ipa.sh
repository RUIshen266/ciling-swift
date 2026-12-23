#!/usr/bin/env bash
# 在 Mac 上把纯 SwiftUI 版词邻打成免签名 IPA（无需 Apple Developer 账号）
# 用法：bash ios/build-ipa.sh [输出文件名.ipa]
set -euo pipefail
cd "$(dirname "$0")"
OUT="${1:-ciling-native.ipa}"

if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen
fi

xcodegen generate

xcodebuild \
  -project WordNeighbor.xcodeproj \
  -scheme WordNeighbor \
  -configuration Debug \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM="" \
  build

APP=$(find build/Build/Products -maxdepth 2 -type d -name '*.app' | head -1)
if [ -z "$APP" ]; then echo "ERROR: no .app produced" >&2; exit 1; fi
echo "app: $APP"

rm -rf ipa
mkdir -p ipa/Payload
cp -R "$APP" ipa/Payload/
(cd ipa && zip -qry "../$OUT" Payload)
echo "OK: $(pwd)/$OUT"
