#!/bin/bash
# Rebuild magpie's config from environment variables on every boot,
# so a host without a persistent disk (e.g. Render free) loses nothing.
set -u
mkdir -p "$HOME"
add() { # add <preset> <env var name>
  local v="${!2:-}"
  [ -n "$v" ] && /magpie provider add "$1" "$v" >/dev/null 2>&1 && echo "provider $1 added"
}
add google GEMINI_API_KEY
add openrouter OPENROUTER_API_KEY
add groq GROQ_API_KEY
if [ -n "${MAGPIE_GATEWAY_KEY:-}" ]; then
  printf %s "$MAGPIE_GATEWAY_KEY" | /magpie gateway-key add Evalia --key - >/dev/null && echo "gateway key added"
else
  echo "MAGPIE_GATEWAY_KEY not set: outside callers will be refused" >&2
fi
export MAGPIE_ADDR="0.0.0.0:${PORT:-3425}"
exec /magpie serve
