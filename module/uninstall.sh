#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/env.sh"
magpie_stop
# Config, sign-ins and keys stay in /data/adb/magpie. Remove by hand:
#   rm -rf /data/adb/magpie
