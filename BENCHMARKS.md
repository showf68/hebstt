# Benchmarks

**Rule of this file: a number appears only with its method, its date and its sample size.
An empty cell means "not measured", never "probably about X".**

## 1. Capacity by GPU and price  -  measured 2026-12-13

> Measured with the official ivrit.ai model. The default model is now HebSTT v11, the same architecture and size (turbo, float16, 1.6 GB): speed should be the same, not re-measured yet. Accuracy of v11 vs the official model: see the README ("The model: tuned for the telephone").

**Setup**: one rented Vast.ai machine per GPU (verified hosts, reliability >= 0.95), official
`ivrit-ai/whisper-large-v3-turbo-ct2`, float16, beam 5, VAD on, **1 gunicorn worker, gthread, 2 threads,
`num_workers=2`** (the default of this repository). Load generator on the same machine (no network).
Public speech clips (`ivrit-ai/eval-whatsapp`, 16 kHz). "Commands" = clips of 3 to 7 s.
Open-loop test = Poisson arrivals, latency counted from the planned arrival (includes queueing).

| GPU | Price paid (USD/h) | Commands per minute with p95 < 3 s | Same, 2 gunicorn processes | USD per 1000 commands at full load | Audio hours per hour (60 s clips, saturated) | Idle / peak VRAM (MiB) |
|---|---|---|---|---|---|---|
| RTX 3060 12 GB | 0.067 | **~100** (90 ok, 110 fails) | ~115 | **0.011** | 34.7 | 2251 / 2891 |
| RTX 3090 24 GB | 0.196 | **~225** (240 borderline) | not measured | 0.015 | 56.1 | 2404 / 3012 |
| RTX 4090 24 GB | 0.348 | **~240** (250 borderline) | **~320** | 0.024 | 61.6 | 2534 / 3110 |

Sequential latency (one request at a time, p50): 3 s of audio = 0.43 s (3060), 0.25 s (3090), 0.23 s (4090);
60 s of audio = 2.2 s / 1.5 s / 1.4 s.

What this means:
- **The RTX 3060 is the cheapest per command.** A 4090 only pays off for long audio.
- On short commands the 3090 and the 4090 hit the same ceiling with the default config; a second gunicorn
  process gives +33 % on the 4090 (GPU only 28 % busy), so the ceiling there is not the GPU (CPU/GIL suspected,
  not profiled).
- Near the limit, p95 moves by +-0.5 s between runs: read the numbers as bands, not exact thresholds.

Honest limits: one machine per GPU type, with different CPU quotas (7.7 / 11.5 / 15.4 cores); speech
clips, not isolated 8 kHz telephone words (real command capacity is probably a bit higher); STT alone,
no other GPU service sharing the card; no network or reverse proxy; one afternoon only.
Raw method and numbers: kept with the original measurement.

## 2. Short words and VAD  -  measured 2026-12-13

On real single words degraded to telephone quality (150 words), the service returns an **empty text for
12-15 %** of them; clean words and synthetic speech give 0 % empty.

| Variant | Empty results (of 150) | Invented text on pure silence / noise | Comment |
|---|---|---|---|
| Default VAD | 20 / 22 / 18 (3 runs) | 0 | baseline |
| Retry **without VAD** when empty | 0 | **26 of 33, then 49 of 69** | rejected: recovered words wrong 85 % of the time |
| Tolerant VAD (threshold 0.25, min silence 500 ms, pad 600 ms) | 11 / 11 / 4 | 0 of 33 / 69 / 57 | +1 to +3 correct words only; 70-86 % of the converted empties are wrong text |

Advice: **keep the default VAD**. If your application has a fallback engine for empty results, an empty
answer is better than a wrong one. Confidence scores do not help here (`no_speech_prob` is 0.0 everywhere
with VAD on, `avg_logprob` overlaps).

Also measured: with the default temperature fallback, the same degraded file sent 4 times gave 4 different
texts (one an invented "תודה רבה"). With `temperature=0`, none of the 150 clips was unstable.

## 2b. Without a GPU (CPU only)  -  measured 2026-12-14

It works, but it is slow. Hetzner Cloud `cpx42` (8 shared vCPU AMD EPYC Genoa, 16 GB, 0.134 EUR/h,
about 83 EUR/month), same 60 public voice-command clips (3-7 s), same model converted to `int8`,
faster-whisper 1.2.1, `beam_size=5`, VAD on:

