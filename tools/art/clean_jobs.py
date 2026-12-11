#!/usr/bin/env python3
"""Adds the cities8 "clean" clause to postcard and photo jobs (JSONL from make_<city>1.py) before rendering:
Qwen-Image put small flags, bunting, facade names and drawn frames into most cities8 pictures (Havana,
Tehran, Jakarta reviews, 2026-12-11), so the later cities got this clause up front.
  python3 clean_jobs.py IN.jsonl > OUT.jsonl"""
import json, sys

CLEAN = (" Full bleed illustration edge to edge with no border and no frame around the picture. No flags anywhere, "
         "no flagpoles, no bunting, no pennants, no banners, blank facades without names or plaques, no shop signs.")
NEG = (", flag, national flag, flagpole, bunting, pennant, banner, plaque, name on the facade, signboard, lettering, "
       "frame, border, ornamental frame")
for line in open(sys.argv[1]):
    j = json.loads(line)
    if j["name"].startswith(("postcards/", "photos/")):
        j["prompt"] += CLEAN
        j["neg"] += NEG
    print(json.dumps(j))
