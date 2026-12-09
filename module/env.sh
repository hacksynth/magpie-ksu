# shellcheck shell=sh
# Shared environment for service.sh, action.sh and the `magpie` wrapper.
MODDIR="${MODDIR:-/data/adb/modules/magpie}"
MAGPIE_BIN="$MODDIR/bin/magpie"
DATA=/data/adb/magpie
CONF="$DATA/magpie.conf"
LOGDIR="$DATA/logs"
PIDFILE="$DATA/magpie.pid"

# defaults, overridable in $CONF
MAGPIE_ADDR=127.0.0.1:3425
WEB_ENABLE=1
WEB_ADDR=127.0.0.1:3430
[ -f "$CONF" ] && . "$CONF"

export HOME="$DATA/home"
export XDG_CONFIG_HOME="$DATA/config"
export XDG_CACHE_HOME="$DATA/cache"
export XDG_DATA_HOME="$DATA/data"
export XDG_STATE_HOME="$DATA/state"
export TMPDIR="$DATA/tmp"
export MAGPIE_ADDR
export PATH="$MODDIR/bin:$PATH"

mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME" "$XDG_STATE_HOME" "$TMPDIR" "$LOGDIR"

# A fixed web key so the page link survives restarts.
if [ ! -s "$DATA/web.key" ]; then
  (head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n') > "$DATA/web.key"
  chmod 600 "$DATA/web.key"
fi
export MAGPIE_WEB_KEY="$(cat "$DATA/web.key")"

magpie_pid() {
  [ -f "$PIDFILE" ] || return 1
  pid=$(cat "$PIDFILE")
  [ -n "$pid" ] && [ -d "/proc/$pid" ] && grep -q magpie "/proc/$pid/cmdline" 2>/dev/null && echo "$pid"
}

magpie_start() {
  magpie_pid >/dev/null && return 0
  if [ "$WEB_ENABLE" = "1" ]; then set -- serve "--web=$WEB_ADDR"; else set -- serve; fi
  [ -f "$LOGDIR/serve.log" ] && mv -f "$LOGDIR/serve.log" "$LOGDIR/serve.old.log"
  cd "$HOME" || return 1
  nohup "$MAGPIE_BIN" "$@" >"$LOGDIR/serve.log" 2>&1 &
  echo $! > "$PIDFILE"
}

magpie_stop() {
  pid=$(magpie_pid) || return 0
  kill "$pid" 2>/dev/null
  i=0; while [ -d "/proc/$pid" ] && [ $i -lt 20 ]; do sleep 0.5; i=$((i+1)); done
  [ -d "/proc/$pid" ] && kill -9 "$pid" 2>/dev/null
  rm -f "$PIDFILE"
}

web_url() { echo "http://$WEB_ADDR/?k=$MAGPIE_WEB_KEY"; }
