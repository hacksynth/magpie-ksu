#!/system/bin/sh
#######################################
# 文件: customize.sh
# 功能: 选择数据保留方式、解压校验模块；开机状态下升级时在后台热切换模块目录，无需重启。
# 用法: 由模块管理器加载；--apply-update 仅供本脚本后台提交使用。
# 依赖: 管理器 ui_print/grep_prop、BusyBox、getevent、su。
#######################################

SKIPUNZIP=1
umask 077
MODULE_ID=magpie
DATA_DIR=/data/adb/magpie
LIVE_DIR=/data/adb/modules/magpie
EXECUTABLE_FILES="bin/magpie magpiectl service.sh action.sh uninstall.sh"
INSTALL_MODE=fresh
BACKGROUND=false
KEY_PID=""

if [ "${1:-}" = --apply-update ]; then
  [ "$#" -eq 4 ] || exit 2
  BACKGROUND=true
  INSTALLER_PID="$2"
  MODPATH="$3"
  LIVE_DIR="$4"
fi

print_title() {
  ui_print ""
  ui_print "━━━━━━━━━━━━━━━━━━━━━━━━━"
  ui_print "  $1"
  ui_print "━━━━━━━━━━━━━━━━━━━━━━━━━"
  ui_print ""
}
print_step() { ui_print "▶ $1"; }
print_ok() { ui_print "  ✓ $1"; }
print_warn() { ui_print "  ⚠ $1"; }
print_error() { ui_print "  ✗ $1"; }

stop_key_listener() {
  if [ -n "$KEY_PID" ]; then
    kill "$KEY_PID" 2>/dev/null || true
    wait "$KEY_PID" 2>/dev/null || true
    exec 8<&-
  fi
  KEY_PID=""
}

#######################################
# 参数: $1 等待秒数。
# 返回: 0=完成；写入 VOLUME_KEY（up|down|timeout）。
#######################################
wait_volume_key() {
  local remaining="$1" event
  VOLUME_KEY=timeout
  if [ -z "$KEY_PID" ]; then
    : > "$INSTALL_TMP/keys" || return 1
    getevent -lq > "$INSTALL_TMP/keys" 2>/dev/null &
    KEY_PID=$!
    exec 8<"$INSTALL_TMP/keys"
  fi
  while [ "$remaining" -gt 0 ]; do
    while IFS= read -r event <&8; do
      # 只处理按下事件，避免抬起或长按重复改变选项。
      case "$event" in
        *EV_KEY*KEY_VOLUMEUP*DOWN*|*EV_KEY*KEY_VOLUMEUP*00000001*) VOLUME_KEY=up; return 0 ;;
        *EV_KEY*KEY_VOLUMEDOWN*DOWN*|*EV_KEY*KEY_VOLUMEDOWN*00000001*) VOLUME_KEY=down; return 0 ;;
      esac
    done
    sleep 1
    remaining=$((remaining - 1))
  done
}

has_existing_data() { [ -d "$DATA_DIR" ] && [ -n "$(ls -A "$DATA_DIR" 2>/dev/null)" ]; }

#######################################
# 参数: 无。
# 返回: 0=已确认，1=取消；写入 INSTALL_MODE（preserve|fresh）。
#######################################
choose_install_mode() {
  if ! has_existing_data; then
    INSTALL_MODE=fresh
    print_step "未发现现有数据，将执行全新安装"
    return 0
  fi
  INSTALL_MODE=preserve
  print_title "选择安装方式"
  ui_print "  [音量+] 保留现有数据（默认，10 秒无操作）"
  ui_print "  [音量-] 全新安装（清除配置、登录、密钥与日志）"
  wait_volume_key 10 || return 1
  stop_key_listener
  [ "$VOLUME_KEY" = down ] || { print_ok "保留现有数据"; return 0; }
  print_warn "全新安装将清除 $DATA_DIR 下的全部数据"
  ui_print "  [音量-] 再次确认  [音量+] 改为保留数据；10 秒无操作取消安装"
  wait_volume_key 10 || return 1
  stop_key_listener
  case "$VOLUME_KEY" in
    down) INSTALL_MODE=fresh; print_ok "全新安装" ;;
    up) INSTALL_MODE=preserve; print_ok "保留现有数据" ;;
    *) print_error "未确认，已取消安装，现有数据未修改"; return 1 ;;
  esac
}

