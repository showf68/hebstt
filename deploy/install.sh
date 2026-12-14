#!/bin/bash
# Install HebSTT in HEBSTT_HOME (default: ~/hebstt): venv + dependencies + the HebSTT telephone model (v11).
# Usage: bash deploy/install.sh            (run from the repository root, on the GPU machine)
# Needs: python3 (3.10+), python3-venv, an NVIDIA driver (nvidia-smi must work), internet access.
set -euo pipefail

HEBSTT_HOME="${HEBSTT_HOME:-$HOME/hebstt}"
# Default: the HebSTT telephone model v11 (fine-tuned from ivrit-ai/whisper-large-v3-turbo), pinned commit.
# Official ivrit.ai model instead: STT_MODEL_REPO=ivrit-ai/whisper-large-v3-turbo-ct2 (its own commit is pinned below).
# Set STT_MODEL_REVISION=main to follow the latest commit of the chosen repo.
MODEL_REPO="${STT_MODEL_REPO:-showf/hebstt-he-v11-ct2}"
case "$MODEL_REPO" in
  showf/hebstt-he-v11-ct2) _pin=507011176dc39bf59b6f14edf3620f270267c937 ;;
  ivrit-ai/whisper-large-v3-turbo-ct2) _pin=72ad623a37947395efcc3933132353790e5a12f5 ;;
  *) _pin=main ;;
esac
MODEL_REVISION="${STT_MODEL_REVISION:-$_pin}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# HEBSTT_SKIP_GPU_CHECK=1: building the ready-made Docker image (no GPU during "docker build").
if [ "${HEBSTT_SKIP_GPU_CHECK:-0}" != "1" ]; then
  command -v nvidia-smi >/dev/null || { echo "nvidia-smi not found: no NVIDIA driver on this machine" >&2; exit 1; }
  nvidia-smi --query-gpu=name,memory.total --format=csv,noheader
fi

mkdir -p "${HEBSTT_HOME}/models"
cp "${HERE}/server/hebstt_server.py" "${HEBSTT_HOME}/"
cp "${HERE}"/deploy/*.sh "${HERE}/deploy/hebstt.supervisor.conf" "${HEBSTT_HOME}/"
cp -r "${HERE}/tools" "${HEBSTT_HOME}/"
# CUDA 12 + cuDNN 9 already in the image? Reuse them instead of downloading ~1.2 GB of NVIDIA wheels
# (measured 2026-12-13: ~20 extra minutes on a Vast host limited to ~1 MB/s per connection).
#  - PyTorch images (e.g. pytorch/pytorch:*-cuda12*-cudnn9-*): the libs are Python packages -> venv sees them
#  - nvidia/cuda:*-cudnn-runtime images: the libs are system-wide (ldconfig)
VENV_OPTS=""
REQ="${HERE}/requirements.txt"
if python3 -c "import nvidia.cublas, nvidia.cudnn" 2>/dev/null; then
  echo "CUDA libraries found in the image's Python: reusing them (--system-site-packages)"
  VENV_OPTS="--system-site-packages"
  REQ="$(mktemp)"; grep -v '^nvidia-' "${HERE}/requirements.txt" > "${REQ}"
elif ldconfig -p 2>/dev/null | grep -q 'libcudnn.so.9' && ldconfig -p 2>/dev/null | grep -q 'libcublas.so.12'; then
  echo "CUDA libraries found system-wide: not downloading the NVIDIA wheels"
  REQ="$(mktemp)"; grep -v '^nvidia-' "${HERE}/requirements.txt" > "${REQ}"
fi
python3 -m venv ${VENV_OPTS} "${HEBSTT_HOME}/venv"
"${HEBSTT_HOME}/venv/bin/pip" install --upgrade pip
"${HEBSTT_HOME}/venv/bin/pip" install -r "${REQ}"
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
