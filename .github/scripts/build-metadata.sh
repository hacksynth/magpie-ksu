#!/usr/bin/env sh
# 文件: .github/scripts/build-metadata.sh
# 功能: 解析上游 magpie 版本与模块构建号，输出 tag、versionCode 与包名。
# 用法: sh .github/scripts/build-metadata.sh [magpie tag]；结果写入 $GITHUB_OUTPUT（若存在）并打印。
# 依赖: POSIX sh、curl、git

set -eu

MAGPIE_TAG="${1:-}"
if [ -z "$MAGPIE_TAG" ]; then
  MAGPIE_TAG="$(curl -fsSL ${GH_TOKEN:+-H "Authorization: Bearer $GH_TOKEN"} \
    https://api.github.com/repos/yetone/magpie-releases/releases/latest \
    | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -n 1)"
fi
case "$MAGPIE_TAG" in
  v[0-9]*.[0-9]*.[0-9]*) ;;
  *) echo "无法识别的 magpie 版本: $MAGPIE_TAG" >&2; exit 1 ;;
esac

# 构建号 = 本仓库提交数，模块脚本变化也能产生新版本。
REVISION="$(git rev-list --count HEAD)"
test "$REVISION" -lt 1000

ver="${MAGPIE_TAG#v}"
major="${ver%%.*}"; rest="${ver#*.}"
minor="${rest%%.*}"; patch="${rest#*.}"; patch="${patch%%[!0-9]*}"
VERSION_CODE=$(( (major * 100000 + minor * 10000 + patch) * 1000 + REVISION ))
TAG="${MAGPIE_TAG}-r${REVISION}"
MODULE_NAME="Magpie_${MAGPIE_TAG}_r${REVISION}.zip"

out() {
  printf '%s=%s\n' "$1" "$2"
  [ -z "${GITHUB_OUTPUT:-}" ] || printf '%s=%s\n' "$1" "$2" >> "$GITHUB_OUTPUT"
}
out magpie_tag "$MAGPIE_TAG"
out revision "$REVISION"
out version_code "$VERSION_CODE"
out tag "$TAG"
out module_name "$MODULE_NAME"