# 参数: 无。
# 返回: 0=包结构有效，1=缺少文件。
validate_stage() {
  grep -qx "id=$MODULE_ID" "$MODPATH/module.prop" || return 1
  local entry
  for entry in bin/magpie magpiectl service.sh action.sh magpie.conf.default magpie.version; do
    [ -s "$MODPATH/$entry" ] || return 1
  done
}

# 参数: 无。
# 返回: 0=成功，1=失败。
set_permissions() {
  chown -R 0:0 "$MODPATH" || return 1
  chcon -R u:object_r:system_file:s0 "$MODPATH" 2>/dev/null || true
  find "$MODPATH" -type d -exec chmod 0755 {} + && find "$MODPATH" -type f -exec chmod 0644 {} + || return 1
  local entry
  for entry in $EXECUTABLE_FILES; do
    [ ! -f "$MODPATH/$entry" ] || chmod 0755 "$MODPATH/$entry" || return 1
  done
}

# 参数: 无。
# 返回: 0=数据目录就绪。
prepare_data() {
  if [ "$INSTALL_MODE" = fresh ] && [ -d "$DATA_DIR" ]; then
    [ ! -x "$LIVE_DIR/magpiectl" ] || "$LIVE_DIR/magpiectl" service stop >/dev/null 2>&1 || true
    rm -rf "$DATA_DIR" || return 1
  fi
  mkdir -p "$DATA_DIR" && chmod 0700 "$DATA_DIR" || return 1
  [ -f "$DATA_DIR/magpie.conf" ] || cp "$MODPATH/magpie.conf.default" "$DATA_DIR/magpie.conf"
}

# 参数: 无。
# 返回: 0=完成（APK 安装失败不阻塞模块安装）。
install_bundled_manager() {
  local apk="$MODPATH/Magpie.apk" tmp_apk output
  [ -s "$apk" ] || return 0
  if [ "${BOOTMODE:-false}" != true ]; then
    print_warn "Recovery 环境无法安装管理器，请开机后从 Release 下载 APK"
    rm -f "$apk"
    return 0
  fi
  print_title "Magpie 管理器"
  ui_print "  [音量+] 安装或更新管理器（默认，10 秒无操作）"
  ui_print "  [音量-] 跳过"
  wait_volume_key 10 || true
  stop_key_listener
  if [ "$VOLUME_KEY" = down ]; then
    print_step "已跳过管理器安装"
  else
    # PackageManager 无法读取 /data/adb 下的文件，先复制到 shell 可读的临时目录。
    tmp_apk="/data/local/tmp/magpie-manager-$$.apk"
    cp "$apk" "$tmp_apk" && chmod 0644 "$tmp_apk" && chcon u:object_r:apk_data_file:s0 "$tmp_apk" 2>/dev/null
    if output="$(pm install -r "$tmp_apk" < /dev/null 2>&1)"; then
      print_ok "管理器安装成功"
    else
      print_warn "管理器安装失败，模块安装继续"
      ui_print "  $output"
    fi
    rm -f "$tmp_apk"
  fi
  rm -f "$apk"
}

write_log() {
  mkdir -p "$DATA_DIR/logs" 2>/dev/null || return 0
  printf '[%s] [%s] [module.update] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" \
    >> "$DATA_DIR/logs/module.log" 2>/dev/null || true
}

