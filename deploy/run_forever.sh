#!/bin/bash
# For machines WITHOUT Supervisor (plain Docker image): keep HebSTT running, restart it if the
# gunicorn master itself ever exits. (A dead worker is already respawned by gunicorn.)
# Typical use, as the instance "on-start" script:
#   nohup bash /root/hebstt/run_forever.sh >> /var/log/hebstt.log 2>&1 &
# STT_AUTH_TOKEN must be in the environment (e.g. exported by the on-start script).
set -u
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
while true; do
  bash "${here}/run_server.sh"
  code=$?
  # exit 2 = refused to start (exposed without token): do not loop on a configuration error
  [ "$code" -eq 2 ] && { echo "run_server.sh refused to start (code 2), not retrying" >&2; exit 2; }
  echo "$(date -u +%FT%TZ) server exited with code ${code}, restarting in 5 s" >&2
  sleep 5
done
