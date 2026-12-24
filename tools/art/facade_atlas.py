#!/usr/bin/env python3
"""City facade atlas (specs/citylook.md "Fasády"): one tall texture per city whose strips repeat along the wall.

  uv run --with numpy --with pillow --with pyyaml python tools/art/facade_atlas.py CITY... [--src DIR]

Reads content/looks.yaml (archetypes), design/tokens.json (palette, night) and the picked generated images
DIR/<city>/<archetype>/{body,ground,crown}_s<seed>.png (tools/art/facades_pick.json). Writes
assets/cities/<city>/facade/{day,night}.webp and layout.json. A strip = one picture of one wall colour:
  body    4 bays x `storeys` storeys, cut on the period of the windows and on a floor line
  ground  4 bays, the storey standing on the ground
  crown   4 bays, the top of the wall
  roof    a material seen from above (repeats along the ridge), items of the roofs with alpha
`tint: wall`: the neutral plaster takes the palette colour, coloured details and dark openings keep theirs.
Night is made of the day strips: dark walls and round(lit x cells) glowing bays of every body strip."""
import argparse, json, os, sys

import numpy as np
import yaml
from PIL import Image, ImageDraw

W, PAD, BAYS, ITEM = 512, 8, 4, 128
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255


def load(path):
    return np.asarray(Image.open(path).convert("RGB")).astype(np.float32) / 255


def fit(a, w, h):
    im = Image.fromarray((np.clip(a, 0, 1) * 255).round().astype(np.uint8))
    return np.asarray(im.resize((w, h), Image.LANCZOS)).astype(np.float32) / 255


def period(a, axis, lo, hi):
    """Best repeat distance of the edges along axis: autocorrelation, short periods win ties."""
    g = np.abs(np.diff(a.mean(2), axis=axis))
    n, best = g.shape[axis], (-1, lo)
    for p in range(lo, min(hi, n - 40)):
        x, y = np.take(g, range(0, n - p), axis).ravel()[::11], np.take(g, range(p, n), axis).ravel()[::11]
        c = float(np.corrcoef(x, y)[0, 1])
        if c > best[0] + 1e-3:
            best = (c, p)
    return best[1], best[0]