#######################################
# 参数: 无。
# 返回: 0=已热切换，1=未完成（保留管理器的重启更新路径）。
#######################################
apply_hot_update() {
  local elapsed=0 was_running=false backup
  # 等安装器退出并写入 update 标记后再切换，避免与管理器的复制步骤竞争。
  while [ -d "/proc/$INSTALLER_PID" ] || [ ! -f "$LIVE_DIR/update" ]; do
    [ "$elapsed" -lt 60 ] || return 1
    sleep 1
    elapsed=$((elapsed + 1))
  done
  sleep 3
  validate_stage && [ -f "$LIVE_DIR/update" ] || return 1
  if "$LIVE_DIR/magpiectl" service status >/dev/null 2>&1; then was_running=true; fi
  "$LIVE_DIR/magpiectl" service stop >/dev/null 2>&1 || return 1
  backup="$(dirname "$LIVE_DIR")/.magpie.install-backup.$$"
  [ ! -e "$backup" ] || return 1
  rm -f "$MODPATH/update"
  mv "$LIVE_DIR" "$backup" || return 1
  if ! mv "$MODPATH" "$LIVE_DIR"; then
    mv "$backup" "$LIVE_DIR" || write_log ERROR "模块目录恢复失败，请勿重启并检查安装目录"
    [ "$was_running" = false ] || "$LIVE_DIR/magpiectl" service start >/dev/null 2>&1
    return 1
  fi
  rm -rf "$backup"
  write_log INFO "后台热更新完成：$(cat "$LIVE_DIR/magpie.version" 2>/dev/null)"
  [ "$was_running" = false ] || "$LIVE_DIR/magpiectl" service start >/dev/null 2>&1 \
    || write_log WARN "新版已应用，服务恢复失败"
}

schedule_hot_update() {
  command -v su >/dev/null 2>&1 || return 1
  [ -x "$LIVE_DIR/magpiectl" ] || return 1
  # 通过 stdin 传入脚本，安装器删除临时目录不影响后台提交。
  ( if command -v setsid >/dev/null 2>&1; then
      setsid nohup su -c "/system/bin/sh -s -- --apply-update '$$' '$MODPATH' '$LIVE_DIR'" < "$MODPATH/customize.sh"
    else
      nohup su -c "/system/bin/sh -s -- --apply-update '$$' '$MODPATH' '$LIVE_DIR'" < "$MODPATH/customize.sh"
    fi ) >/dev/null 2>&1 &
}

finish_install() {
  local result="$?"
  trap - EXIT HUP INT TERM
  stop_key_listener
  [ ! -d "${INSTALL_TMP:-}" ] || rm -rf "$INSTALL_TMP"
  return "$result"
}

if [ "$BACKGROUND" = true ]; then
  apply_hot_update || { write_log WARN "后台热更新未提交，重启后由管理器应用"; exit 1; }
  exit 0
fi

if [ "$ARCH" != arm64 ]; then
  abort "! 仅支持 arm64 设备（当前：$ARCH）"
fi

INSTALL_TMP="$(mktemp -d "${TMPDIR:-/dev/tmp}/magpie-install.XXXXXX")" || exit 1
trap finish_install EXIT
trap 'exit 1' HUP INT TERM

unzip -o "$ZIPFILE" module.prop magpie.version -d "$INSTALL_TMP" >/dev/null 2>&1 || exit 1
grep -qx "id=$MODULE_ID" "$INSTALL_TMP/module.prop" || exit 1
print_title "Magpie - LLM 网关"
ui_print "  模块版本: $(grep_prop version "$INSTALL_TMP/module.prop")"
ui_print "  magpie:   $(cat "$INSTALL_TMP/magpie.version")"
choose_install_mode || exit 1

print_title "安装模块"
print_step "解压与校验安装包..."
unzip -o "$ZIPFILE" -x 'META-INF/*' -d "$MODPATH" >/dev/null 2>&1 \
  && validate_stage && set_permissions \
  || { print_error "安装包或权限检查失败"; exit 1; }
print_ok "安装包校验通过"
install_bundled_manager
prepare_data || { print_error "数据目录准备失败"; exit 1; }
print_ok "数据目录：$DATA_DIR"

if [ "${BOOTMODE:-false}" = true ] && [ "$(cd "$MODPATH" && pwd -P)" != "$LIVE_DIR" ] && schedule_hot_update; then
  print_title "安装完成"
  ui_print "  正在后台应用新版本，无需重启设备"
  ui_print "  接下来约 3 秒请不要重启"
else
  print_title "安装完成"
  ui_print "  重启设备后生效；之后可点击模块操作按钮启停服务"
fi
ui_print "  网关 127.0.0.1:3425 · Web UI 127.0.0.1:3430"
finish_install
