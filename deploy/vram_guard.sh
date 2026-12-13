#!/bin/bash
# VRAM guard: run every minute from cron on the GPU machine.
#   * (re)starts the HebSTT program if it is not RUNNING and there is enough free VRAM;
#   * when free VRAM drops below VRAM_GUARD_MIN_MIB and SHED_SVC (another GPU service that shares
#     the card) is set, restarts that service (cooldown 30 min) to give the memory back.
# Why it exists: a neighbouring service that slowly eats VRAM makes the model fail to LOAD
# ("CUDA failed with error out of memory"), the program ends FATAL, and Supervisor does not retry
# after FATAL. The symptom is a 502/500 on every request while the GPU looks present.
# Cron:  * * * * * /root/hebstt/vram_guard.sh
# Log:   $GUARD_LOG (default /var/log/hebstt_vram_guard.log). Serialised by flock.
export PATH=/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH
PROGRAM="${PROGRAM:-hebstt}"
SHED_SVC="${SHED_SVC:-}"            # optional: name of ANOTHER supervisor program that can be restarted
MIN_MIB="${VRAM_GUARD_MIN_MIB:-2800}"
START_MIN_MIB="${VRAM_GUARD_START_MIN_MIB:-2600}"   # the model needs ~2.35 GB to load
LOG="${GUARD_LOG:-/var/log/hebstt_vram_guard.log}"
STAMP=/var/run/hebstt_vram_guard.stamp
exec 9>/var/run/hebstt_vram_guard.lock
flock -n 9 || exit 0
say() { echo "$(date -u +%FT%TZ) $*" >> "$LOG"; }
free=$(nvidia-smi --query-gpu=memory.free --format=csv,noheader,nounits | head -1 | tr -d ' ')
case "$free" in ''|*[!0-9]*) say "ERROR reading nvidia-smi: '$free'"; exit 0;; esac
state=$(supervisorctl status "$PROGRAM" 2>/dev/null | awk '{print $2}')
now=$(date +%s)
last=$(cat "$STAMP" 2>/dev/null || echo 0)
shed() {  # $1 = reason ; $2 = "force" to ignore the cooldown
  [ -n "$SHED_SVC" ] || { say "LOW free=${free} state=${state}: no SHED_SVC configured, nothing to restart"; return 1; }
  if [ "$2" != "force" ] && [ $((now - last)) -lt 1800 ]; then
    say "LOW free=${free} state=${state} but ${SHED_SVC} cooldown active ($((now - last)) s)"; return 1
  fi
  say "SHED free=${free} state=${state}: $1 -> restart ${SHED_SVC}"
  supervisorctl restart "$SHED_SVC" >> "$LOG" 2>&1
  echo "$now" > "$STAMP"
  sleep 15
  free=$(nvidia-smi --query-gpu=memory.free --format=csv,noheader,nounits | head -1 | tr -d ' ')
  say "after restart ${SHED_SVC} free=${free}"
}
if [ "$state" != "RUNNING" ]; then
  [ "$free" -lt "$START_MIN_MIB" ] && shed "${PROGRAM} stopped (${state}) and VRAM insufficient" force
  if [ "${free:-0}" -ge "$START_MIN_MIB" ]; then
    say "${PROGRAM}=${state} free=${free}: start"
    supervisorctl start "$PROGRAM" >> "$LOG" 2>&1
  fi
  exit 0
fi
[ "$free" -lt "$MIN_MIB" ] && shed "free VRAM below ${MIN_MIB} MiB"
exit 0
