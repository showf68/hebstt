#!/usr/bin/env python3
"""CER / WER between a reference text and the `text` field of a /transcribe JSON answer.

Usage: python3 tools/score_transcript.py --reference "reference text" --json answer.json
Both texts are NFC-normalised and whitespace-collapsed. Punctuation is NOT stripped: strip it
yourself first if you want a punctuation-insensitive score.
"""
import argparse
import json
import unicodedata


def normalize(text):
    return " ".join(unicodedata.normalize("NFC", text).strip().split())


def distance(left, right):
    previous = list(range(len(right) + 1))
    for i, a in enumerate(left, 1):
        current = [i]
        for j, b in enumerate(right, 1):
            current.append(min(current[-1] + 1, previous[j] + 1, previous[j - 1] + (a != b)))
        previous = current
    return previous[-1]


parser = argparse.ArgumentParser()
parser.add_argument("--reference", required=True)
parser.add_argument("--json", required=True)
parser.add_argument("--field", default="text")
args = parser.parse_args()
with open(args.json, encoding="utf-8") as handle:
    payload = json.load(handle)
ref = normalize(args.reference)
hyp = normalize(str(payload.get(args.field, "")))
char_errors = distance(ref, hyp)
word_errors = distance(ref.split(), hyp.split())
print(json.dumps({
    "reference": ref, "hypothesis": hyp,
    "characters": len(ref), "words": len(ref.split()),
    "char_errors": char_errors, "word_errors": word_errors,
    "cer": round(char_errors / max(1, len(ref)), 4),
    "wer": round(word_errors / max(1, len(ref.split())), 4),
    "exact": ref == hyp,
}, ensure_ascii=False))
