#!/bin/bash
# Start HebSTT under gunicorn. Everything is configured by environment variables.
#   HEBSTT_HOME      install dir (default ~/hebstt)
#   STT_HOST         bind address (default 127.0.0.1). Any other value REQUIRES STT_AUTH_TOKEN.
#   STT_PORT         port (default 8000)
#   STT_AUTH_TOKEN   shared secret expected as "Authorization: Bearer <token>" on /transcribe
#   STT_NUM_WORKERS  CTranslate2 inference replicas AND gunicorn threads (default 2, see README)
set -euo pipefail

HEBSTT_HOME="${HEBSTT_HOME:-$HOME/hebstt}"
STT_HOST="${STT_HOST:-127.0.0.1}"
STT_PORT="${STT_PORT:-8000}"
export STT_NUM_WORKERS="${STT_NUM_WORKERS:-2}"
export STT_MODEL_PATH="${STT_MODEL_PATH:-${HEBSTT_HOME}/models/whisper-large-v3-turbo-ct2}"
export PYTHONUNBUFFERED=1

case "${STT_HOST}" in
  127.0.0.1|localhost|::1) ;;
  *)
    if [ -z "${STT_AUTH_TOKEN:-}" ]; then
      echo "REFUSED: STT_HOST=${STT_HOST} exposes the service but STT_AUTH_TOKEN is empty." >&2
      echo "Generate one:  export STT_AUTH_TOKEN=\$(openssl rand -hex 32)" >&2
      exit 2
    fi ;;
esac

# CUDA libs installed as pip wheels live inside the venv: make them visible to CTranslate2.
# (They may come from the venv itself or from the image's Python when the venv reuses it.)
cuda_libs="$("${HEBSTT_HOME}/venv/bin/python" - <<'PY'
import os
dirs = []
for name in ("nvidia.cublas", "nvidia.cudnn"):
    try:
        mod = __import__(name, fromlist=["_"])
        dirs += [os.path.join(p, "lib") for p in mod.__path__]
    except Exception:
        pass
print(":".join(dirs))
PY
)"
export LD_LIBRARY_PATH="${cuda_libs:+${cuda_libs}:}${LD_LIBRARY_PATH:-}"

cd "${HEBSTT_HOME}"
# --workers 1  : ONE process only. Two processes would load the model twice (+~2.3 GB VRAM each)
#                and the fail-fast on a dead GPU context relies on a single worker.
# gthread      : several HTTP requests at once inside that process; keep --threads aligned
#                with STT_NUM_WORKERS (more threads than replicas only queues requests).
# no --preload : a CUDA context inherited through fork is unusable.
exec "${HEBSTT_HOME}/venv/bin/gunicorn" \
  --bind "${STT_HOST}:${STT_PORT}" \
  --workers 1 \
  --worker-class gthread \
  --threads "${STT_NUM_WORKERS}" \
  --timeout 180 \
  --access-logfile - \
  --error-logfile - \
  hebstt_server:app
