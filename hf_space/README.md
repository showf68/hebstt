---
title: HebSTT - Hebrew speech-to-text on your own GPU
emoji: 🎙️
colorFrom: blue
colorTo: yellow
sdk: static
pinned: false
license: apache-2.0
models:
  - showf/hebstt-he-v11-ct2
  - ivrit-ai/whisper-large-v3-turbo-ct2
short_description: Self-host Hebrew speech-to-text on a rented GPU
---

# HebSTT · תמלול עברית על כרטיס מסך משלכם

Open-source Hebrew speech-to-text HTTP service with our own telephone model
[`showf/hebstt-he-v11-ct2`](https://huggingface.co/showf/hebstt-he-v11-ct2), fine-tuned from ivrit.ai's turbo:
on real phone calls, 28 % fewer errors than the official model, 2x fewer on short dictations (measured 2026-12-11).

- **Try it free in your browser** (Google Colab, free GPU, microphone): https://colab.research.google.com/github/showf68/hebstt/blob/main/colab/HebSTT_demo.ipynb
- Code, Hebrew guide, AI-agent prompt, measured capacity per GPU: https://github.com/showf68/hebstt
- One-click start on Vast.ai with the ready-made image `ghcr.io/showf68/hebstt` (nothing to install; service answering about 4 minutes after renting, measured once on 2026-12-14): see the page above.
- Like it? Star it on GitHub; questions, ideas and pull requests welcome there.