def wrap_x(a, length, fade=20):
    """A crop `length` wide that repeats: the overhang is cross-faded into its start."""
    n = a.shape[1]
    length = min(length, n - fade)
    s = max(0, (n - length - fade) // 2)
    b, o = a[:, s:s + length].copy(), a[:, s + length:s + length + fade]
    k = np.linspace(1, 0, o.shape[1])[None, :, None]
    b[:, :o.shape[1]] = o * k + b[:, :o.shape[1]] * (1 - k)
    return b


def cut_body(a, conf):
    """One storey, 4 bays: x on the window period, y from floor line to floor line."""
    px, cx = period(a, 1, 150, 300)
    py, cy = period(a, 0, 180, 480)
    x = wrap_x(a, conf.get("cut_bays", BAYS) * px)
    # The floor line: the row whose surroundings change least along the wall (ledges, string courses).
    calm = np.convolve(a.std(1).mean(1), np.ones(9) / 9, "same")
    lo = conf.get("cut_y")
    if lo is None:
        lo = int(np.argmin(calm[20:a.shape[0] - py - 20])) + 20
    return x[lo:lo + py], {"bay_px": px, "storey_px": py, "x": round(cx, 2), "y": round(cy, 2), "from": lo}


def details(a, tint):
    """1 where the picture keeps its own colour (details, openings), 0 on the wall."""
    mx, mn = a.max(2), a.min(2)
    sat = (mx - mn) / np.maximum(mx, 1e-3)
    if tint == "wall":
        m = np.maximum(np.clip((sat - .055) / .05, 0, 1), np.clip((.3 - mx) / .1, 0, 1))
    else:
        wall = np.median(a.reshape(-1, 3), axis=0)
        m = np.clip((np.abs(a - wall).max(2) - .12) / .1, 0, 1)
    return m[..., None]


def paint(a, tint, colour):
    if tint != "wall":
        return a
    m = details(a, tint)
    return np.clip(a.mean(2) / .88, 0, 1)[..., None] * colour * (1 - m) + a * m


def nightly(day, src, conf, look, rng, cells):
    """Dark strip; `cells` = (storeys, share) lights bays of a body, None = no light."""
    out = day * rgb("#4A4A58") * look["tint"]
    if not cells:
        return out
    rows, share = cells
    h, w = day.shape[0] / rows, day.shape[1] / BAYS
    # Light shows through coloured shutters, glass and dark openings, not on pale frames or the wall.
    mx, mn = src.max(2), src.min(2)
    m = details(src, conf["tint"])[..., 0] * np.maximum(np.clip(((mx - mn) / np.maximum(mx, 1e-3) - .3) / .1, 0, 1), np.clip((.45 - mx) / .1, 0, 1))
    lit = rng.permutation(rows * BAYS)[:round(rows * BAYS * share)]
    for c in lit:
        r, b = divmod(int(c), BAYS)
        y0, y1, x0, x1 = int((r + .1) * h), int((r + .95) * h), int((b + .14) * w), int((b + .86) * w)
        glow = look["a"] + (look["b"] - look["a"]) * rng.random()
        k = m[y0:y1, x0:x1, None]
        d = day[y0:y1, x0:x1]
        out[y0:y1, x0:x1] = out[y0:y1, x0:x1] * (1 - k) + (d * .25 + glow * (.5 + .45 * d.mean(2)[..., None])) * k
    return out


def seamless(a, crop=.06):
    """Repeats both ways: the rolled picture is blended in towards the edges."""
    c = int(a.shape[0] * crop)
    a = fit(a[c:-c, c:-c], 512, 512)
    x = np.abs(np.arange(512) - 255.5) / 255.5
    k = np.clip((1 - np.maximum.outer(x, x)) / .3, 0, 1)[..., None]
    return a * k + np.roll(a, (256, 256), (0, 1)) * (1 - k)


def cutout(a):
    """An item on white: RGBA square ITEM px, the white joined to the border is transparent."""
    white = (a.min(2) > .93)
    im = Image.fromarray((white * 255).astype(np.uint8)).convert("RGB")
    h, w = white.shape
    for p in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (w // 2, 0), (w // 2, h - 1), (0, h // 2), (w - 1, h // 2)):
        if im.getpixel(p) == (255, 255, 255):
            ImageDraw.floodfill(im, p, (255, 0, 0))
    solid = np.any(np.asarray(im) != (255, 0, 0), 2)
    ys, xs = np.where(solid)
    cx, cy, r = (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2, max(np.ptp(xs), np.ptp(ys)) / 2 + 4
    rgba = np.concatenate([a, solid[..., None].astype(np.float32)], 2)
    out = Image.fromarray((np.clip(rgba, 0, 1) * 255).round().astype(np.uint8)).crop(tuple(int(v) for v in (cx - r, cy - r, cx + r, cy + r)))
    return np.asarray(out.resize((ITEM, ITEM), Image.LANCZOS)).astype(np.float32) / 255, w, h


def build(city, look, tokens, picks, src, looks_items):
    tk = tokens["color"]["city"][city]
    night = {"tint": rgb(tk["nightTint"]), "a": rgb(tk["nightLitA"]), "b": rgb(tk["nightLitB"])}
    lit = yaml.safe_load(open(os.path.join(ROOT, "content/tuning.yaml")))["look"]["night"]["lit"][city]
    rng = np.random.default_rng(sum(map(ord, city)))
    days, nights, y = [], [], 0
    layout = {"version": 1, "width": W, "archetypes": []}

    def strip(d, n):
        nonlocal y
        d, n = (s if s.shape[2] == 4 else np.concatenate([s, np.ones(s.shape[:2] + (1,), np.float32)], 2) for s in (d, n))
        pad = lambda s: np.concatenate([np.repeat(s[:1], PAD, 0), s, np.repeat(s[-1:], PAD, 0)])
        days.append(pad(d)); nights.append(pad(n))
        v = [y + PAD, y + PAD + d.shape[0]]
        y += d.shape[0] + 2 * PAD
        return v

    # A plain strip first: left half white (roofs, neon), right half the dark wall of the night.
    plain = np.ones((16, W, 3), np.float32)
    dark = plain.copy(); dark[:, W // 2:] = rgb("#4A4A58")
    layout["plain"] = strip(plain, dark)
    for conf in look["facades"]:
        aid, tint = conf["id"], conf["tint"]
        ppm = W / (BAYS * conf["bay_m"])
        pick = picks[city][aid]
        pic = lambda part: load(os.path.join(src, city, aid, f"{part}_s{pick[part]}.png"))
        body, info = cut_body(pic("body"), conf)
        print(city, aid, info)
        parts = {"body": fit(body, W, round(conf["storey_m"] * ppm))}
        for part in ("ground", "crown"):
            a = pic(part)
            y0, y1 = conf.get(f"cut_{part}", [0, a.shape[0]])
            parts[part] = fit(wrap_x(a[y0:y1], a.shape[1] - 24, 24), W, round(conf[f"{part}_m"] * ppm))
        rows = conf.get("storeys", 2)
        parts["body"] = np.concatenate([parts["body"]] * rows)
        colours = [tk["facades"][i] for i in conf["colors"]] if tint == "wall" else ["#FFFFFF"]
        entry = {k: conf[k] for k in ("id", "classes", "weight")} | {
            "districts": conf.get("districts", []), "tileM": BAYS * conf["bay_m"], "bays": BAYS,
            "bodyM": conf["storey_m"] * rows, "groundM": conf["ground_m"], "crownM": conf["crown_m"], "variants": []}
        for c in colours:
            v = {}
            for part, a in parts.items():
                d = paint(a, tint, rgb(c))
                v[part] = strip(d, nightly(d, a, conf, night, rng, (rows, lit) if part == "body" else None))
            entry["variants"].append(v)
        layout["archetypes"].append(entry)
    # Roof materials: the picture twice across the atlas, one strip = one picture high.
    layout["roofs"], used = [], []
    for conf in look.get("roofs", []):
        a = seamless(load(os.path.join(src, city, "roof", f"{conf['id']}_s{picks[city]['roof'][conf['id']]}.png")))
        if conf.get("turn"):
            a = np.rot90(a)
        a = np.concatenate([fit(a, W // 2, W // 2)] * 2, 1)
        layout["roofs"].append({k: conf[k] for k in ("id", "classes", "weight")} | {
            "districts": conf.get("districts", []), "ridge": conf.get("ridge", False), "tileM": 2 * conf["size_m"],
            "stripM": conf["size_m"], "strip": strip(a, a * rgb("#4A4A58") * night["tint"]), "items": conf.get("items", {})})
        used += [i for i in conf.get("items", {}) if i not in used]
    # Items: cut out of their white background, four in a row.
    layout["items"] = {}
    for at in range(0, len(used), 4):
        row = np.zeros((ITEM, W, 4), np.float32)
        for k, name in enumerate(used[at:at + 4]):
            it, w, h = cutout(load(os.path.join(src, "items", f"{name}_s{picks['items'][name]}.png")))
            row[:, k * ITEM:(k + 1) * ITEM] = it
            m = looks_items[name]
            layout["items"][name] = {"u0": k * ITEM / W, "u1": (k + 1) * ITEM / W, "w": m, "h": m}
        dark = row.copy(); dark[..., :3] *= rgb("#4A4A58") * night["tint"]
        v = strip(row, dark)
        for name in used[at:at + 4]:
            layout["items"][name]["strip"] = v
    layout["height"] = y
    if y > 8192:
        sys.exit(f"{city}: atlas {y} px tall, over 8192")
    out = os.path.join(ROOT, "assets/cities", city, "facade")
    os.makedirs(out, exist_ok=True)
    for name, s in (("day", days), ("night", nights)):
        im = Image.fromarray((np.clip(np.concatenate(s), 0, 1) * 255).round().astype(np.uint8))
        im.save(os.path.join(out, name + ".webp"), quality=86, method=6, exact=True)
    with open(os.path.join(out, "layout.json"), "w") as f:
        json.dump(layout, f, separators=(",", ":"))
        f.write("\n")
    print(city, f"{W}x{y}", {n: os.path.getsize(os.path.join(out, n)) // 1024 for n in ("day.webp", "night.webp", "layout.json")}, "KiB")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cities", nargs="+")
    ap.add_argument("--src", default=os.path.join(ROOT, "run/art/png"))
    a = ap.parse_args()
    looks = yaml.safe_load(open(os.path.join(ROOT, "content/looks.yaml")))
    tokens = json.load(open(os.path.join(ROOT, "design/tokens.json")))
    picks = json.load(open(os.path.join(ROOT, "tools/art/facades_pick.json")))
    for c in a.cities:
        build(c, looks[c], tokens, picks, a.src, looks["items"])


if __name__ == "__main__":
    main()
