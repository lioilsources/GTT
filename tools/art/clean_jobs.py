#!/usr/bin/env python3
"""Adds the cities8 "clean" clause to postcard and photo jobs (JSONL from make_<city>1.py) before rendering:
Qwen-Image put small flags, bunting, facade names and drawn frames into most cities8 pictures (Havana,
Tehran, Jakarta reviews, 2026-12-11), so the later cities got this clause up front.
  python3 clean_jobs.py IN.jsonl > OUT.jsonl"""
import json, sys

# v2 (2026-12-11): Qwen-Image draws what the positive prompt names even when negated ("no prams, no border" brought
# prams and frames to Jakarta), so the unwanted things go only into the negative prompt.
CLEAN = " Full bleed illustration."
NEG = (", flag, national flag, flagpole, bunting, pennant, banner, streamer, plaque, name on the facade, signboard, "
       "shop sign, lettering, frame, border, margin, ornamental frame, pram, stroller, baby carriage")
for line in open(sys.argv[1]):
    j = json.loads(line)
    if j["name"].startswith(("postcards/", "photos/")):
        j["prompt"] += CLEAN
        j["neg"] += NEG
    print(json.dumps(j))
