#!/usr/bin/env python3
"""HebSTT: a small Hebrew speech-to-text HTTP service (faster-whisper on a CUDA GPU).

Endpoints
  GET  /health      liveness + what the real traffic observed (never touches the GPU)
  POST /transcribe  multipart form, field `audio` = the audio file (wav/mp3/ogg/...)

Configuration is 100% environment variables (see the table in README.md).
The default model is the OFFICIAL ivrit.ai CTranslate2 model (Apache-2.0); this
repository ships no model weights.
"""
import hmac
import logging
import os
import tempfile
import threading
import time
import wave

from faster_whisper import WhisperModel
from flask import Flask, jsonify, request

logger = logging.getLogger("hebstt")

MODEL_PATH = os.environ.get("STT_MODEL_PATH", "./models/whisper-large-v3-turbo-ct2")
MODEL_NAME = os.environ.get("STT_MODEL_NAME", "").strip() or "ivrit-ai/whisper-large-v3-turbo-ct2"
AUTH_TOKEN = os.environ.get("STT_AUTH_TOKEN", "").strip()
# Optional vocabulary hint passed to Whisper as `initial_prompt` (brand names, jargon).
# A POST field `initial_prompt` overrides it; an explicit empty string disables it.
DEFAULT_LEXICON = os.environ.get("STT_LEXICON", "").strip()
# VAD (silence removal) is ON by default. Measured on real short voice commands:
# switching it off gives 0 empty results but invented words on 7 of 9 clips.
USE_VAD = os.environ.get("STT_VAD_FILTER", "1").strip().lower() not in ("0", "false", "no", "")
# Optional: STT_TEMPERATURE=0 disables faster-whisper's temperature fallback. Measured 2026-12-13: on degraded
# telephone audio the default fallback made the same file give different texts (one invented); with 0 none of
# 150 clips was unstable (see BENCHMARKS.md section 2). Empty = faster-whisper default.
_TEMP_ENV = os.environ.get("STT_TEMPERATURE", "").strip()
TEMPERATURE_KW = {"temperature": float(_TEMP_ENV)} if _TEMP_ENV != "" else {}
BEAM_SIZE = int(os.environ.get("STT_BEAM_SIZE", "5"))
# CTranslate2 `num_workers` does NOT duplicate the weights in VRAM (measured: same load delta for
# 1, 2 and 4); only CONCURRENT inference costs extra VRAM (activation / beam-search buffers).
# Never raise it without a new VRAM measurement on your own card.
NUM_WORKERS = int(os.environ.get("STT_NUM_WORKERS", "2"))
COMPUTE_TYPE = os.environ.get("STT_COMPUTE_TYPE", "float16")
MAX_UPLOAD_MB = int(os.environ.get("STT_MAX_UPLOAD_MB", "50"))

_t0 = time.perf_counter()
model = WhisperModel(MODEL_PATH, device="cuda", compute_type=COMPUTE_TYPE, num_workers=NUM_WORKERS)
model_load_seconds = time.perf_counter() - _t0

app = Flask(__name__)
app.config["MAX_CONTENT_LENGTH"] = MAX_UPLOAD_MB * 1024 * 1024

if not AUTH_TOKEN:
    logger.warning("STT_AUTH_TOKEN is empty: /transcribe is NOT authenticated. "
                   "Only acceptable behind a firewall or on 127.0.0.1.")

# =============================================================================
# Fail-fast on a dead GPU context
# -----------------------------------------------------------------------------
# A CUDA fault is STICKY: once the context of the process is dead, every later inference fails.
# A service that swallows the exception keeps answering HTTP 500 for hours while a process
# supervisor (which only restarts a process that EXITS) sees nothing wrong.
# => a process with a dead engine must DIE. Under gunicorn (1 worker) the master then respawns
#    the worker, which reloads the model in a clean process = a fresh CUDA context.
#    Do NOT use --preload (a CUDA context inherited through fork is unusable).
# The exit code matters and was measured: gunicorn reserves exit 3 ("Worker failed to boot") and
# exit 4 ("App failed to load"); on those it shuts the WHOLE master down instead of respawning.
# SIGKILL and exit 1 respawn correctly. => always exit with 1.
# =============================================================================
GPU_DEAD_EXIT_CODE = 1
GPU_PROBE_LOCK_TIMEOUT = float(os.environ.get("GPU_PROBE_LOCK_TIMEOUT", "10"))
GPU_MAX_CONSECUTIVE_FAILURES = int(os.environ.get("GPU_MAX_CONSECUTIVE_FAILURES", "3"))
_probe_lock = threading.Lock()
_gpu_health = {
    "consecutive_failures": 0,
    "last_error": "",
    "last_error_at": None,
    "last_ok_at": None,
    "probe_error": "",
}
_SILENT_WAV = None


