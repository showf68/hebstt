<p align="center">
  <img src="assets/banner.jpg" alt="HebSTT - Hebrew speech-to-text on your own GPU" width="100%">
</p>

<p align="center">
  <a href="LICENSE"><img alt="License: Apache-2.0" src="https://img.shields.io/badge/license-Apache--2.0-0b1f3a"></a>
  <a href="https://huggingface.co/showf/hebstt-he-v11-ct2"><img alt="Model: HebSTT telephone v11" src="https://img.shields.io/badge/model-HebSTT%20telephone%20v11-c9a24b"></a>
  <a href="BENCHMARKS.md"><img alt="RTX 3060: ~100 commands/min, $0.067/h, ~$49/month" src="https://img.shields.io/badge/RTX%203060-~100%20cmd%2Fmin%20%C2%B7%20~%2449%2Fmonth-12294a"></a>
  <a href="https://github.com/showf68/hebstt/pkgs/container/hebstt"><img alt="Ready-made image" src="https://img.shields.io/badge/docker-ghcr.io%2Fshowf68%2Fhebstt-c9a24b"></a>
  <a href="https://colab.research.google.com/github/showf68/hebstt/blob/main/colab/HebSTT_demo.ipynb"><img alt="Open in Colab" src="https://colab.research.google.com/assets/colab-badge.svg"></a>
  <a href="README.he.md"><img alt="Guide in Hebrew" src="https://img.shields.io/badge/guide-Hebrew-c9a24b"></a>
</p>

<p align="center"><b>Hebrew audio in, Hebrew text out, on a GPU you rent by the hour.</b><br>
Open-source HTTP service with our own <a href="https://huggingface.co/showf/hebstt-he-v11-ct2"><b>Hebrew telephone model</b></a>, fine-tuned from ivrit.ai's turbo:<br>
on real phone calls, <b>28 % fewer errors</b> than the official model, <b>2x fewer on short dictations</b>.</p>

<p align="center">
  <a href="README.he.md"><b>📖 מדריך מלא בעברית</b></a> ·
  <a href="https://cloud.vast.ai/?ref_id=622795&template_id=95a0c12fa2b6b5eb71ef310539463635"><b>🚀 One-click on Vast.ai</b></a> ·
  <a href="PROMPT_AGENT.md"><b>🤖 Let an AI agent install it</b></a> ·
  <a href="BENCHMARKS.md"><b>📊 Measured capacity</b></a> ·
  <a href="https://huggingface.co/spaces/showf/hebstt"><b>🤗 Hugging Face page</b></a>
</p>

<p align="center">⭐ <b>Useful to you? <a href="https://github.com/showf68/hebstt">Star the repository</a></b>: it helps other people find it.</p>

## Start here: what do you want to do?

