#!/system/bin/sh
MODDIR=${0%/*}
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 2; done
sleep 5
. "$MODDIR/env.sh"
[ -f "$MODDIR/disable" ] && exit 0
magpie_start
