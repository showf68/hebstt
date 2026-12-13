# HebSTT ready-made image: code + dependencies + official model already inside.
# On Vast.ai the template uses it directly: nothing to download or install at start, only the model load.
# Same base as the tested one-click start, so most layers are often already cached on Vast hosts.
FROM pytorch/pytorch:2.5.1-cuda12.4-cudnn9-runtime

RUN apt-get update && apt-get install -y --no-install-recommends git openssl curl ca-certificates \
 && rm -rf /var/lib/apt/lists/*

ENV HEBSTT_HOME=/opt/hebstt
COPY . /opt/hebstt-src
# a failed install must fail the build (no "|| true" around it)
RUN HEBSTT_SKIP_GPU_CHECK=1 bash /opt/hebstt-src/deploy/install.sh \
 && { /opt/hebstt/venv/bin/pip cache purge || true; }
RUN test -f /opt/hebstt/models/whisper-large-v3-turbo-ct2/model.bin \
 && test -x /opt/hebstt/venv/bin/gunicorn \
 && touch /opt/hebstt/.prebuilt \
 && cp /opt/hebstt-src/deploy/vast_onstart.sh /opt/hebstt/vast_onstart.sh

EXPOSE 8000
# Plain "docker run --gpus all -p 8000:8000 ghcr.io/showf68/hebstt": foreground, token in the logs if not given.
# Set on the command only, never as an image ENV: Vast copies image ENV into /etc/environment, and the
# on-start script would then print the token into /var/log/onstart.log (seen 2026-12-14).
CMD ["env", "HEBSTT_FOREGROUND=1", "bash", "/opt/hebstt/vast_onstart.sh"]
