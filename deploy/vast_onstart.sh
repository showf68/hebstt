#!/bin/bash
# HebSTT - one-click start on a Vast.ai machine (used by the public Vast template).
# What it does, every time the machine starts:
#   1. gets (or updates) this repository in /root/hebstt-src
#   2. installs HebSTT once (venv + official model, ~1.6 GB download)
#   3. makes sure a secret token exists (STT_AUTH_TOKEN from the template, or a new random one
#      saved in /root/STT_AUTH_TOKEN.txt, readable only by root)
#   4. starts the service on 0.0.0.0:8000, protected by that token, restarted if it ever stops
# Logs: /root/hebstt-onstart.log (install) and /root/hebstt-server.log (service).
set -uo pipefail
exec >> /root/hebstt-onstart.log 2>&1
echo "=== $(date -u +%FT%TZ) HebSTT onstart ==="

# Vast puts the template environment variables in /etc/environment; load them if present.
if [ -f /etc/environment ]; then set -a; . /etc/environment; set +a; fi

REPO_URL="${HEBSTT_REPO:-https://github.com/showf68/hebstt}"
SRC=/root/hebstt-src
export HEBSTT_HOME="${HEBSTT_HOME:-/root/hebstt}"

command -v git >/dev/null || { apt-get update -qq && apt-get install -y -qq git; }
command -v openssl >/dev/null || { apt-get update -qq && apt-get install -y -qq openssl; }

if [ -d "$SRC/.git" ]; then
  git -C "$SRC" pull -q --ff-only || echo "git pull failed, keeping the current copy"
else
  git clone -q "$REPO_URL" "$SRC" || { echo "git clone failed"; exit 1; }
fi

if [ ! -x "$HEBSTT_HOME/venv/bin/gunicorn" ] || [ ! -f "$HEBSTT_HOME/models/whisper-large-v3-turbo-ct2/model.bin" ]; then
  bash "$SRC/deploy/install.sh" || { echo "install failed"; exit 1; }
else
  # keep the server code in sync with the repository after an update
  cp "$SRC/server/hebstt_server.py" "$HEBSTT_HOME/"
  cp "$SRC"/deploy/*.sh "$HEBSTT_HOME/"
fi

if [ -z "${STT_AUTH_TOKEN:-}" ]; then
  if [ -s /root/STT_AUTH_TOKEN.txt ]; then
    STT_AUTH_TOKEN="$(cat /root/STT_AUTH_TOKEN.txt)"
  else
    STT_AUTH_TOKEN="$(openssl rand -hex 32)"
    umask 077; printf '%s' "$STT_AUTH_TOKEN" > /root/STT_AUTH_TOKEN.txt
    echo "new token written to /root/STT_AUTH_TOKEN.txt"
  fi
fi
export STT_AUTH_TOKEN
export STT_HOST="${STT_HOST:-0.0.0.0}"
export STT_PORT="${STT_PORT:-8000}"

pkill -f "hebstt_server:app" 2>/dev/null || true
nohup bash "$HEBSTT_HOME/run_forever.sh" >> /root/hebstt-server.log 2>&1 &
echo "service starting on ${STT_HOST}:${STT_PORT} (first model load takes some seconds)"
