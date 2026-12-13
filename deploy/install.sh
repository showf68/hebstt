#!/bin/bash
# Install HebSTT in HEBSTT_HOME (default: ~/hebstt): venv + dependencies + the OFFICIAL model.
# Usage: bash deploy/install.sh            (run from the repository root, on the GPU machine)
# Needs: python3 (3.10+), python3-venv, an NVIDIA driver (nvidia-smi must work), internet access.
set -euo pipefail

HEBSTT_HOME="${HEBSTT_HOME:-$HOME/hebstt}"
MODEL_REPO="${STT_MODEL_REPO:-ivrit-ai/whisper-large-v3-turbo-ct2}"
# Pinned commit of the official repo (published on Hugging Face, verified 2026-12-13).
# Set STT_MODEL_REVISION=main to follow the latest instead.
MODEL_REVISION="${STT_MODEL_REVISION:-72ad623a37947395efcc3933132353790e5a12f5}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

command -v nvidia-smi >/dev/null || { echo "nvidia-smi not found: no NVIDIA driver on this machine" >&2; exit 1; }
nvidia-smi --query-gpu=name,memory.total --format=csv,noheader

mkdir -p "${HEBSTT_HOME}/models"
cp "${HERE}/server/hebstt_server.py" "${HEBSTT_HOME}/"
cp "${HERE}"/deploy/*.sh "${HERE}/deploy/hebstt.supervisor.conf" "${HEBSTT_HOME}/"
cp -r "${HERE}/tools" "${HEBSTT_HOME}/"
python3 -m venv "${HEBSTT_HOME}/venv"
"${HEBSTT_HOME}/venv/bin/pip" install --upgrade pip
"${HEBSTT_HOME}/venv/bin/pip" install -r "${HERE}/requirements.txt"
# A known pitfall: an outdated brotli breaks some Hugging Face downloads.
"${HEBSTT_HOME}/venv/bin/pip" install -U brotli

"${HEBSTT_HOME}/venv/bin/python" - <<PY
from huggingface_hub import snapshot_download
path = snapshot_download(
    repo_id="${MODEL_REPO}",
    revision="${MODEL_REVISION}",
    local_dir="${HEBSTT_HOME}/models/whisper-large-v3-turbo-ct2",
)
print("model downloaded to", path)
PY
ls -la "${HEBSTT_HOME}/models/whisper-large-v3-turbo-ct2"
echo "OK. Next: export STT_AUTH_TOKEN=... then bash deploy/run_server.sh"