| I want to... | Do this | Cost | Time |
|---|---|---|---|
| 🎙️ **Try it now**, speak and see the Hebrew text | [**Open the free Colab demo**](https://colab.research.google.com/github/showf68/hebstt/blob/main/colab/HebSTT_demo.ipynb), then *Runtime → Run all* | **Free** (Google's free GPU) | ~2 min |
| 🚀 **Run it for real**, as a server for my app | [**One click on Vast.ai**](https://cloud.vast.ai/?ref_id=622795&template_id=95a0c12fa2b6b5eb71ef310539463635) (ready-made image, nothing to install) | from ~$0.06/h, ~$45-49/month 24/7 | ~4 min |
| 🖥️ **Install it on my own machine** (NVIDIA GPU) | `docker run --gpus all -p 8000:8000 ghcr.io/showf68/hebstt` | your hardware | ~5 min |
| 🤖 **Let an AI agent do everything** | paste [PROMPT_AGENT.md](PROMPT_AGENT.md) into Claude or ChatGPT | the GPU it rents | - |
| 📖 **Read it in Hebrew**, step by step | [מדריך מלא בעברית](README.he.md) | - | - |

**What is Colab?** A free Google service that runs code in your browser on Google's computers, including a free graphics card (NVIDIA T4) for a few hours a day. You only need a Google account. Good for testing and showing; not for a 24/7 server (sessions stop after a while).

---

## The model: tuned for the telephone

Fine-tuned from [`ivrit-ai/whisper-large-v3-turbo`](https://huggingface.co/ivrit-ai/whisper-large-v3-turbo) on ~75 hours of real Hebrew phone audio (dictations and voice commands), in daily production since 2026-12-12. Character error rate, same audio for both (measured 2026-12-11):

| Test set | Clips | Official ivrit.ai turbo | **HebSTT v11** | Change |
|---|---:|---:|---:|---:|
| Real phone dictations, all | 1,374 | 7.33 % | **5.31 %** | **-28 %** |
| Short dictations (< 5 s) | 63 | 4.96 % | **2.18 %** | **-56 %** |
| Voice commands | 753 | 6.80 % | **5.37 %** | **-21 %** |
| ivrit.ai human-judged eval, 8 kHz | 71 | 3.53 % | **3.46 %** | about equal |

Honest reading: the big gains are on telephone audio (our own held-out calls); on ivrit.ai's general reference set the two are about equal. The training audio is private and not published: only the model is. Model card: [showf/hebstt-he-v11-ct2](https://huggingface.co/showf/hebstt-he-v11-ct2). Prefer the official model? Set `STT_MODEL_REPO=ivrit-ai/whisper-large-v3-turbo-ct2` before installing.

## Why

- **Fixed price per hour** instead of paying per audio minute: with a lot of audio, much cheaper.
- **Privacy**: the audio only goes to the machine you rented.
- **Control**: vocabulary hints, confidence scores in every answer, your own fallback rules.

Not included: translation, language detection (Hebrew is forced), Yiddish.

## Which GPU? (measured 2026-12-13)

Voice commands of 3 to 7 s, 95 % of answers under 3 s, one rented Vast.ai machine per GPU type:

| GPU | Price paid per hour | Per month, running 24/7 | Commands per minute | Cost per 1000 commands |
|---|---|---|---|---|
| **RTX 3060** ⭐ cheapest per command | $0.067 | **~$49** | ~100 | $0.011 |
| RTX 3090 | $0.196 | ~$143 | ~225 | $0.015 |
| RTX 4090 | $0.348 | ~$254 | ~240 | $0.024 |

A month = 730 hours at the price paid on the day of the test. Vast prices move every day; a machine you
stop when you do not need it costs less (you pay its hours, plus a little for storage). A 4090 only pays off for long recordings. **Without a GPU?** It runs, but about 5 times slower
(4.6 s per short command on 8 CPU cores, ~13 commands/min): fine for tests, not for live use ([BENCHMARKS.md](BENCHMARKS.md) section 2b). Method, limits and raw numbers: [BENCHMARKS.md](BENCHMARKS.md).

## How it works

```mermaid
flowchart LR
  A[Your app] -- "POST /transcribe<br/>audio + Bearer token" --> B[gunicorn · 1 process, N threads]
  B --> C[faster-whisper<br/>VAD + beam search]
  C --> D[(HebSTT v11 model<br/>CTranslate2 · GPU)]
  D --> C --> B -- "JSON: text, segments,<br/>confidence, rtf" --> A
  E[vram_guard] -. watches .-> D
```

## Three ways to install

**1. One click on Vast.ai, nothing to install** - open the [template](https://cloud.vast.ai/?ref_id=622795&template_id=95a0c12fa2b6b5eb71ef310539463635), pick an offer
(an RTX 3060 is enough), rent. The template uses the ready-made image `ghcr.io/showf68/hebstt` (code,
dependencies and model already inside): the machine only downloads it and starts the service.
Measured 2026-12-14 on a fresh RTX 3060: **service answering 4 minutes after renting**, no install step.
The secret token is in `/root/STT_AUTH_TOKEN.txt` on the machine (or set `STT_AUTH_TOKEN` in the template);
the service listens on port `8000` (see the port mapping in the Vast console). Destroy the machine when done.

**Any machine with Docker and an NVIDIA GPU**, same image:

```bash
docker run -d --gpus all -p 8000:8000 --name hebstt ghcr.io/showf68/hebstt:latest
docker logs hebstt | grep STT_AUTH_TOKEN     # the generated token (or pass -e STT_AUTH_TOKEN=...)
```

**2. By hand** (any machine with an NVIDIA GPU and its driver):

```bash
git clone https://github.com/showf68/hebstt hebstt-src && cd hebstt-src
bash deploy/install.sh                      # venv + dependencies + model (~1.6 GB)
export STT_AUTH_TOKEN="$(openssl rand -hex 32)"
bash deploy/run_server.sh                   # listens on 127.0.0.1:8000
# in another shell:
curl -sS -H "Authorization: Bearer $STT_AUTH_TOKEN" -F audio=@sample.wav http://127.0.0.1:8000/transcribe
```

Answer (abridged): `{"text": "...", "segments": [...], "rtf": 0.03, "confidence": {"avg_logprob_mean": -0.12, "no_speech_prob_max": 0.01, ...}}`

Beginners: the [Hebrew guide](README.he.md) explains every step, from renting the machine to switching it off.

**3. With an AI agent** - paste [PROMPT_AGENT.md](PROMPT_AGENT.md) into Claude, ChatGPT or similar: it asks about
your traffic, finds the cheapest suitable offer, installs, tests, and reports, within a budget you confirm.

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

Tested end to end on freshly rented Vast.ai RTX 3060 machines:
- 2026-12-13, install script on the `pytorch/pytorch:2.5.1-cuda12.4-cudnn9-runtime` image: install in about
  3 minutes, `401` without the token, correct Hebrew text with it (a single word in 0.55 s, a sentence in 0.39 s);
- 2026-12-14, ready-made image `ghcr.io/showf68/hebstt` through the template: service answering 4 minutes
  after renting (image download only, nothing installed), `401` without the token, correct Hebrew text with it.
  One host only: the download time depends on the host's bandwidth.
- Plain `docker run` of the same image on your own machine (foreground mode, token printed in the log) was not tested separately.
The by-hand path on the `nvidia/cuda` image of the Hebrew guide was not re-run separately.

## Pitfalls already paid for

- **First start of a fresh machine**: the worker may crash once or twice (`SIGSEGV`) while loading the model,
  then gunicorn respawns it and it runs (seen 2026-12-14: ready 9 s later; 3 restarts afterwards without a crash).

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

## Like it? Help make it better

- ⭐ **Star the repository** (button at the top right of this page): it is the simplest way to say thanks and it helps others find it.
- 💬 **Questions, ideas, your own measurements**: [Discussions](https://github.com/showf68/hebstt/discussions).
- 🐞 **Something broken**: [open an issue](https://github.com/showf68/hebstt/issues/new/choose) (GPU, image, what you sent, what came back).
- 🔧 **Improve it yourself**: fork, change, and open a [pull request](https://github.com/showf68/hebstt/pulls). Read [CONTRIBUTING.md](CONTRIBUTING.md) first (short): measured claims only, no secrets, no audio of other people.
- Ideas we would love: a benchmark on your GPU type, better VAD settings for very short words, a client library (Python, PHP, Node), a CPU-only mode for tests.

Every message is read.

## Licenses

Code: Apache-2.0 (`LICENSE`). Model `showf/hebstt-he-v11-ct2`: Apache-2.0, fine-tuned from `ivrit-ai/whisper-large-v3-turbo`, Apache-2.0
(checked on its Hugging Face page, 2026-12-13). faster-whisper, CTranslate2, gunicorn: MIT.
Flask and PyAV: BSD-3-Clause. The NVIDIA CUDA/cuDNN wheels are installed from PyPI under
NVIDIA's own license and are not redistributed here.

---

<sub>The Vast.ai links in this repository carry a referral code: if you sign up through them, the
publisher receives a small credit from Vast.ai, at no extra cost to you. You can also go to vast.ai directly.</sub>
