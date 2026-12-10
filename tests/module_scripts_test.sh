#!/usr/bin/env sh
# 文件: tests/module_scripts_test.sh
# 功能: 模块脚本语法、shellcheck 与 magpiectl 生命周期回归测试（使用假二进制）。
# 用法: sh tests/module_scripts_test.sh
# 依赖: POSIX sh、bash（可选 shellcheck）

set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
M="$ROOT/src/module"
SCRIPTS="magpiectl service.sh action.sh customize.sh uninstall.sh"

fail() { printf '✗ %s\n' "$1" >&2; exit 1; }
ok() { printf '✓ %s\n' "$1"; }

for f in $SCRIPTS; do
  sh -n "$M/$f" || fail "语法错误: $f"
done
ok "脚本语法"

if command -v shellcheck >/dev/null 2>&1; then
  (cd "$M" && shellcheck -s sh -S warning -e SC3043,SC2034,SC1091,SC2317 $SCRIPTS) || fail "shellcheck"
  ok "shellcheck"
fi

grep -qx 'id=magpie' "$M/module.prop" || fail "module.prop id"
grep -q '^updateJson=https://github.com/hacksynth/magpie-ksu/releases/latest/download/update.json$' "$M/module.prop" \
  || fail "module.prop updateJson"
ok "module.prop"

# 生命周期：假 magpie 二进制 + 隔离目录。
tmp="$(mktemp -d)"
trap 'sh "$tmp/mod/magpiectl" service stop >/dev/null 2>&1 || true; rm -rf "$tmp"' EXIT
cp -a "$M" "$tmp/mod"
cat > "$tmp/mod/bin/magpie" <<'F'
#!/bin/sh
[ "$1" = serve ] || { echo "cli:$*"; exit 0; }
echo "fake serve $* key=$MAGPIE_WEB_KEY home=$HOME"
trap 'exit 0' TERM
while :; do sleep 1; done
F
chmod 755 "$tmp/mod/bin/magpie"
export MAGPIE_MODDIR="$tmp/mod" MAGPIE_DATA_DIR="$tmp/data" MAGPIE_RUNTIME_DIR="$tmp/run"
ctl() { sh "$tmp/mod/magpiectl" "$@"; }

ctl service status >/dev/null && fail "初始应为 stopped" || true
ctl service start >/dev/null || fail "start"
ctl service status | grep -q '^running ' || fail "start 后应 running"
ctl service start | grep -q '已在运行' || fail "重复 start 应幂等"
grep -q -- "--web=127.0.0.1:3430" "$tmp/data/logs/serve.log" || fail "--web 参数"
grep -q "home=$tmp/data/home" "$tmp/data/logs/serve.log" || fail "HOME 隔离"
key="$(cat "$tmp/data/web.key")"
[ "${#key}" -eq 48 ] || fail "web.key 长度"
[ "$(ctl url)" = "http://127.0.0.1:3430/?k=$key" ] || fail "url"
[ "$(ctl addr)" = "127.0.0.1:3425" ] || fail "addr"
ctl service restart >/dev/null || fail "restart"
[ "$(cat "$tmp/data/web.key")" = "$key" ] || fail "web.key 应跨重启保持"
ctl service toggle >/dev/null || fail "toggle stop"
ctl service status >/dev/null && fail "toggle 后应 stopped" || true
ok "service start/stop/restart/toggle"

[ "$(ctl autostart status)" = on ] || fail "默认自启"
ctl autostart off >/dev/null && [ "$(ctl autostart status)" = off ] || fail "autostart off"
ctl autostart on >/dev/null && [ "$(ctl autostart status)" = on ] || fail "autostart on"
ok "autostart"

sed -i 's/^WEB_ENABLE=.*/WEB_ENABLE=0/' "$tmp/data/magpie.conf"
ctl service start >/dev/null
grep -q -- "--web" "$tmp/data/logs/serve.log" && fail "WEB_ENABLE=0 不应带 --web" || true
ctl service stop >/dev/null
ok "WEB_ENABLE=0"

[ "$(ctl cli provider list)" = "cli:provider list" ] || fail "cli 透传"
ok "cli 透传"
ctl info | grep -qx 'status=stopped' || fail "info status"
ctl info | grep -qx 'addr=127.0.0.1:3425' || fail "info addr"
ctl config set MAGPIE_ADDR 0.0.0.0:4000 || fail "config set"
ctl info | grep -qx 'addr=0.0.0.0:4000' || fail "config set 生效"
ctl config set WEB_ADDR 0.0.0.0:4001 && ctl url | grep -q '^http://127.0.0.1:4001/' || fail "url 回环替换"
ctl config set MAGPIE_ADDR 'x;rm -rf /' 2>/dev/null && fail "应拒绝非法值" || true
ctl config set EVIL 1 2>/dev/null && fail "应拒绝未知键" || true
ctl config set WEB_ENABLE 2 2>/dev/null && fail "WEB_ENABLE 校验" || true
ctl log 5 module | grep -q '已停止' || fail "模块日志"
ok "info / config / log"
printf '全部通过\n'
