#!/bin/bash
# Smoke test: POST one real audio file to /transcribe and print status, time and text.
# This is the ONLY real GPU probe: /health never touches the GPU.
# Usage: STT_URL=http://127.0.0.1:8000 STT_AUTH_TOKEN=... bash tools/test_transcribe.sh sample.wav
# Needs: curl (and jq for the pretty text line; optional).
set -euo pipefail
audio="${1:?usage: test_transcribe.sh <audio-file>}"
url="${STT_URL:-http://127.0.0.1:8000}"
out="$(mktemp)"
trap 'rm -f "$out"' EXIT
auth=()
[ -n "${STT_AUTH_TOKEN:-}" ] && auth=(-H "Authorization: Bearer ${STT_AUTH_TOKEN}")
res=$(curl -sS -o "$out" -w '%{http_code} %{time_total}' "${auth[@]}" -F "audio=@${audio}" "${url}/transcribe")
echo "http_code seconds: ${res}"
if command -v jq >/dev/null; then
  jq -r '"text: \(.text)\nrtf: \(.rtf)  audio_seconds: \(.audio_seconds)\navg_logprob_mean: \(.confidence.avg_logprob_mean)  no_speech_prob_max: \(.confidence.no_speech_prob_max)"' "$out"
else
  cat "$out"; echo
fi
case "${res%% *}" in 200) ;; *) exit 1;; esac
