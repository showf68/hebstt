#!/bin/bash
# Load test: N sequential requests, then bursts of K simultaneous requests, one CSV line each
# (phase,label,http,seconds). Samples the VRAM every 100 ms (peak printed at the end).
# Usage: STT_URL=... STT_AUTH_TOKEN=... bash tools/stress.sh sample.wav [SEQ=10] [BURST=5]
# Use a REAL recording of the kind your application sends (short command vs long dictation):
# the capacity table depends on the audio length.
set -euo pipefail
audio="${1:?usage: stress.sh <audio-file> [sequential_count] [burst_size]}"
seq_n="${2:-10}"
burst_n="${3:-5}"
url="${STT_URL:-http://127.0.0.1:8000}"
out="${STRESS_OUT:-/tmp/hebstt-stress}"
mkdir -p "$out"
csv="$out/latency.csv"; gpu="$out/gpu.csv"; flag="$out/sampling.done"
rm -f "$flag"
printf 'phase,label,http,seconds\n' > "$csv"; : > "$gpu"
auth=()
[ -n "${STT_AUTH_TOKEN:-}" ] && auth=(-H "Authorization: Bearer ${STT_AUTH_TOKEN}")

record() {  # $1 phase
  local r
  r=$(curl -sS -o /dev/null -w '%{http_code},%{time_total}' "${auth[@]}" -F "audio=@${audio}" "${url}/transcribe" || echo "000,0")
  printf '%s,stt,%s\n' "$1" "$r" >> "$csv"
}
sampler() {
  while [ ! -e "$flag" ]; do
    nvidia-smi --query-gpu=timestamp,memory.used,memory.free,utilization.gpu --format=csv,noheader,nounits >> "$gpu" 2>/dev/null || true
    sleep 0.1
  done
}
sampler & spid=$!
trap 'touch "$flag"' EXIT

echo "=== SEQUENTIAL ${seq_n}x ==="
for _ in $(seq "$seq_n"); do record sequential; done
echo "=== BURST ${burst_n} simultaneous ==="
pids=()
for _ in $(seq "$burst_n"); do record "burst-${burst_n}" & pids+=($!); done
for p in "${pids[@]}"; do wait "$p"; done

touch "$flag"; wait "$spid" 2>/dev/null || true
echo "=== SUMMARY (p50 / p95 / max seconds) ==="
python3 "$(dirname "$0")/summarize_latency.py" "$csv"
echo "=== GPU ==="
awk -F, 'BEGIN{mem=-1;min=999999} {m=$2+0; f=$3+0; if(m>mem)mem=m; if(f<min)min=f} END{print "peak_used_MiB=" mem "  min_free_MiB=" min}' "$gpu"
