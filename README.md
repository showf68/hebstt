# HebSTT

A small, self-hostable **Hebrew speech-to-text HTTP service** for a rented GPU.
It wraps [faster-whisper](https://github.com/SYSTRAN/faster-whisper) around the
official [`ivrit-ai/whisper-large-v3-turbo-ct2`](https://huggingface.co/ivrit-ai/whisper-large-v3-turbo-ct2)
model (Apache-2.0) and adds what a production service needs: bearer-token auth, a real
GPU health probe with fail-fast restart, confidence scores in the answer, a VRAM guard,
and load-test tools.

> This repository contains **code, scripts and documentation only. No model weights.**
> The model you download is the public ivrit.ai one, not a private fine-tune.

- Full step-by-step guide for beginners (Hebrew): **[README.he.md](README.he.md)**
- Let an AI agent do it for you (finds the cheapest suitable Vast.ai offer, installs, tests, sizes): **[PROMPT_AGENT.md](PROMPT_AGENT.md)**
- Capacity table by GPU and price: **[BENCHMARKS.md](BENCHMARKS.md)**
- Maintainer notes before publishing: [PUBLICATION_CHECKLIST.md](PUBLICATION_CHECKLIST.md)

## Quick start (on a machine with an NVIDIA GPU, driver installed)

```bash
git clone https://github.com/showf68/hebstt hebstt-src && cd hebstt-src
bash deploy/install.sh                      # venv + dependencies + official model (~1.6 GB)
export STT_AUTH_TOKEN="$(openssl rand -hex 32)"
bash deploy/run_server.sh                   # listens on 127.0.0.1:8000
# in another shell:
curl -sS -H "Authorization: Bearer $STT_AUTH_TOKEN" -F audio=@sample.wav http://127.0.0.1:8000/transcribe
```

Answer (abridged): `{"text": "...", "segments": [...], "rtf": 0.03, "confidence": {"avg_logprob_mean": -0.12, "no_speech_prob_max": 0.01, ...}}`

## API

| Route | Description |
|---|---|
| `GET /health` | Liveness and what real traffic observed. **Never touches the GPU**: it can say `ok` while the GPU is dead. Probe with a real `POST /transcribe`. |
| `POST /transcribe` | multipart form, field `audio` (wav/mp3/ogg/...). Optional field `initial_prompt` (vocabulary hint; empty string disables the default). Header `Authorization: Bearer <STT_AUTH_TOKEN>`. Hebrew only (`language="he"` is forced). |

## Configuration (environment variables)

| Variable | Default | Meaning |
|---|---|---|
| `STT_AUTH_TOKEN` | empty | Shared secret. **Required** if `STT_HOST` is not loopback (the launcher refuses to start otherwise). |
| `STT_HOST` / `STT_PORT` | `127.0.0.1` / `8000` | Bind address and port. |
| `STT_MODEL_PATH` | `$HEBSTT_HOME/models/whisper-large-v3-turbo-ct2` | Folder of the CTranslate2 model. |
| `STT_NUM_WORKERS` | `2` | CTranslate2 replicas and gunicorn threads. Does not duplicate weights; concurrent inference costs VRAM. |
| `STT_VAD_FILTER` | `1` | Voice-activity filter. Keep it on for short commands (see below). |
| `STT_TEMPERATURE` | (empty) | `0` = deterministic decoding (no temperature fallback). More stable on degraded telephone audio; see BENCHMARKS.md section 2. |
| `STT_BEAM_SIZE` | `5` | Beam size. |
| `STT_LEXICON` | empty | Default `initial_prompt` (domain words). |
| `STT_MAX_UPLOAD_MB` | `50` | Upload limit. |
| `GPU_MAX_CONSECUTIVE_FAILURES` | `3` | `/health` turns `degraded` (HTTP 503) after this many failures. |

## What is measured, and what is not

Everything below comes from the maintainers' own runs on the **official model** (or, where
stated, from the original deployment). Nothing here is a guarantee for your audio.

Measured:
- On the public `ivrit-ai/eval-whatsapp` set (54 voice messages, human reference), 2026-11-01:
  WER **6.93 %** (16 kHz) and **8.47 %** (telephone-simulated 8 kHz) for this model, against
  10.79 % / 11.84 % for a commercial multimodal LLM. Limits: public WhatsApp speech, not
  customer dictations, few digits.
- 2026-12-07, same 54 clips, 8 kHz simulated: this model **8.18 %** WER; the larger
  `ivrit-ai` large-v3 8.30 % (equal, about 3 times slower); a "Daf Yomi" fine-tune 12.0 % (worse).
  At 16 kHz: 7.10 % vs 6.91 % for large-v3 (equal, p = 0.74). Setting
  `compression_ratio_threshold` to 2.7 changed nothing (8.20 %).
  A paid commercial engine was measured slightly better on telephone audio (14 clips,
  7.77 % vs 9.79 %), equal at 16 kHz.
- Model memory: about 2.35 GB of VRAM (float16). Concurrent inference adds buffers: with 5
  simultaneous real dictations on an RTX 3090 shared with other services, free VRAM never went
  below 575 MiB with `STT_NUM_WORKERS=2`, 471 MiB with 3, 207 MiB with 4 (2026-09-17).
- One long recording: 66 s of Hebrew audio transcribed in 2.3 s (RTF 0.03), 2026-11-30.
- VAD on short voice commands (internal check, **9 clips only**): without VAD, 0 empty
  results but invented words on 7 of 9. Keep VAD on.

Not measured (do not assume):
- Quality on **your** audio, accents, background noise, names, digits.
- Anything with the original deployment's private fine-tuned model: it is **not** released
  and no figure about it applies to this repository.
- A calibrated `avg_logprob` rejection threshold for the official model. The original
  deployment used `-0.30` as a "serve or fall back" filter with its own fine-tuned model
  (70-clip bench: 68 % of answers kept at 3.18 % CER). The same number may not suit the
  official model: calibrate on your audio.
- Capacity per GPU and price: see [BENCHMARKS.md](BENCHMARKS.md) (only filled with measured values).
- This release was syntax-checked (`bash -n`, `python -m py_compile`) and the HTTP layer
  (auth, errors, answer format) was exercised against a stub model. **The GPU path of this
  exact repository state was not re-run on a freshly rented machine** at the time of writing.

## Pitfalls already paid for

- **`/health` says `ok` while the GPU is dead.** Probe with a real transcription.
- **After a CUDA fault the process is useless**: it keeps answering 500. The server probes the
  engine and exits with code **1** so gunicorn respawns it (codes 3 and 4 stop the whole master).
- **One gunicorn process only** (`--workers 1`, `gthread`), no `--preload`.
- **`av` 19.x breaks faster-whisper 1.2.1**: pinned to 16.1.0 in `requirements.txt`.
- **A neighbour service eating VRAM** can make the model fail to load ("CUDA out of memory"),
  then the process stays FATAL: see `deploy/vram_guard.sh` and `deploy/vram_log.sh`.
- **A 502 is not always "restart the service"**: check `nvidia-smi` first; if the card has
  disappeared from the machine, only renting another machine helps.
- Apps with a short client timeout (the original one used about 3 s for voice commands) must
  have a fallback: an empty or failed answer must never break the call flow.

## Licenses

Code: Apache-2.0 (`LICENSE`). Model `ivrit-ai/whisper-large-v3-turbo(-ct2)`: Apache-2.0
(checked on its Hugging Face page, 2026-12-13). faster-whisper, CTranslate2, gunicorn: MIT.
Flask and PyAV: BSD-3-Clause. The NVIDIA CUDA/cuDNN wheels are installed from PyPI under
NVIDIA's own license and are not redistributed here.
