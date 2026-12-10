#!/system/bin/sh
#######################################
# 文件: uninstall.sh
# 功能: 卸载时优雅停止 magpie 并清理 /dev/magpie 运行时状态。
# 用法: 由管理器在卸载时自动调用。
# 说明: 配置、登录与密钥保留在 /data/adb/magpie，如需彻底清除请手动删除。
#######################################

MODDIR="${0%/*}"
[ ! -x "$MODDIR/magpiectl" ] || "$MODDIR/magpiectl" service stop >/dev/null 2>&1 || true
rm -rf /dev/magpie 2>/dev/null || true
