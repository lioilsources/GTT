#!/usr/bin/env python3
"""Procedural seamless textures 512² of Cairo (style V), Mexico City (style R) and Miami (style S), from above: flat
solid fills, no gradients, palettes color.city.<city>.
Cairo: dusty asphalt with sand drifts, square limestone paving, flat plaster roof with sand and hairline cracks.
Mexico City: pale dusty asphalt with cracks, grey cantera slabs with small tezontle squares, red clay quarry tiles.
Miami: smooth grey asphalt with tar seams, pale concrete slabs with broom lines, white membrane roof with seams.
  python3 proc_tex_cairo_mexico_miami.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save

out = sys.argv[1]


def flat(rng, base, cells, amp=0.05):
    """Base colour with two flat spot tones."""
    n = noise(rng, cells) * 0.5 + noise(rng, cells * 2) * 0.5
    return np.where((n > 0.64)[..., None], base * (1 + amp),
                    np.where((n < 0.36)[..., None], base * (1 - amp), base)).astype(np.float32)


def cracks(img, rng, count, col, width=1):
    """Wandering hairlines, wrapping at the edges -> seamless."""
    for _ in range(count):
        x, y, ang = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(0, 2 * np.pi)
        for _ in range(rng.integers(60, 180)):
            ang += rng.normal(0, 0.3); x += np.cos(ang); y += np.sin(ang)
            for o in range(width):
                img[int(y) % N, (int(x) + o) % N] = col


def slabs(img, rng, size, base, joint, w=2, tones=(1.0, 1.04, 0.95, 1.02, 0.98)):
    for r in range(N // size):
        for c in range(N // size):
            img[r * size:(r + 1) * size, c * size:(c + 1) * size] = base * float(rng.choice(tones))
    for k in range(N // size):
        img[k * size:k * size + w, :] = joint
        img[:, k * size:k * size + w] = joint


# --- Cairo ---
rng = np.random.default_rng(3051)
base = hexc("#6E6658")
img = flat(rng, base, 8)
sand = quant(noise(rng, 5) * 0.7 + noise(rng, 32) * 0.3, 5) > 0.7  # thin drifts of Nile dust
img[sand] = img[sand] * 0.8 + hexc("#D6C8AA") * 0.2
speckle(img, rng, 2000, [base * 1.25, base * 0.8, hexc("#B5A88C")], 1.2)
save(img, f"{out}/cities/cairo/asphalt.png")

rng = np.random.default_rng(3052)
base = hexc("#D6C8AA")
img = np.zeros((N, N, 3), np.float32)
slabs(img, rng, 64, base, base * 0.76)
worn = noise(rng, 7) > 0.74
img[worn] = img[worn] * 0.95
speckle(img, rng, 900, [base * 0.88, base * 1.07, base * 0.8], 1.2)
save(img, f"{out}/cities/cairo/sidewalk.png")

rng = np.random.default_rng(3053)
base = hexc("#D2C3A2")
img = flat(rng, base, 5, 0.06)
for k in range(2):  # low parapet joints between the roof fields
    img[k * 256:k * 256 + 4, :] = base * 0.72
    img[:, k * 256:k * 256 + 4] = base * 0.72
cracks(img, rng, 9, base * 0.78)
speckle(img, rng, 1600, [base * 0.85, base * 1.08, hexc("#A08C68")], 1.5)
save(img, f"{out}/cities/cairo/roof.png")

# --- Mexico City ---
rng = np.random.default_rng(3151)
base = hexc("#7A746C")
img = flat(rng, base, 8)
cracks(img, rng, 7, base * 0.72, 2)
speckle(img, rng, 2300, [base * 1.28, base * 0.8, hexc("#8E6A5E")], 1.1)
save(img, f"{out}/cities/mexicocity/asphalt.png")

rng = np.random.default_rng(3152)
base = hexc("#DCCDB6")
img = np.zeros((N, N, 3), np.float32)
slabs(img, rng, 128, base, base * 0.74, 3)
t = hexc("#A8665A")
for r in range(4):  # small tezontle squares on the crossings of the joints, wrapping at the edges
    for c in range(4):
        ys, xs = (np.arange(-11, 14) + r * 128) % N, (np.arange(-11, 14) + c * 128) % N
        img[np.ix_(ys, xs)] = t * float(rng.choice([1.0, 0.94, 1.06]))
speckle(img, rng, 1100, [base * 0.88, base * 1.06, base * 0.8], 1.3)
save(img, f"{out}/cities/mexicocity/sidewalk.png")

rng = np.random.default_rng(3153)
base = hexc("#B9A48A")
img = np.zeros((N, N, 3), np.float32)
slabs(img, rng, 32, base, base * 0.8, 2, (1.0, 1.05, 0.94, 0.9, 1.02))
for r in range(N // 32):  # single older red clay tiles
    for c in range(N // 32):
        if rng.random() < 0.14:
            img[r * 32 + 2:(r + 1) * 32, c * 32 + 2:(c + 1) * 32] = base * 0.7 + hexc("#A8553F") * 0.3
speckle(img, rng, 1300, [base * 0.84, base * 1.08], 1.2)
save(img, f"{out}/cities/mexicocity/roof.png")

# --- Miami ---
rng = np.random.default_rng(3251)
base = hexc("#66676B")
img = flat(rng, base, 6, 0.04)
cracks(img, rng, 4, base * 0.7, 3)  # sealed tar lines
speckle(img, rng, 2400, [base * 1.3, base * 0.8, hexc("#B8B2A4")], 1.1)  # crushed coral stone in the asphalt
save(img, f"{out}/cities/miami/asphalt.png")

rng = np.random.default_rng(3252)
base = hexc("#E6E1D6")
img = np.zeros((N, N, 3), np.float32)
slabs(img, rng, 128, base, base * 0.78, 3, (1.0, 1.02, 0.97))
for y in range(0, N, 8):  # broom lines across the slab, one flat tone
    if y % 128 > 6:
        img[y, :] = img[y, :] * 0.965
speckle(img, rng, 800, [base * 0.9, hexc("#F2C9B0"), base * 0.84], 1.2)
save(img, f"{out}/cities/miami/sidewalk.png")

rng = np.random.default_rng(3253)
base = hexc("#E9E4D8")
img = flat(rng, base, 4, 0.025)
for y in range(0, N, 128):  # membrane seams
    img[y:y + 3, :] = base * 0.82
for x, y0 in ((64, 0), (320, 128), (192, 256), (448, 384)):
    img[y0:y0 + 128, x:x + 3] = base * 0.82
puddle = quant(noise(rng, 5), 4) > 0.74
img[puddle] = img[puddle] * 0.95
speckle(img, rng, 1200, [base * 0.88, base * 1.04, hexc("#C9C2B2")], 1.3)
save(img, f"{out}/cities/miami/roof.png")
print("ok")
