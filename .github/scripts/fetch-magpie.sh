#!/usr/bin/env sh
# 文件: .github/scripts/fetch-magpie.sh
# 功能: 下载上游 magpie-cli-android-arm64 预编译二进制并校验 SHA256SUMS。
# 用法: sh .github/scripts/fetch-magpie.sh <magpie tag> <输出文件>
# 依赖: POSIX sh、curl、sha256sum、awk

set -eu

test "$#" -eq 2
ASSET=magpie-cli-android-arm64
BASE="https://github.com/yetone/magpie-releases/releases/download/$1"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

curl -fL --retry 3 -o "$tmp/$ASSET" "$BASE/$ASSET"
curl -fsSL --retry 3 -o "$tmp/SHA256SUMS" "$BASE/SHA256SUMS"
(cd "$tmp" && grep " $ASSET\$" SHA256SUMS | sha256sum -c -)
install -m 0755 "$tmp/$ASSET" "$2"