def _silent_wav_path():
    """0.5 s silent WAV, created once and reused by the probe (same entry door as production)."""
    global _SILENT_WAV
    if _SILENT_WAV and os.path.exists(_SILENT_WAV):
        return _SILENT_WAV
    fd, path = tempfile.mkstemp(prefix="gpu-probe-", suffix=".wav")
    os.close(fd)
    with wave.open(path, "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(16000)
        wav.writeframes(b"\x00\x00" * 8000)
    _SILENT_WAV = path
    return path


def _engine_probe():
    """Real health of the inference engine. Three states on purpose:
    True = alive, False = GPU context dead, None = inconclusive (lock busy).
    A measurement we could not take returns None, never False, otherwise a busy lock
    would kill a perfectly healthy service."""
    if not _probe_lock.acquire(timeout=GPU_PROBE_LOCK_TIMEOUT):
        return None
    try:
        segments, _info = model.transcribe(
            _silent_wav_path(), language="he", beam_size=1, vad_filter=False
        )
        list(segments)  # the generator is LAZY: without consuming it nothing runs on the GPU
        _gpu_health["probe_error"] = ""
        return True
    except Exception as exc:  # noqa: BLE001 - classify everything
        _gpu_health["probe_error"] = f"{type(exc).__name__}: {exc}"[:300]
        return False
    finally:
        _probe_lock.release()


def _gpu_note_ok():
    _gpu_health["consecutive_failures"] = 0
    _gpu_health["last_ok_at"] = time.time()


def _abort_if_gpu_dead(context):
    """Exit the process if, and only if, the probe PROVES the engine is dead."""
    _gpu_health["consecutive_failures"] += 1
    _gpu_health["last_error"] = str(context)[:300]
    _gpu_health["last_error_at"] = time.time()
    if _engine_probe() is not False:  # True or None (inconclusive) -> kill nothing
        return
    logger.critical(
        "GPU engine is dead (%s | probe: %s) - exiting with code %s so gunicorn respawns the worker",
        context, _gpu_health["probe_error"], GPU_DEAD_EXIT_CODE,
    )
    logging.shutdown()
    os._exit(GPU_DEAD_EXIT_CODE)


def _authorized():
    if not AUTH_TOKEN:
        return True
    header = request.headers.get("Authorization", "")
    scheme, _, value = header.partition(" ")
    return scheme.lower() == "bearer" and hmac.compare_digest(value.strip(), AUTH_TOKEN)


@app.get("/health")
def health():
    # /health does NOT run an inference: it would take the engine lock, so under load the health
    # check would slow down and a watchdog would conclude "dead" on a healthy service. It reports
    # what REAL traffic observed. It therefore proves nothing about the GPU by itself:
    # to probe the GPU, POST a real audio file to /transcribe (see tools/test_transcribe.sh).
    degraded = _gpu_health["consecutive_failures"] >= GPU_MAX_CONSECUTIVE_FAILURES
    payload = {
        "status": "degraded" if degraded else "ok",
        "model_loaded": model is not None,
        "consecutive_failures": _gpu_health["consecutive_failures"],
        "last_error": _gpu_health["last_error"],
        "last_error_at": _gpu_health["last_error_at"],
        "last_ok_at": _gpu_health["last_ok_at"],
        "model": MODEL_NAME,
        "language": "he",
        "compute_type": COMPUTE_TYPE,
        "vad_filter": USE_VAD,
        "auth_required": bool(AUTH_TOKEN),
        "model_load_seconds": round(model_load_seconds, 3),
        "num_workers": NUM_WORKERS,
    }
    return jsonify(payload), (503 if degraded else 200)


@app.post("/transcribe")
def transcribe():
    if not _authorized():
        return jsonify({"error": "unauthorized"}), 401
    upload = request.files.get("audio")
    if upload is None or not upload.filename:
        return jsonify({"error": "audio file is required (multipart field 'audio')"}), 400

    suffix = os.path.splitext(upload.filename)[1][:10] or ".audio"
    posted_prompt = request.form.get("initial_prompt")
    lexicon = (posted_prompt if posted_prompt is not None else DEFAULT_LEXICON).strip()
    tmp_path = None
    started = time.perf_counter()
    try:
        with tempfile.NamedTemporaryFile(prefix="hebstt-", suffix=suffix, delete=False) as tmp:
            tmp_path = tmp.name
            upload.save(tmp)
        try:
            segments_iter, info = model.transcribe(
                tmp_path,
                language="he",
                beam_size=BEAM_SIZE,
                vad_filter=USE_VAD,
                condition_on_previous_text=True,
                initial_prompt=lexicon or None,
                **TEMPERATURE_KW,
            )
            segments_iter = list(segments_iter)  # force the inference HERE, inside the try
        except Exception as exc:  # noqa: BLE001
            # Either a bad input (rare) or a dead GPU context (permanent): the PROBE decides,
            # never the exception type.
            _abort_if_gpu_dead(f"transcribe raised {type(exc).__name__}")
            raise
        _gpu_note_ok()
        segments, text_parts, conf_stats = [], [], []
        for segment in segments_iter:
            clean = segment.text.strip()
            if clean:
                text_parts.append(clean)
            seg_ns = getattr(segment, "no_speech_prob", None)
            seg_lp = getattr(segment, "avg_logprob", None)
            segments.append({
                "start": round(segment.start, 3),
                "end": round(segment.end, 3),
                "text": clean,
                "no_speech_prob": round(seg_ns, 4) if seg_ns is not None else None,
                "avg_logprob": round(seg_lp, 4) if seg_lp is not None else None,
            })
            conf_stats.append((seg_ns, seg_lp, max(0.0, (segment.end or 0.0) - (segment.start or 0.0))))
        elapsed = time.perf_counter() - started
        audio_seconds = float(getattr(info, "duration", 0.0) or 0.0)
        ns_vals = [(s[0], s[2]) for s in conf_stats if s[0] is not None]
        lp_vals = [(s[1], s[2]) for s in conf_stats if s[1] is not None]

        def _wmean(vals):
            if not vals:
                return None
            total_w = sum(max(w, 0.001) for _, w in vals)
            return round(sum(v * max(w, 0.001) for v, w in vals) / total_w, 4)

        # Confidence scores are EXPOSED only (no filtering here). `None`, never 0, when there is
        # no segment: a 0 would read as "certainly speech", the opposite of the truth.
        # The caller decides (e.g. reject when avg_logprob_mean is below a threshold you calibrate
        # on YOUR audio: see README "What is measured").
        confidence = {
            "segments_count": len(conf_stats),
            "no_speech_prob_max": round(max(v for v, _ in ns_vals), 4) if ns_vals else None,
            "no_speech_prob_mean": _wmean(ns_vals),
            "avg_logprob_min": round(min(v for v, _ in lp_vals), 4) if lp_vals else None,
            "avg_logprob_mean": _wmean(lp_vals),
        }
        return jsonify({
            "text": " ".join(text_parts),
            "segments": segments,
            "language": getattr(info, "language", "he"),
            "audio_seconds": round(audio_seconds, 3),
            "processing_seconds": round(elapsed, 3),
            "rtf": round(elapsed / audio_seconds, 4) if audio_seconds else None,
            "model": MODEL_NAME,
            "lexicon_chars": len(lexicon),
            "confidence": confidence,
        })
    finally:
        if tmp_path and os.path.exists(tmp_path):
            os.unlink(tmp_path)


if __name__ == "__main__":
    # Development only. In production use deploy/run_server.sh (gunicorn).
    app.run(host="127.0.0.1", port=int(os.environ.get("STT_PORT", "8000")))
