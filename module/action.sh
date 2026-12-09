#!/system/bin/sh
MODDIR=${0%/*}
. "$MODDIR/env.sh"
if pid=$(magpie_pid); then
  echo "magpie is running (pid $pid). Restarting..."
  magpie_stop
else
  echo "magpie is not running. Starting..."
fi
magpie_start
sleep 2
if pid=$(magpie_pid); then
  echo "OK, pid $pid"
  echo "Gateway: http://$MAGPIE_ADDR"
  [ "$WEB_ENABLE" = "1" ] && echo "Web UI:  $(web_url)"
else
  echo "Failed to start. Last log lines:"
  tail -n 20 "$LOGDIR/serve.log"
fi
