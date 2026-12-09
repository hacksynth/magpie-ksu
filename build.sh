#!/usr/bin/env bash
# Build the KernelSU module zip from a magpie release binary.
#   ./build.sh            -> latest yetone/magpie-releases
#   ./build.sh v0.1.6041  -> that tag
set -euo pipefail
cd "$(dirname "$0")"
TAG="${1:-$(curl -fsSL https://api.github.com/repos/yetone/magpie-releases/releases/latest | sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' | head -n1)}"
ASSET=magpie-cli-android-arm64
BASE="https://github.com/yetone/magpie-releases/releases/download/$TAG"
echo "magpie $TAG"
rm -rf out && mkdir -p out && cp -r module out/module
curl -fL --retry 3 -o "out/module/bin/magpie" "$BASE/$ASSET"
curl -fsSL -o out/SHA256SUMS "$BASE/SHA256SUMS"
want=$(awk -v f="$ASSET" '$2==f{print $1}' out/SHA256SUMS)
got=$(sha256sum out/module/bin/magpie | cut -d' ' -f1)
[ -n "$want" ] && [ "$want" = "$got" ] || { echo "sha256 mismatch: $got != $want"; exit 1; }
chmod 755 out/module/bin/magpie
# versionCode: v0.1.6041 -> 106041 (major*1000000 + minor*100000 + patch)
IFS=. read -r MA MI PA <<<"${TAG#v}"
CODE=$((MA*1000000 + MI*100000 + PA))
sed -i "s/^version=.*/version=$TAG/; s/^versionCode=.*/versionCode=$CODE/" out/module/module.prop
echo "$TAG" > out/module/magpie.version
ZIP="magpie-ksu-$TAG.zip"
(cd out/module && zip -qr9 "../$ZIP" .)
echo "TAG=$TAG" ; echo "CODE=$CODE"; echo "ZIP=out/$ZIP"
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  { echo "tag=$TAG"; echo "code=$CODE"; echo "zip=out/$ZIP"; } >> "$GITHUB_OUTPUT"
fi
