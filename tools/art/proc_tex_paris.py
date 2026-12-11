#!/usr/bin/env python3
"""Procedural seamless Paris textures 512² (style J from above: flat solid fills, no gradients, palette
color.city.paris): warm grey asphalt, pale limestone sidewalk slabs in running bond, blue-grey zinc roofs with
standing seams. python3 proc_tex_paris.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save
out = sys.argv[1]

# asphalt: warm grey (token asphalt), two flat spot tones, sharp pebbles
rng = np.random.default_rng(2251)
ASPHALT = "#6E6A66"
base = hexc(ASPHALT)
hi, lo = base * 1.05, base * 0.95
n = quant(noise(rng, 8) * 0.5 + noise(rng, 16) * 0.5, 3)
img = np.where((n > 0.66)[..., None], hi, np.where((n < 0.34)[..., None], lo, base)).astype(np.float32)
speckle(img, rng, 2200, [base * 1.2, base * 0.82, base * 1.3], 1.1)
save(img, f"{out}/cities/paris/asphalt.png")

# sidewalk: pale limestone slabs (token sidewalk) in running bond, 8 rows of 64 px, 4 slabs of 128 px per row,
# every other row shifted by half a slab, a few slabs in a second tone, joints of 3 px wrapping -> seamless
rng = np.random.default_rng(2252)
SIDEWALK = "#DDD3BE"
base = hexc(SIDEWALK)
tones = [base, base * 1.03, base * 0.96, base * 1.015]
img = np.zeros((N, N, 3), np.float32)
th, tw = N // 8, N // 4
joint = base * 0.74
for r in range(8):
    off = (tw // 2) * (r % 2)
    for c in range(4):
        x0 = c * tw + off
        tone = tones[rng.integers(len(tones))]
        for x in range(x0, x0 + tw):
            img[r * th:(r + 1) * th, x % N] = tone
        for o in (-1, 0, 1):
            img[r * th:(r + 1) * th, (x0 + o) % N] = joint
    for o in (-1, 0, 1):
        img[(r * th + o) % N, :] = joint
n = quant(noise(rng, 6), 3)
img = img + (n[..., None] - 0.5) * base * 0.04
speckle(img, rng, 700, [base * 0.88, base * 1.06, base * 0.82], 1.0)
save(img, f"{out}/cities/paris/sidewalk.png")

# roof: blue-grey zinc (token roof) with vertical standing seams every 32 px (light ridge on the left, dark
# shadow on the right, light from the top-left), flat weathering patches, a few rows of small chimney pots
rng = np.random.default_rng(2253)
ROOF, ROOF_EDGE = "#7D8C99", "#4F5B66"
base, edge = hexc(ROOF), hexc(ROOF_EDGE)
n = quant(noise(rng, 6), 3)
img = base + (n[..., None] - 0.5) * base * 0.07
p = noise(rng, 3) > 0.68
img[p] = img[p] * 0.95
for x in range(0, N, 32):
    img[:, x % N] = base * 1.16
    img[:, (x + 1) % N] = base * 1.08
    img[:, (x + 2) % N] = edge
for _ in range(4):
    x, y = int(rng.integers(16, N - 48)), int(rng.integers(16, N - 32))
    for k in range(3):  # a short row of terracotta chimney pots on a stone stack
        cx = x + k * 10
        img[y + 3:y + 13, cx + 3:cx + 11] = edge * 0.8  # shadow toward bottom-right
        img[y:y + 10, cx:cx + 8] = hexc("#B07A5E")
    img[y + 10:y + 14, x:x + 30] = hexc("#CFC0A3")
speckle(img, rng, 1500, [base * 0.88, base * 1.08, base * 0.92], 1.1)
save(img, f"{out}/cities/paris/roof.png")
print("ok")
