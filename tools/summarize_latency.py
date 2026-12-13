#!/usr/bin/env python3
"""Summarise a CSV `phase,label,http,seconds` into count / http_200 / mean / p50 / p95 / max."""
import csv
import json
import math
import sys
from collections import defaultdict

groups, codes = defaultdict(list), defaultdict(list)
with open(sys.argv[1], newline="", encoding="utf-8") as handle:
    for row in csv.DictReader(handle):
        key = (row["phase"], row["label"])
        groups[key].append(float(row["seconds"]))
        codes[key].append(int(row["http"]))

for key in sorted(groups):
    values = sorted(groups[key])
    pct = lambda p: values[max(0, math.ceil(p * len(values)) - 1)]
    print(json.dumps({
        "phase": key[0], "label": key[1], "count": len(values),
        "http_200": sum(code == 200 for code in codes[key]),
        "mean_s": round(sum(values) / len(values), 4),
        "p50_s": round(pct(0.50), 4), "p95_s": round(pct(0.95), 4), "max_s": round(max(values), 4),
    }))
