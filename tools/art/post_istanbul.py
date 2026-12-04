#!/usr/bin/env python3
"""GTT Istanbul (styl F): výběr seedů (istanbul_pick.json), ploché přebarvení falešných nápisů, vlajek a medailonů
(_fix, obdélníky x0 y0 x1 y1 v souřadnicích 1088×1360 -> převládající barva okolí, volitelně
barva vzorového bodu [x, y]), ořez pohlednic a fotomíst
1080×1350, 256 barev; suvenýry ořez na obsah, čtverec s okrajem 6 %, 512², alfa (jako post_cities2.py);
portréty NPC 256 barev s alfou, <id>.png = kopie _neutral (jako dávka gtt-npc-cities).
  python3 post_istanbul.py ROOT ASSETS   (ROOT obsahuje png/{postcards,photos}/istanbul/, alpha/souvenirs/,
                                          alpha/npc/istanbul/)"""
import sys, os, json, shutil, numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
PICK = json.load(open(os.path.join(HERE, "istanbul_pick.json")))
FIX = PICK.pop("_fix", {})


def fill(a, x0, y0, x1, y1, sample=None):
    """Obdélník -> převládající barva okolí; s `sample` [x, y] -> barva toho bodu (např. lak tramvaje pod nápisem)."""
    if sample:
        a[y0:y1, x0:x1] = a[sample[1], sample[0]].copy()
        return
    ring = np.concatenate([a[y0:y1, max(x0 - 3, 0)], a[y0:y1, min(x1 + 2, a.shape[1] - 1)],
                           a[max(y0 - 3, 0), x0:x1], a[min(y1 + 2, a.shape[0] - 1), x0:x1]])
    q = (ring // 24).astype(int); keys = q[:, 0] * 10000 + q[:, 1] * 100 + q[:, 2]
    u, c = np.unique(keys, return_counts=True)  # převládající barva okolí (ne průměr přes hranu)
    a[y0:y1, x0:x1] = np.median(ring[keys == u[c.argmax()]], axis=0).astype(np.uint8)


root, assets = sys.argv[1], sys.argv[2]
for kind in ("postcards", "photos"):
    out = os.path.join(assets, kind, "istanbul")
    os.makedirs(out, exist_ok=True)
    for k, s in PICK[kind].items():
        a = np.asarray(Image.open(f"{root}/png/{kind}/istanbul/{k}_s{s}.png").convert("RGB")).copy()
        for b in FIX.get(f"{kind}/{k}", []): fill(a, *b)
        im = Image.fromarray(a); w, h = im.size; l, t = (w - 1080) // 2, (h - 1350) // 2
        im.crop((l, t, l + 1080, t + 1350)).quantize(256, method=Image.Quantize.MEDIANCUT).save(f"{out}/{k}.png", optimize=True)
        print(kind, k, s)
out = os.path.join(assets, "souvenirs")
os.makedirs(out, exist_ok=True)
for k, s in PICK["souvenirs"].items():
    im = Image.open(f"{root}/alpha/souvenirs/{k}_s{s}.png").convert("RGBA")
    a = im.getchannel("A").point(lambda v: 255 if v > 8 else 0)
    im = im.crop(a.getbbox()); w, h = im.size; side = int(max(w, h) / 0.88)
    c = Image.new("RGBA", (side, side), (0, 0, 0, 0)); c.paste(im, ((side - w) // 2, (side - h) // 2))
    c.resize((512, 512), Image.LANCZOS).quantize(256, method=Image.Quantize.FASTOCTREE).save(f"{out}/{k}.png", optimize=True)
    print("souvenir", k, s)
src, out = f"{root}/alpha/npc/istanbul", os.path.join(assets, "npc", "istanbul")
if os.path.isdir(src):
    os.makedirs(out, exist_ok=True)
    for f in sorted(os.listdir(src)):
        if f.endswith(".png"):
            Image.open(os.path.join(src, f)).convert("RGBA").quantize(256, method=Image.Quantize.FASTOCTREE).save(
                os.path.join(out, f), optimize=True)
    for f in sorted(os.listdir(out)):
        if f.endswith("_neutral.png"):
            shutil.copy(os.path.join(out, f), os.path.join(out, f.replace("_neutral", "")))
    print("npc", len(os.listdir(out)))
