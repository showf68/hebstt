# Contributing

Thanks for helping. Keep it small and measured.

- **Never commit** secrets, tokens, SSH keys, IP addresses, real instance IDs, or customer audio / transcripts. The `.gitignore` blocks the obvious ones; check your diff anyway.
- A change that claims a speed, memory or quality gain needs a **measurement**: GPU model, audio length and kind (8 kHz telephone or 16 kHz), number of clips, the command used. Put it in `BENCHMARKS.md`. No number without its method.
- Shell scripts: `bash -n script.sh` must pass. Python: `python3 -m py_compile file.py` must pass.
- Do not raise `STT_NUM_WORKERS` or add gunicorn processes without a new VRAM measurement on your card (see README).
- Do not add model weights to this repository. The model is downloaded from Hugging Face.
- By contributing you agree that your contribution is licensed under Apache-2.0 (see `LICENSE`).
