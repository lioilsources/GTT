#!/usr/bin/env python3
"""GTT loteria cards: pick a seed, cut the drawn paper margin, 224x288 (the card face is 0.78), 128 colours.
  python3 post_loteria.py RAW_DIR OUT_DIR      (OUT_DIR = assets/minigames/loteria)
PICK overrides the seed of a card (default 2201) after a look at the batch."""
import os, sys
from PIL import Image

sys.path.insert(0, os.path.dirname(__file__))
from make_loteria import CARDS  # noqa: E402

PICK = {"nube": 2202}  # 2201 had a scribble like a signature under the picture
MARGIN = 0.055
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
for cid, _ in CARDS:
    im = Image.open(f"{src}/{cid}_s{PICK.get(cid, 2201)}.png").convert("RGB")
    w, h = im.size
    mx, my = int(w * MARGIN), int(h * MARGIN)
    im = im.crop((mx, my, w - mx, h - my)).resize((224, 288), Image.LANCZOS)
    im.quantize(128, method=Image.Quantize.MEDIANCUT).save(f"{out}/{cid}.png", optimize=True)
print("ok", len(CARDS))
