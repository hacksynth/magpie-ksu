#!/system/bin/sh
#######################################
# 文件: action.sh
# 功能: 模块管理器操作按钮入口：切换 magpie 服务状态并显示访问地址。
# 用法: 由 Magisk/KernelSU/APatch 管理器点击模块操作按钮时调用。
# 依赖: magpiectl
#######################################

MODDIR="${0%/*}"
CTL="$MODDIR/magpiectl"

[ -x "$CTL" ] || { printf '%s\n' '缺少 magpiectl，无法执行服务操作。' >&2; exit 1; }
[ "$#" -eq 0 ] || { printf '%s\n' 'action.sh 仅供模块管理器调用。' >&2; exit 2; }

printf '%s\n' '==================================='
printf '%s\n' ' Magpie 服务操作'
printf '%s\n' '==================================='
"$CTL" service toggle
status=$?
if "$CTL" service status >/dev/null; then
  printf ' 网关:   http://%s\n' "$("$CTL" addr)"
  printf ' Web UI: %s\n' "$("$CTL" url)"
elif [ "$status" -ne 0 ]; then
  printf '%s\n' ' 最近日志:'
  "$CTL" log 15
fi
printf '%s\n' '==================================='
exit "$status"
