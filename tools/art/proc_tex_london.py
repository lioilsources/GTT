#!/usr/bin/env python3
"""Procedural seamless London textures 512² (style K from above: flat solid fills, no gradients, palette
color.city.london): asphalt, York stone paving flags in running bond, dark slate roof courses.
  python3 proc_tex_london.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save
out = sys.argv[1]

# asphalt: dark warm grey (token asphalt), two flat spot tones, sharp pebbles
rng = np.random.default_rng(2351)
ASPHALT = "#46484C"
base = hexc(ASPHALT)
hi, lo = base * 1.06, base * 0.94
n = quant(noise(rng, 8) * 0.5 + noise(rng, 16) * 0.5, 3)
img = np.where((n > 0.66)[..., None], hi, np.where((n < 0.34)[..., None], lo, base)).astype(np.float32)
speckle(img, rng, 2200, [base * 1.3, base * 0.8, base * 1.45], 1.1)
save(img, f"{out}/cities/london/asphalt.png")

# sidewalk: large buff York stone flags (token sidewalk) in running bond, 4 rows of 128 px, flags of 128 or
# 256 px along each row with a random offset; every row sums to 512 px and joints wrap -> seamless
rng = np.random.default_rng(2352)
SIDEWALK = "#CBC3B1"
base = hexc(SIDEWALK)
tones = [base, base * 1.04, base * 0.95, base * 1.02, base * 0.98]
img = np.zeros((N, N, 3), np.float32)
joint = base * 0.7
rh = N // 4
for r in range(4):
    lens = [256, 128, 128] if rng.random() < 0.5 else [128, 256, 128]
    x0 = int(rng.integers(0, 8)) * 32 + 16 * r
    for ln in lens:
        xs = (np.arange(x0, x0 + ln)) % N
        img[r * rh:(r + 1) * rh][:, xs] = tones[rng.integers(len(tones))]
        for o in (-1, 0, 1):
            img[r * rh:(r + 1) * rh, (x0 + o) % N] = joint
        x0 += ln
for r in range(4):  # row joints last, so the next row's flags don't cover the wrapped one
    for o in (-1, 0, 1):
        img[(r * rh + o) % N, :] = joint
p = quant(noise(rng, 6), 3) > 0.66  # flat weathering patches
img[p] = img[p] * 0.96
speckle(img, rng, 900, [base * 0.86, base * 1.08, base * 0.8], 1.0)
save(img, f"{out}/cities/london/sidewalk.png")

# roof: dark slate (token roof) in horizontal courses of 32 px, slates of 32 px staggered by half a slate per
# course, a dark lower edge per course (light from the top-left), a few slates in a second tone
rng = np.random.default_rng(2353)
ROOF = "#4D5359"
base = hexc(ROOF)
tones = [base, base * 1.06, base * 0.94, base * 1.1]
img = np.zeros((N, N, 3), np.float32)
ch, sw = 32, 32
for r in range(N // ch):
    off = (r % 2) * (sw // 2)
    for c in range(N // sw):
        xs = (np.arange(c * sw, (c + 1) * sw) + off) % N
        img[r * ch:(r + 1) * ch][:, xs] = tones[rng.integers(len(tones))]
        img[r * ch:(r + 1) * ch, (c * sw + off) % N] = base * 0.7
    img[(r + 1) * ch - 3:(r + 1) * ch, :] = base * 0.66  # course shadow
speckle(img, rng, 1200, [base * 0.85, base * 1.15, base * 0.9], 1.0)
save(img, f"{out}/cities/london/roof.png")
print("ok")
