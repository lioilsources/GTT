#!/usr/bin/env python3
"""Procedural seamless Hong Kong textures 512² (style H from above: flat solid fills, no gradients, palette
color.city.hongkong): asphalt, square sidewalk tiles, flat concrete roofs with membrane seams.
  python3 proc_tex_hongkong.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save
out = sys.argv[1]

# asphalt: dark blue-grey (token asphalt), two flat spot tones, sharp pebbles
rng = np.random.default_rng(1551)
ASPHALT = "#3E4449"
base = hexc(ASPHALT)
hi, lo = base * 1.06, base * 0.94
n = quant(noise(rng, 8) * 0.5 + noise(rng, 16) * 0.5, 3)
img = np.where((n > 0.66)[..., None], hi, np.where((n < 0.34)[..., None], lo, base)).astype(np.float32)
speckle(img, rng, 2200, [base * 1.3, base * 0.8, base * 1.45], 1.1)
save(img, f"{out}/cities/hongkong/asphalt.png")

# sidewalk: square concrete paving tiles (token sidewalk), 8 × 8 tiles of 64 px, a few tiles in a second tone,
# dark joints of 3 px wrapping at the edges -> seamless
rng = np.random.default_rng(1552)
SIDEWALK = "#D3D7CC"
base = hexc(SIDEWALK)
tones = [base, base * 1.04, base * 0.96, base * 1.02]
img = np.zeros((N, N, 3), np.float32)
t = N // 8
for r in range(8):
    for c in range(8):
        img[r * t:(r + 1) * t, c * t:(c + 1) * t] = tones[rng.integers(len(tones))]
joint = base * 0.72
for k in range(8):
    for o in (-1, 0, 1):
        img[(k * t + o) % N, :] = joint
        img[:, (k * t + o) % N] = joint
speckle(img, rng, 700, [base * 0.88, base * 1.08, base * 0.8], 1.0)
save(img, f"{out}/cities/hongkong/sidewalk.png")

# roof: flat grey concrete roof (token roof), membrane seams in a 2 × 2 grid, darker weathering patches,
# small square vents with a hard shadow (light from the top-left)
rng = np.random.default_rng(1553)
ROOF = "#8FA39C"
base = hexc(ROOF)
n = quant(noise(rng, 6), 3)
img = base + (n[..., None] - 0.5) * base * 0.08
p = noise(rng, 3) > 0.66
img[p] = img[p] * 0.94
seam = base * 0.78
for y in (0, 256):
    img[(y - 1) % N:y + 2, :] = seam
for x in (0, 256):
    img[:, (x - 1) % N:x + 2] = seam
for _ in range(5):
    x, y = int(rng.integers(20, N - 40)), int(rng.integers(20, N - 40))
    if abs(x % 256 - 128) > 100 or abs(y % 256 - 128) > 100:
        continue
    img[y + 4:y + 22, x + 4:x + 22] = base * 0.62  # shadow toward bottom-right
    img[y:y + 18, x:x + 18] = base * 1.12
speckle(img, rng, 1800, [base * 0.85, base * 1.1, base * 0.9], 1.2)
save(img, f"{out}/cities/hongkong/roof.png")
print("ok")
