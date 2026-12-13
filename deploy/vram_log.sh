#!/bin/bash
# VRAM sampler (read-only). Run every minute from cron:  * * * * * /root/hebstt/vram_log.sh
# Takes 6 samples 10 s apart (to catch short spikes) and appends them to $VRAM_LOG.
# Marks a line LOW when free VRAM < 3000 MiB (the model needs ~2350 MiB to load).
# SERVICES = space-separated supervisor program names whose VRAM use you want to see.
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH
LOG="${VRAM_LOG:-/var/log/hebstt_vram.log}"
SERVICES="${SERVICES:-hebstt}"
sample() {
  ts=$(date -u +%FT%TZ)
  free=$(nvidia-smi --query-gpu=memory.free --format=csv,noheader,nounits | head -1 | tr -d ' ')
  apps=$(nvidia-smi --query-compute-apps=pid,used_memory --format=csv,noheader,nounits)
  line="$ts free=${free}MiB"
  [ "${free:-99999}" -lt 3000 ] && line="$line LOW"
  for p in $SERVICES; do
    pid=$(supervisorctl pid "$p" 2>/dev/null | tr -d ' ')
    case "$pid" in ''|*[!0-9]*) continue;; esac
    pids="$pid $(pgrep -P "$pid" | tr '\n' ' ')"
    used=$(echo "$apps" | awk -F', ' -v P=" $pids " 'index(P," "$1" ")>0{s+=$2}END{print s+0}')
    line="$line $p=${used}"
  done
  echo "$line" >> "$LOG"
}
for i in 1 2 3 4 5 6; do sample; [ "$i" -lt 6 ] && sleep 10; done
# Simple rotation: keep the last 200000 lines when the file exceeds 250000.
[ "$(wc -l < "$LOG")" -gt 250000 ] && tail -n 200000 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
exit 0
