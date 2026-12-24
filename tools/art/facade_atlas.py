#!/usr/bin/env python3
"""City facade atlas (specs/citylook.md "Fasády"): one tall texture per city whose strips repeat along the wall.

  uv run --with numpy --with pillow --with pyyaml python tools/art/facade_atlas.py CITY... [--src DIR]

Reads content/looks.yaml (archetypes), design/tokens.json (palette, night) and the picked generated images
DIR/<city>/<archetype>/{body,ground,crown}_s<seed>.png (the seed and the cut of every piece are in looks.yaml:
`s` seed, `y`, `x` px ranges, `n` repeats across, `of` another archetype's picture, `solid` a plain colour). Writes
assets/cities/<city>/facade/{day,night}.webp and layout.json. A strip = one picture of one wall colour:
  body    4 bays x `storeys` storeys, cut from floor line to floor line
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


def fade(a, k):
    """Calmer picture: k of the way to its mean colour and half as much of the saturation away."""
    a = a + (a.mean((0, 1), keepdims=True) - a) * k
    return a + (a.mean(2, keepdims=True) - a) * k * .5


def piece(src, city, aid, part, conf):
    """The picked cut of one picture, repeating across; None = no such piece."""
    c = conf.get(part)
    if c is None:
        return None
    if "solid" in c:
        return np.ones((64, 256, 3), np.float32) * rgb(c["solid"])
    a = load(os.path.join(src, city, c.get("of", aid), f"{c.get('pic', part)}_s{c['s']}.png"))
    a = a[c["y"][0]:c["y"][1]]
    if "x" in c:
        a = a[:, c["x"][0]:c["x"][1]]
        a = wrap_x(np.concatenate([a, a[:, :16]], 1), a.shape[1], 16)
    else:
        a = wrap_x(a, 4 * period(a, 1, 150, 262)[0] if c.get("auto") else a.shape[1] - 24, 24)
    return fade(np.concatenate([a] * c.get("n", 1), 1), c.get("fade", 0))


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
    sat, dark = np.clip(((mx - mn) / np.maximum(mx, 1e-3) - .3) / .1, 0, 1), np.clip((.45 - mx) / .1, 0, 1)
    # Glass towers glow through their coloured glass, stone and sheds only through dark openings.
    m = details(src, "wall")[..., 0] * np.maximum(sat, dark) if conf["tint"] == "wall" else sat if conf.get("glow") else dark
    lit = rng.permutation(rows * BAYS)[:round(rows * BAYS * share)]
    for c in lit:
        r, b = divmod(int(c), BAYS)
        y0, y1, x0, x1 = int((r + .1) * h), int((r + .95) * h), int((b + .14) * w), int((b + .86) * w)
        glow = look["a"] + (look["b"] - look["a"]) * rng.random()
        k = m[y0:y1, x0:x1, None]
        d = day[y0:y1, x0:x1]
        out[y0:y1, x0:x1] = out[y0:y1, x0:x1] * (1 - k) + (d * .25 + glow * (.5 + .45 * d.mean(2)[..., None])) * k
    return out


def seamless(a):
    """Repeats both ways: the rolled picture is blended in towards the edges."""
    a = fit(a, 512, 512)
    x = np.abs(np.arange(512) - 255.5) / 255.5
    k = np.clip((1 - np.maximum.outer(x, x)) / .3, 0, 1)[..., None]
    return a * k + np.roll(a, (256, 256), (0, 1)) * (1 - k)


def draw_item(name):
    """A roof item from straight above, flat style (the generator only draws them in perspective)."""
    n = 512
    im = Image.new("RGBA", (n, n), (255, 255, 255, 0))
    d = ImageDraw.Draw(im)
    dark, sh = (28, 34, 44, 255), (20, 26, 38, 90)
    if name.startswith("tank_"):
        c = {"black": (58, 62, 70), "blue": (46, 125, 196), "orange": (232, 122, 48)}[name[5:]]
        lite, deep = tuple(min(255, v + 40) for v in c), tuple(int(v * .72) for v in c)
        d.ellipse((70, 70, 500, 500), fill=sh)
        d.ellipse((30, 30, 450, 450), fill=deep + (255,))
        d.ellipse((50, 50, 430, 430), fill=c + (255,))
        d.arc((90, 90, 390, 390), 180, 290, fill=lite + (255,), width=22)
        d.ellipse((160, 160, 320, 320), fill=deep + (255,)); d.ellipse((174, 174, 306, 306), fill=lite + (255,))
    elif name == "ac":
        d.rectangle((60, 60, 496, 496), fill=sh)
        d.rounded_rectangle((20, 20, 450, 450), 30, fill=(214, 219, 224, 255), outline=(150, 158, 168, 255), width=12)
        d.ellipse((75, 75, 395, 395), fill=(88, 97, 110, 255))
        for a in range(0, 360, 60):
            d.pieslice((95, 95, 375, 375), a, a + 32, fill=(168, 176, 186, 255))
        d.ellipse((205, 205, 265, 265), fill=(214, 219, 224, 255))
    elif name == "solar":
        for y in (60, 270):
            d.rectangle((40, y + 14, 500, y + 200), fill=sh)
            d.rectangle((20, y, 480, y + 180), fill=(208, 214, 222, 255))
            for k in range(3):
                x = 32 + k * 150
                d.rectangle((x, y + 12, x + 136, y + 168), fill=(30, 58, 118, 255))
                for g in (45, 91):
                    d.line((x + g, y + 12, x + g, y + 168), fill=(74, 108, 172, 255), width=4)
                d.line((x, y + 90, x + 136, y + 90), fill=(74, 108, 172, 255), width=4)
    elif name == "pool":
        d.rounded_rectangle((16, 90, 496, 370), 40, fill=(250, 248, 242, 255))
        d.rounded_rectangle((44, 118, 468, 342), 26, fill=(64, 196, 212, 255))
        for k in range(3):
            d.arc((90 + k * 120, 170 + 30 * (k % 2), 210 + k * 120, 250 + 30 * (k % 2)), 200, 340, fill=(190, 240, 244, 255), width=9)
        for x in (90, 180, 330):
            d.rounded_rectangle((x, 392, x + 46, 486), 10, fill=(244, 170, 110, 255))
            d.rounded_rectangle((x, 392, x + 46, 418), 10, fill=(250, 248, 242, 255))
    elif name == "laundry":
        cols = [(238, 122, 100), (250, 248, 242), (70, 160, 180), (242, 200, 90), (236, 150, 176), (110, 170, 120)]
        for r, y in enumerate((90, 230, 370)):
            d.line((14, y, 498, y), fill=dark, width=6)
            for k in range(5):
                d.rectangle((30 + k * 94, y, 100 + k * 94, y + 54 + 14 * ((k + r) % 3)), fill=cols[(k * 2 + r) % 6] + (255,))
    elif name == "plants":
        for k, (x, y) in enumerate(((110, 110), (300, 90), (420, 230), (120, 300), (290, 280), (390, 410), (180, 440))):
            d.ellipse((x - 62, y - 62, x + 62, y + 62), fill=(190, 96, 62, 255))
            g = ((86, 140, 74), (112, 166, 88), (64, 118, 76))[k % 3]
            for a in range(0, 360, 60):
                q = np.radians(a + 13 * k)
                cx, cy = x + 34 * np.cos(q), y + 34 * np.sin(q)
                d.ellipse((cx - 30, cy - 30, cx + 30, cy + 30), fill=g + (255,))
    elif name == "tarp":
        d.polygon([(40, 60), (470, 30), (496, 440), (70, 480)], fill=(48, 118, 200, 255))
        d.polygon([(40, 60), (250, 45), (300, 250), (70, 480)], fill=(72, 142, 220, 255))
        d.line([(250, 45), (300, 250), (280, 460)], fill=(34, 88, 158, 255), width=8)
        for x, y in ((40, 60), (446, 34), (468, 410), (66, 446)):
            d.rectangle((x, y, x + 40, y + 30), fill=(176, 84, 60, 255))
    elif name == "dish":
        d.ellipse((90, 90, 500, 500), fill=sh)
        d.ellipse((30, 30, 450, 450), fill=(196, 202, 210, 255)); d.ellipse((50, 50, 430, 430), fill=(240, 243, 246, 255))
        d.arc((110, 110, 370, 370), 20, 130, fill=(196, 202, 210, 255), width=20)
        d.line((240, 240, 350, 130), fill=dark, width=14); d.ellipse((325, 105, 375, 155), fill=dark)
    else:
        sys.exit(f"no drawing of {name}")
    return np.asarray(im.resize((ITEM, ITEM), Image.LANCZOS)).astype(np.float32) / 255


def build(city, look, tokens, src, looks_items):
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
        parts = {}
        for part in ("body", "ground", "crown"):
            a = piece(src, city, aid, part, conf)
            m = conf["storey_m"] if part == "body" else conf[f"{part}_m"]
            parts[part] = fit(a, W, max(2, round(m * ppm)))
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
                v[part] = strip(d, nightly(d, a, conf, night, rng, (conf.get("lit_rows", rows), lit) if part == "body" else None))
            entry["variants"].append(v)
        layout["archetypes"].append(entry)
    # Roof materials: the picture twice across the atlas, one strip = one picture high.
    layout["roofs"], used = [], []
    for conf in look.get("roofs", []):
        a = load(os.path.join(src, conf.get("of", city), "roof", f"{conf['id']}_s{conf['s']}.png"))
        k = conf.get("crop", .06)
        a = seamless(a[int(k * a.shape[0]):int((1 - k) * a.shape[0]), int(k * a.shape[1]):int((1 - k) * a.shape[1])])
        a = np.concatenate([fit(fade(a, conf.get("fade", 0)), W // 2, W // 2)] * 2, 1)
        layout["roofs"].append({k: conf[k] for k in ("id", "classes", "weight")} | {
            "districts": conf.get("districts", []), "ridge": conf.get("ridge", False), "tileM": 2 * conf["size_m"],
            "stripM": conf["size_m"], "strip": strip(a, a * rgb("#4A4A58") * night["tint"]), "items": conf.get("items", {})})
        used += [i for i in conf.get("items", {}) if i not in used]
    # Items: cut out of their white background, four in a row.
    layout["items"] = {}
    for at in range(0, len(used), 4):
        row = np.zeros((ITEM, W, 4), np.float32)
        for k, name in enumerate(used[at:at + 4]):
            it = draw_item(name)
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
    for c in a.cities:
        build(c, looks[c], tokens, a.src, looks["items"])


if __name__ == "__main__":
    main()