| Setting | Time per command (median / p95) | Commands per minute |
|---|---|---|
| one at a time, 8 threads | 4.6 s / 4.9 s | ~13 |
| one at a time, 4 threads | 4.6 s / 4.9 s | ~13 |
| 2 at once | 5.8 s / 6.5 s | ~20 |
| 4 at once | 9.6 s / 10.5 s | ~24 |

`beam_size=1` changed almost nothing (4.4 s): the encoder dominates. Real-time factor about 0.9 (one second
of audio takes almost one second). Compared with an RTX 3060 at $0.067/h (~100 commands/min, under 3 s):
about 5 times slower and more expensive per command. A CPU makes sense for tests or for a few long recordings
that can wait, not for live voice menus. One machine, one day; smaller or dedicated CPU types were not
available at test time (`cx43`, `cx53`: "error during placement"). The server in this repository loads the
model on CUDA only: a CPU mode would need `device="cpu", compute_type="int8"` (not shipped yet).

## 3. Already measured (official model unless stated)

| What | Result | Method | Date | Sample |
|---|---|---|---|---|
| WER on `ivrit-ai/eval-whatsapp`, 16 kHz | 6.93 % | public set, human reference, this model vs. a commercial LLM (10.79 %) | 2026-11-01 | 54 clips |
| Same, telephone simulation (8 kHz) | 8.47 % (LLM: 11.84 %) | same | 2026-11-01 | 54 clips |
| WER 8 kHz simulated, re-run | 8.18 % | same set, free alternatives compared on one separate rented machine | 2026-12-07 | 54 clips |
| ivrit-ai large-v3 instead of turbo, 8 kHz | 8.30 % (equal; about 3x slower) | same | 2026-12-07 | 54 clips |
| ivrit-ai large-v3 vs turbo, 16 kHz | 6.91 % vs 7.10 % (p = 0.74, equal) | same | 2026-12-07 | 54 clips |
| "Daf Yomi" fine-tune, 8 kHz / 16 kHz | 12.0 % / 10.8 % (worse) | same | 2026-12-07 | 42 of 54 clips (8 kHz) |
| `compression_ratio_threshold` 2.7 | no effect (8.20 % vs 8.18 %) | same | 2026-12-07 | 54 clips |
| Paid commercial engine, 8 kHz | 7.77 % vs 9.79 % for the service (better) | simulated 8 kHz | 2026-12-07 | 14 clips only |
| Same, 16 kHz | 6.63 % vs 7.01 % (equal, p = 0.53) | same | 2026-12-07 | 14 clips only |
| Model VRAM at load (float16) | about 2.35 GB (2342 MiB) | `nvidia-smi` delta around the load, 1/2/4 `num_workers` give the same delta | 2026-09-17 | one card |
| VRAM during 5 simultaneous real dictations, RTX 3090 shared with other services | min free 575 MiB (`num_workers`=2), 471 (3), 207 (4); wall time 2.03 / 2.27 / 2.34 s | threads calling `transcribe` while sampling VRAM every 30-50 ms | 2026-09-17 | 5 clips, one card |
| One long recording | 66 s of audio in 2.3 s (RTF 0.03) | one request, JSON `rtf` | 2026-11-30 | 1 clip |
| VAD off on short voice commands | 0 empty results, but invented words on 7 of 9 clips | internal check | 2026-11-24 | 9 clips |
| Public leaderboard (mean of 5 sets, as copied by us) | ivrit-ai large-v3 8.8 %, ivrit-ai turbo 9.1 % | ivrit.ai leaderboard (check the live one) | n/a | n/a |

Honest limits: public WhatsApp speech is not customer dictation; few digits; 54 clips give wide
confidence intervals; the GPU in the long-recording line is not recorded here, so it must not
be used as a capacity figure. **No figure here concerns the private fine-tuned model of the
original deployment, which is not released.**

## 4. How to measure (so the table can be filled reproducibly)

1. Rent one machine per GPU model, follow `README.he.md` sections 4-6, label it `hebstt-test`.
2. Use a real recording of the kind you will serve (short command and, separately, long dictation).
   Say which, and its duration, in the table.
3. `STT_AUTH_TOKEN=... STRESS_OUT=./out-<gpu> bash tools/stress.sh sample.wav 20 5` (20 sequential
   requests, then 5 simultaneous). Also try bursts of 2 and 8: `bash tools/stress.sh sample.wav 0 8`.
4. Copy p50 / p95 / max and the GPU line (`peak_used_MiB`, `min_free_MiB`) into the table with the
   date and the hourly price shown by `vastai search offers` at that moment.
5. Destroy the instance and prove it: `vastai show instances`.
