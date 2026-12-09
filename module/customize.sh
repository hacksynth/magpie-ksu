# shellcheck shell=sh
SKIPUNZIP=0
if [ "$ARCH" != "arm64" ]; then
  abort "! magpie module only ships an arm64 binary (device: $ARCH)"
fi
[ -f "$MODPATH/bin/magpie" ] || abort "! bin/magpie missing from the zip"

DATA=/data/adb/magpie
mkdir -p "$DATA"
if [ ! -f "$DATA/magpie.conf" ]; then
  cp "$MODPATH/magpie.conf.example" "$DATA/magpie.conf"
fi

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/bin/magpie" 0 0 0755
set_perm "$MODPATH/system/bin/magpie" 0 0 0755
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/action.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
chmod 700 "$DATA"

ui_print "- magpie $(cat "$MODPATH/magpie.version" 2>/dev/null)"
ui_print "- data/config: $DATA (kept across updates)"
ui_print "- gateway: 127.0.0.1:3425  web UI: 127.0.0.1:3430"
ui_print "- reboot, then tap Action (or open WebUI) for the link"
