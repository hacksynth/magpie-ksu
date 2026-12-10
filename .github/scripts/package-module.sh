#!/usr/bin/env sh
# 文件: .github/scripts/package-module.sh
# 功能: 写入版本信息，以 ZIP 容器 + XZ 9 压缩模块内容（module.prop 不压缩）。
# 用法: sh .github/scripts/package-module.sh <模块目录> <输出目录> <包名> <版本> <versionCode> <magpie tag>
# 依赖: POSIX sh、7z、sed

set -eu

test "$#" -eq 6
src="$(CDPATH= cd -- "$1" && pwd)"
mkdir -p "$2"
output_dir="$(CDPATH= cd -- "$2" && pwd)"
module="$output_dir/$3"
test ! -e "$module"
test -x "$src/bin/magpie"

stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
cp -a "$src/." "$stage/"
rm -f "$stage/bin/.gitkeep"
sed -i "s/^version=.*/version=$4/; s/^versionCode=.*/versionCode=$5/" "$stage/module.prop"
printf '%s\n' "$6" > "$stage/magpie.version"

(
  cd "$stage"
  7z a -tzip -mm=XZ -mx=9 "$module" . -x!module.prop -x!Magpie.apk
  # module.prop 与已压缩的 APK 直接存储。
  7z a -tzip -mx=0 "$module" module.prop
  [ ! -f Magpie.apk ] || 7z a -tzip -mx=0 "$module" Magpie.apk
)
7z t "$module"
