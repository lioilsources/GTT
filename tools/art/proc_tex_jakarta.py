#!/usr/bin/env python3
"""Procedural seamless Jakarta textures 512² (style O from above: flat solid fills, no gradients, palette
color.city.jakarta): monsoon grey asphalt with darker wet patches, concrete paving blocks in running bond
(the common Jakarta sidewalk), terracotta clay tile roof (genteng) in overlapping rows.
  python3 proc_tex_jakarta.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save
out = sys.argv[1]

# asphalt: monsoon grey (token asphalt), two flat spot tones, a few darker rain-darkened patches
# (wrapping at the edges -> seamless), sharp pebbles
rng = np.random.default_rng(2751)
ASPHALT = "#5A6066"
base = hexc(ASPHALT)
hi, lo = base * 1.06, base * 0.94
n = quant(noise(rng, 8) * 0.5 + noise(rng, 16) * 0.5, 3)
img = np.where((n > 0.66)[..., None], hi, np.where((n < 0.34)[..., None], lo, base)).astype(np.float32)
wet = quant(noise(rng, 4), 4) > 0.74
img[wet] = img[wet] * 0.88
speckle(img, rng, 2200, [base * 1.3, base * 0.8, base * 1.45], 1.1)
save(img, f"{out}/cities/jakarta/asphalt.png")

# sidewalk: concrete paving blocks (token sidewalk), 16 rows of 32 px, blocks 64 px long in running bond, a few
# blocks in a second tone, joints of 2 px wrapping at the edges -> seamless
rng = np.random.default_rng(2752)
SIDEWALK = "#DCCBA6"
base = hexc(SIDEWALK)
tones = [base, base * 1.04, base * 0.95, base * 1.02, base * 0.98]
img = np.zeros((N, N, 3), np.float32)
rh, bw = 32, 64
joint = base * 0.74
for r in range(N // rh):
    off = (bw // 2) * (r % 2)
    for c in range(N // bw):
        xs = np.arange(c * bw + off, (c + 1) * bw + off) % N
        img[r * rh:(r + 1) * rh, xs] = tones[rng.integers(len(tones))]
        img[r * rh:(r + 1) * rh, (c * bw + off) % N] = joint
        img[r * rh:(r + 1) * rh, (c * bw + off + 1) % N] = joint
    img[r * rh, :] = joint
    img[(r * rh + 1) % N, :] = joint
moss = noise(rng, 6) > 0.8  # a few damp greenish blocks after the rain
img[moss] = img[moss] * np.array([0.92, 0.97, 0.9], np.float32)
speckle(img, rng, 700, [base * 0.88, base * 1.08, base * 0.8], 1.0)
save(img, f"{out}/cities/jakarta/sidewalk.png")

# roof: terracotta clay tiles (token roof), 16 rows of 32 px, tiles 32 px wide, every row offset by half a tile,
# a dark shadow line under each row and a light lip on top (light from the top-left), weathered darker patches
rng = np.random.default_rng(2753)
ROOF = "#B5583A"
base = hexc(ROOF)
img = np.zeros((N, N, 3), np.float32)
th, tw = 32, 32
for r in range(N // th):
    off = (tw // 2) * (r % 2)
    for c in range(N // tw):
        xs = np.arange(c * tw + off, (c + 1) * tw + off) % N
        img[r * th:(r + 1) * th, xs] = base * float(rng.choice([1.0, 1.05, 0.95, 0.9]))
        img[r * th:(r + 1) * th, (c * tw + off) % N] = base * 0.72
    img[(r + 1) * th - 4:(r + 1) * th, :] = base * 0.62  # shadow under the row
    img[r * th:r * th + 2, :] = base * 1.15  # lit lip
n = quant(noise(rng, 5), 3) > 0.66
img[n] = img[n] * 0.92
speckle(img, rng, 1500, [base * 0.85, base * 1.1, hexc("#4E7A5A")], 1.0)
save(img, f"{out}/cities/jakarta/roof.png")
print("ok")
