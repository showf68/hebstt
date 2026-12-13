#!/bin/bash
# Restart the HebSTT supervisor program, wait until /health answers, then POST a real audio file
# (a cold first request is slower: this measures it). Run ON the GPU machine.
# Usage: PROGRAM=hebstt STT_URL=http://127.0.0.1:8000 STT_AUTH_TOKEN=... bash tools/restart_and_probe.sh sample.wav
set -euo pipefail
audio="${1:?usage: restart_and_probe.sh <audio-file>}"
program="${PROGRAM:-hebstt}"
url="${STT_URL:-http://127.0.0.1:8000}"
auth=()
[ -n "${STT_AUTH_TOKEN:-}" ] && auth=(-H "Authorization: Bearer ${STT_AUTH_TOKEN}")
supervisorctl stop "$program"
start_ms=$(date +%s%3N)
supervisorctl start "$program" &
sup=$!
while ! curl -fsS "${url}/health" >/dev/null 2>&1; do
  [ $(( $(date +%s%3N) - start_ms )) -gt 120000 ] && { echo "TIMEOUT waiting for /health" >&2; exit 1; }
  sleep 0.2
done
echo "health_ms=$(( $(date +%s%3N) - start_ms ))"
curl -sS -o /dev/null -w 'first_request http=%{http_code} seconds=%{time_total}\n' "${auth[@]}" -F "audio=@${audio}" "${url}/transcribe"
wait "$sup"
supervisorctl status "$program"
nvidia-smi --query-gpu=memory.used,memory.free,utilization.gpu --format=csv,noheader,nounits
