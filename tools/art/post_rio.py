#!/usr/bin/env python3
"""GTT Rio (styl G): výběr seedů (rio_pick.json), ploché přebarvení falešných nápisů, vlajek a medailonů
(_fix, obdélníky x0 y0 x1 y1 v souřadnicích 1088×1360 -> převládající barva okolí, volitelně
barva vzorového bodu [x, y], nebo "row" = každý řádek barvou vlevo od obdélníku, nebo ["flat", r, g, b] = silueta jedním tónem), ořez pohlednic a fotomíst
1080×1350, 256 barev; suvenýry ořez na obsah, čtverec s okrajem 6 %, 512², alfa (jako post_cities2.py);
portréty NPC 256 barev s alfou, <id>.png = kopie _neutral (jako dávka gtt-npc-cities).
  python3 post_rio.py ROOT ASSETS   (ROOT obsahuje png/{postcards,photos,styleboard}/rio/, alpha/souvenirs/,
                                          alpha/npc/rio/)"""
import sys, os, json, shutil, numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
_pick = os.path.join(HERE, "rio_pick.json")
PICK = json.load(open(_pick)) if os.path.exists(_pick) else {"postcards": {}, "photos": {}, "souvenirs": {}}
FIX = PICK.pop("_fix", {})


def fill(a, x0, y0, x1, y1, sample=None):
    """Obdélník -> převládající barva okolí; s `sample` [x, y] -> barva toho bodu (např. lak tramvaje pod nápisem)."""
    if sample == "row":  # tenký svislý objekt (stožár): každý řádek barvou pixelu vlevo od obdélníku
        a[y0:y1, x0:x1] = a[y0:y1, max(x0 - 3, 0)][:, None].copy()
        return
    if isinstance(sample, list) and len(sample) == 4 and sample[0] == "flat":
        # ["flat", r, g, b]: vše v obdélníku, co se liší od barvy pozadí (levý horní roh), jedním tónem
        # (silueta bez detailů, např. socha na Corcovadu podle X7)
        bg = a[y0, x0].astype(int)
        m = np.abs(a[y0:y1, x0:x1].astype(int) - bg).sum(axis=2) > 60
        a[y0:y1, x0:x1][m] = np.array(sample[1:], np.uint8)
        return
    if sample:
        a[y0:y1, x0:x1] = a[sample[1], sample[0]].copy()
        return
    ring = np.concatenate([a[y0:y1, max(x0 - 3, 0)], a[y0:y1, min(x1 + 2, a.shape[1] - 1)],
                           a[max(y0 - 3, 0), x0:x1], a[min(y1 + 2, a.shape[0] - 1), x0:x1]])
    q = (ring // 24).astype(int); keys = q[:, 0] * 10000 + q[:, 1] * 100 + q[:, 2]
    u, c = np.unique(keys, return_counts=True)  # převládající barva okolí (ne průměr přes hranu)
    a[y0:y1, x0:x1] = np.median(ring[keys == u[c.argmax()]], axis=0).astype(np.uint8)


root, assets = sys.argv[1], sys.argv[2]
for f in PICK.get("styleboard", []):  # style board: celé plátno, jen 256 barev
    os.makedirs(os.path.join(assets, "styleboard", "rio"), exist_ok=True)
    Image.open(f"{root}/png/styleboard/rio/{f}.png").convert("RGB").quantize(256, method=Image.Quantize.MEDIANCUT).save(
        os.path.join(assets, "styleboard", "rio", f + ".png"), optimize=True)
    print("styleboard", f)
for kind in ("postcards", "photos"):
    out = os.path.join(assets, kind, "rio")
    os.makedirs(out, exist_ok=True)
    for k, s in PICK.get(kind, {}).items():
        a = np.asarray(Image.open(f"{root}/png/{kind}/rio/{k}_s{s}.png").convert("RGB")).copy()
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
src, out = f"{root}/alpha/npc/rio", os.path.join(assets, "npc", "rio")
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
