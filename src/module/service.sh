#!/system/bin/sh
#######################################
# 文件: service.sh
# 功能: Magisk/KernelSU/APatch service 阶段启动桥接；按 AUTOSTART 决定是否开机启动。
# 用法: 由模块框架无参数调用。
# 依赖: magpiectl
#######################################

MODDIR="$(cd "$(dirname "$0")" && pwd)"
CTL="$MODDIR/magpiectl"

[ "$#" -eq 0 ] || {
  printf '%s\n' 'service.sh 仅供模块 service 阶段调用；请使用 magpiectl service 管理服务。' >&2
  exit 2
}
[ -x "$CTL" ] || exit 1

# 等待系统启动完成与网络栈就绪，避免 magpie 首次请求 DNS 失败。
until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 2; done
sleep 5

[ ! -f "$MODDIR/disable" ] || exit 0
[ "$("$CTL" autostart status)" = on ] || exit 0
exec "$CTL" service start
