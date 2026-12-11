#!/usr/bin/env python3
"""Procedural seamless Rome textures 512² (style M from above: flat solid fills, no gradients, palette
color.city.rome): warm grey asphalt, travertine sidewalk slabs in running bond, terracotta coppi tile roof.
  python3 proc_tex_rome.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save
out = sys.argv[1]

# asphalt: warm grey (token asphalt), two flat spot tones, sharp pebbles
rng = np.random.default_rng(2551)
ASPHALT = "#5E5A55"
base = hexc(ASPHALT)
hi, lo = base * 1.06, base * 0.94
n = quant(noise(rng, 8) * 0.5 + noise(rng, 16) * 0.5, 3)
img = np.where((n > 0.66)[..., None], hi, np.where((n < 0.34)[..., None], lo, base)).astype(np.float32)
speckle(img, rng, 2200, [base * 1.25, base * 0.8, base * 1.4], 1.1)
save(img, f"{out}/cities/rome/asphalt.png")

# sidewalk: travertine slabs (token sidewalk) 128 × 64 px in running bond (every other row shifted by half a
# slab), a few slabs in a second tone, dark joints of 3 px wrapping at the edges -> seamless; travertine pores
# as short horizontal dark dashes
rng = np.random.default_rng(2552)
SIDEWALK = "#DCCFB4"
base = hexc(SIDEWALK)
tones = [base, base * 1.03, base * 0.96, base * 1.01]
img = np.zeros((N, N, 3), np.float32)
sw, sh = 128, 64
for r in range(N // sh):
    off = (sw // 2) * (r % 2)
    for c in range(N // sw):
        t = tones[rng.integers(len(tones))]
        xs = (np.arange(c * sw, (c + 1) * sw) + off) % N
        img[r * sh:(r + 1) * sh][:, xs] = t
joint = base * 0.72
for r in range(N // sh):
    for o in (-1, 0, 1):
        img[(r * sh + o) % N, :] = joint
    off = (sw // 2) * (r % 2)
    for c in range(N // sw):
        for o in (-1, 0, 1):
            img[r * sh:(r + 1) * sh, (c * sw + off + o) % N] = joint
pore = base * 0.8
for _ in range(500):
    x, y, ln = int(rng.integers(N)), int(rng.integers(N)), int(rng.integers(3, 9))
    img[y, (x + np.arange(ln)) % N] = pore
speckle(img, rng, 500, [base * 0.88, base * 1.06], 1.0)
save(img, f"{out}/cities/rome/sidewalk.png")

# roof: terracotta coppi (token roof), 16 columns of 32 px: channels in a darker tone between rounded caps
# with a light left half and a shaded right half (light from the top-left), staggered course lines every 64 px
rng = np.random.default_rng(2553)
ROOF = "#C0643F"
base = hexc(ROOF)
img = np.zeros((N, N, 3), np.float32)
cw = 32
x = np.arange(N) % cw
col = np.where(x < 6, 0, np.where(x < 19, 1, np.where(x < 28, 2, 0)))  # channel, lit cap, shaded cap
shade = [base * 0.78, base * 1.08, base * 0.94]
for k in range(3):
    img[:, col == k] = shade[k]
for c in range(N // cw):
    tint = [1.0, 1.04, 0.96, 1.0][rng.integers(4)]
    img[:, c * cw:(c + 1) * cw] *= tint
    off = 32 * (c % 2)
    for y in range(0, N, 64):
        yy = (y + off) % N
        img[yy:yy + 3, c * cw + 6:c * cw + 28] = base * 0.66  # tile overlap shadow
p = noise(rng, 4) > 0.7
img[p] = img[p] * 0.93  # weathering patches
speckle(img, rng, 1200, [base * 0.85, base * 1.12, hexc("#8C5A3C")], 1.1)
save(img, f"{out}/cities/rome/roof.png")
print("ok")
