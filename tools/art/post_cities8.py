#!/usr/bin/env python3
"""GTT cities of M13–M20 (batch cities8, L40S): seed pick (<city>_pick.json), flat repaint of stray writing, flags and marks
(_fix, rectangles x0 y0 x1 y1 in 1088x1360 coordinates -> dominant colour of the surroundings, optionally
the colour of a sample point [x, y], or "row"), crop of postcards and photo spots 1080x1350, 256 colours;
souvenirs cropped to content, square with a 6 % margin, 512², alpha (like post_istanbul.py);
NPC portraits 256 colours with alpha, <id>.png = copy of _neutral (like batch gtt-npc-cities).
  python3 post_cities8.py CITY ROOT ASSETS   (ROOT holds png/{postcards,photos}/CITY/, alpha/souvenirs/,
                                               alpha/npc/CITY/)"""
import sys, os, json, shutil, numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
CITY = sys.argv[1]
PICK = json.load(open(os.path.join(HERE, f"{CITY}_pick.json")))
FIX = PICK.pop("_fix", {})
# _crop: {"<kind>/<id>": [x0, y0, x1, y1]} cuts a drawn frame away before the 1080x1350 resize
CROP = PICK.pop("_crop", {})


def fill(a, x0, y0, x1, y1, sample=None):
    """Rectangle -> dominant colour of the surroundings; with `sample` [x, y] -> colour of that point,
    with "row" -> per row the colour left of the rectangle, ["row", x] -> per row the colour at column x,
    "vert" -> per column a blend from the pixel above to the pixel below."""
    if isinstance(sample, list) and sample and sample[0] == "match":
        # ["match", [sx, sy], [tx, ty], tol]: only pixels close to the colour at (sx, sy) take the colour at
        # (tx, ty), e.g. bare skin -> the shirt (no hard rectangle on a portrait)
        src = a[sample[1][1], sample[1][0]].astype(np.int32); dst = a[sample[2][1], sample[2][0]].copy()
        r = a[y0:y1, x0:x1].astype(np.int32)
        m = np.abs(r - src).sum(axis=2) <= sample[3]
        a[y0:y1, x0:x1][m] = dst
        return
    if sample == "vert":  # each column blends from the pixel above to the pixel below (sky gradient)
        top, bot = a[max(y0 - 2, 0), x0:x1].astype(np.float32), a[min(y1 + 1, a.shape[0] - 1), x0:x1].astype(np.float32)
        t = ((np.arange(y0, y1) - y0 + 0.5) / (y1 - y0))[:, None, None]
        a[y0:y1, x0:x1] = (top[None] * (1 - t) + bot[None] * t).astype(np.uint8)
        return
    if sample == "row" or (isinstance(sample, list) and sample[0] == "row"):
        # each row takes the colour just left of the rectangle, or at column ["row", x] (keeps a sky gradient)
        xs = max(x0 - 2, 0) if sample == "row" else sample[1]
        a[y0:y1, x0:x1] = a[y0:y1, xs][:, None]
        return
    if sample:
        a[y0:y1, x0:x1] = a[sample[1], sample[0]].copy()
        return
    ring = np.concatenate([a[y0:y1, max(x0 - 3, 0)], a[y0:y1, min(x1 + 2, a.shape[1] - 1)],
                           a[max(y0 - 3, 0), x0:x1], a[min(y1 + 2, a.shape[0] - 1), x0:x1]])
    q = (ring // 24).astype(int); keys = q[:, 0] * 10000 + q[:, 1] * 100 + q[:, 2]
    u, c = np.unique(keys, return_counts=True)  # dominant colour of the ring (not a mean across an edge)
    a[y0:y1, x0:x1] = np.median(ring[keys == u[c.argmax()]], axis=0).astype(np.uint8)


# _autocrop: true cuts a plain paper margin (colour of the corner) that Qwen-Image drew around the picture
AUTOCROP = PICK.pop("_autocrop", False)


def autocrop(a, tol=40, share=0.5, min_px=8):
    """Inner box without a uniform margin in the corner colour, None when there is no margin."""
    c = a[4, 4].astype(int); d = np.abs(a.astype(int) - c).sum(axis=2) > tol
    edge = np.concatenate([d[:6].ravel(), d[-6:].ravel(), d[:, :6].ravel(), d[:, -6:].ravel()])
    if edge.mean() > 0.03: return None  # the outer band is not one plain paper colour: no margin
    rows = np.where(d.mean(axis=1) > share)[0]; cols = np.where(d.mean(axis=0) > share)[0]
    if not len(rows) or not len(cols): return None
    x0, x1, y0, y1 = cols.min(), cols.max(), rows.min(), rows.max()
    if max(x0, y0, a.shape[1] - 1 - x1, a.shape[0] - 1 - y1) < min_px: return None
    x0, y0, x1, y1 = x0 + 4, y0 + 4, x1 - 4, y1 - 4
    h = y1 - y0; w = int(h * 0.8)  # keep 4:5 around the centre of the inner box
    cx = (x0 + x1) // 2
    if w > x1 - x0: w = x1 - x0; h = int(w / 0.8); cy = (y0 + y1) // 2; y0, y1 = cy - h // 2, cy + h // 2
    else: x0, x1 = cx - w // 2, cx + w // 2
    return [int(x0), int(y0), int(x1), int(y1)]


root, assets = sys.argv[2], sys.argv[3]
for kind in ("postcards", "photos"):
    out = os.path.join(assets, kind, CITY)
    os.makedirs(out, exist_ok=True)
    for k, s in PICK.get(kind, {}).items():
        im = Image.open(f"{root}/png/{kind}/{CITY}/{k}_s{s}.png").convert("RGB")
        if im.size != (1088, 1360): im = im.resize((1088, 1360), Image.LANCZOS)  # smaller renders (M30 art 2)
        a = np.asarray(im).copy()
        for b in FIX.get(f"{kind}/{k}", []): fill(a, *b)
        im = Image.fromarray(a); w, h = im.size; l, t = (w - 1080) // 2, (h - 1350) // 2
        c = CROP.get(f"{kind}/{k}") or (autocrop(a) if AUTOCROP else None)
        im = im.crop(tuple(c)).resize((1080, 1350), Image.LANCZOS) if c else im.crop((l, t, l + 1080, t + 1350))
        im.quantize(256, method=Image.Quantize.MEDIANCUT).save(f"{out}/{k}.png", optimize=True)
        print(kind, k, s)
out = os.path.join(assets, "souvenirs")
os.makedirs(out, exist_ok=True)
for k, s in PICK.get("souvenirs", {}).items():
    im = Image.open(f"{root}/alpha/souvenirs/{k}_s{s}.png").convert("RGBA")
    if FIX.get(f"souvenirs/{k}"):  # flat repaint of RGB, alpha kept (e.g. the crown on a phone box)
        a4 = np.asarray(im).copy(); rgb = a4[..., :3].copy()
        for b in FIX[f"souvenirs/{k}"]: fill(rgb, *b)
        a4[..., :3] = rgb; im = Image.fromarray(a4)
    a = im.getchannel("A").point(lambda v: 255 if v > 8 else 0)
    im = im.crop(a.getbbox()); w, h = im.size; side = int(max(w, h) / 0.88)
    c = Image.new("RGBA", (side, side), (0, 0, 0, 0)); c.paste(im, ((side - w) // 2, (side - h) // 2))
    c.resize((512, 512), Image.LANCZOS).quantize(256, method=Image.Quantize.FASTOCTREE).save(f"{out}/{k}.png", optimize=True)
    print("souvenir", k, s)
src, out = f"{root}/alpha/npc/{CITY}", os.path.join(assets, "npc", CITY)
if os.path.isdir(src):
    os.makedirs(out, exist_ok=True)
    for f in sorted(os.listdir(src)):
        if f.endswith(".png"):
            im = Image.open(os.path.join(src, f)).convert("RGBA")
            c = CROP.get(f"npc/{CITY}/{f[:-4]}")
            if c:  # cut away what the model would not leave out (bare midriff), keep the card size
                im = im.crop(tuple(c)).resize(im.size, Image.LANCZOS)
            fx = FIX.get(f"npc/{CITY}/{f[:-4]}", [])
            if fx:  # flat repaint of RGB, alpha kept
                a = np.asarray(im).copy(); rgb = a[..., :3].copy()
                for b in fx: fill(rgb, *b)
                a[..., :3] = rgb; im = Image.fromarray(a)
            im.quantize(256, method=Image.Quantize.FASTOCTREE).save(
                os.path.join(out, f), optimize=True)
    for f in sorted(os.listdir(out)):
        if f.endswith("_neutral.png"):
            shutil.copy(os.path.join(out, f), os.path.join(out, f.replace("_neutral", "")))
    print("npc", len(os.listdir(out)))
