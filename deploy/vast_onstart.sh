#!/bin/bash
# HebSTT - one-click start on a Vast.ai machine (used by the public Vast template).
# Template on-start command:
#   curl -fsSL https://raw.githubusercontent.com/showf68/hebstt/main/deploy/vast_onstart.sh -o /root/hebstt_onstart.sh && bash /root/hebstt_onstart.sh
# What it does, every time the machine starts:
#   1. gets (or updates) this repository in /root/hebstt-src
#   2. installs HebSTT once (venv + official model, ~1.6 GB download)
#   3. makes sure a secret token exists (STT_AUTH_TOKEN from the template, or a new random one
#      saved in /root/STT_AUTH_TOKEN.txt, readable only by root)
#   4. starts the service on 0.0.0.0:8000, protected by that token, restarted if it ever stops
# Logs: /root/hebstt-onstart.log (install) and /root/hebstt-server.log (service).
set -uo pipefail
# HEBSTT_FOREGROUND=1 (plain "docker run" of the ready-made image): log to the console, stay in front.
[ "${HEBSTT_FOREGROUND:-0}" = "1" ] || exec >> /root/hebstt-onstart.log 2>&1
echo "=== $(date -u +%FT%TZ) HebSTT onstart ==="

# Vast puts the template environment variables in /etc/environment; load them if present.
# HEBSTT_FOREGROUND is decided by whoever starts this script, never by /etc/environment.
_fg="${HEBSTT_FOREGROUND:-0}"
if [ -f /etc/environment ]; then set -a; . /etc/environment; set +a; fi
HEBSTT_FOREGROUND="$_fg"

REPO_URL="${HEBSTT_REPO:-https://github.com/showf68/hebstt}"
SRC=/root/hebstt-src
# Ready-made image (ghcr.io/showf68/hebstt): everything is already in /opt/hebstt, nothing to install.
if [ -z "${HEBSTT_HOME:-}" ] && [ -x /opt/hebstt/venv/bin/gunicorn ]; then HEBSTT_HOME=/opt/hebstt; fi
export HEBSTT_HOME="${HEBSTT_HOME:-/root/hebstt}"
PREBUILT=0
[ -x "$HEBSTT_HOME/venv/bin/gunicorn" ] && [ -f "$HEBSTT_HOME/models/whisper-large-v3-turbo-ct2/model.bin" ] && [ -f "$HEBSTT_HOME/.prebuilt" ] && PREBUILT=1

if [ "$PREBUILT" = "1" ]; then
  echo "ready-made image: skipping download and install"
else
command -v git >/dev/null || { apt-get update -qq && apt-get install -y -qq git; }
command -v openssl >/dev/null || { apt-get update -qq && apt-get install -y -qq openssl; }

if [ -d "$SRC/.git" ]; then
  git -C "$SRC" pull -q --ff-only || echo "git pull failed, keeping the current copy"
else
  git clone -q "$REPO_URL" "$SRC" || { echo "git clone failed"; exit 1; }
fi

if [ ! -x "$HEBSTT_HOME/venv/bin/gunicorn" ] || [ ! -f "$HEBSTT_HOME/models/whisper-large-v3-turbo-ct2/model.bin" ]; then
  bash "$SRC/deploy/install.sh" || { echo "install failed"; exit 1; }
  cp "$SRC/requirements.txt" "$HEBSTT_HOME/.requirements.installed"
elif ! cmp -s "$SRC/requirements.txt" "$HEBSTT_HOME/.requirements.installed"; then
  # the update changed the Python dependencies: reinstall (model already there, kept)
  echo "requirements.txt changed: reinstalling dependencies"
  bash "$SRC/deploy/install.sh" || { echo "install failed"; exit 1; }
  cp "$SRC/requirements.txt" "$HEBSTT_HOME/.requirements.installed"
else
  # keep the server code in sync with the repository after an update
  cp "$SRC/server/hebstt_server.py" "$HEBSTT_HOME/"
  cp "$SRC"/deploy/*.sh "$HEBSTT_HOME/"
fi
fi

if [ -z "${STT_AUTH_TOKEN:-}" ]; then
  if [ -s /root/STT_AUTH_TOKEN.txt ]; then
    STT_AUTH_TOKEN="$(cat /root/STT_AUTH_TOKEN.txt)"
  else
    STT_AUTH_TOKEN="$(openssl rand -hex 32)"
    umask 077; printf '%s' "$STT_AUTH_TOKEN" > /root/STT_AUTH_TOKEN.txt
    echo "new token written to /root/STT_AUTH_TOKEN.txt"
    # plain "docker run": show it once in the container log so the user can copy it
    [ "${HEBSTT_FOREGROUND:-0}" = "1" ] && echo "STT_AUTH_TOKEN=${STT_AUTH_TOKEN}"
  fi
fi
export STT_AUTH_TOKEN
export STT_HOST="${STT_HOST:-0.0.0.0}"
export STT_PORT="${STT_PORT:-8000}"

# Stop a previous copy. The [h] trick keeps pkill from matching its own command line (or this
# script's text when it is passed with bash -c): without it the script killed itself here (2026-12-13).
pkill -f "[r]un_forever.sh" 2>/dev/null || true
pkill -f "[h]ebstt_server:app" 2>/dev/null || true
# wait (max 20 s) until the old copy is really gone, so the new one does not hit "Address already in use"
for _ in $(seq 1 20); do pgrep -f "[h]ebstt_server:app" >/dev/null || break; sleep 1; done
sleep 1
if [ "${HEBSTT_FOREGROUND:-0}" = "1" ]; then
  echo "service starting on ${STT_HOST}:${STT_PORT}"
  exec bash "$HEBSTT_HOME/run_forever.sh"
fi
nohup bash "$HEBSTT_HOME/run_forever.sh" >> /root/hebstt-server.log 2>&1 &
echo "service starting on ${STT_HOST}:${STT_PORT} (first model load takes some seconds)"
