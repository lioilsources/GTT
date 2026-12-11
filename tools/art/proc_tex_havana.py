#!/usr/bin/env python3
"""Procedural seamless Havana textures 512² (style I from above: flat solid fills, no gradients, palette
color.city.havana): faded sun-bleached asphalt with patch repairs, worn limestone sidewalk slabs in running
bond, flat terracotta tile roof terrace (azotea) with whitewashed patches.
  python3 proc_tex_havana.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save
out = sys.argv[1]

# asphalt: faded warm grey (token asphalt), two flat spot tones, a few darker rectangular patch repairs
# (wrapping at the edges -> seamless), pale pebbles
rng = np.random.default_rng(2151)
ASPHALT = "#6B6A66"
base = hexc(ASPHALT)
hi, lo = base * 1.06, base * 0.94
n = quant(noise(rng, 8) * 0.5 + noise(rng, 16) * 0.5, 3)
img = np.where((n > 0.66)[..., None], hi, np.where((n < 0.34)[..., None], lo, base)).astype(np.float32)
for _ in range(4):
    x, y = int(rng.integers(0, N)), int(rng.integers(0, N))
    w, h = int(rng.integers(40, 110)), int(rng.integers(30, 80))
    ys, xs = np.arange(y, y + h) % N, np.arange(x, x + w) % N
    img[np.ix_(ys, xs)] = base * 0.86
speckle(img, rng, 2200, [base * 1.3, base * 0.8, hexc("#B8AE98")], 1.1)
save(img, f"{out}/cities/havana/asphalt.png")

# sidewalk: worn limestone slabs (token sidewalk), 8 rows of 64 px, slabs 128 px long in running bond, a few
# slabs in a second tone, joints of 3 px wrapping at the edges -> seamless
rng = np.random.default_rng(2152)
SIDEWALK = "#D9CFBC"
base = hexc(SIDEWALK)
tones = [base, base * 1.04, base * 0.95, base * 1.02, base * 0.92]
img = np.zeros((N, N, 3), np.float32)
th, tw = N // 8, N // 4
joint = base * 0.74
for r in range(8):
    off = (tw // 2) * (r % 2)
    for c in range(4):
        xs = (np.arange(c * tw, (c + 1) * tw) + off) % N
        img[r * th:(r + 1) * th][:, xs] = tones[rng.integers(len(tones))]
        for o in (-1, 0, 1):
            img[r * th:(r + 1) * th, (c * tw + off + o) % N] = joint
    for o in (-1, 0, 1):
        img[(r * th + o) % N, :] = joint
speckle(img, rng, 900, [base * 0.86, base * 1.08, base * 0.8], 1.0)
save(img, f"{out}/cities/havana/sidewalk.png")

# roof: flat azotea of square terracotta tiles (token roof), 16 × 16 tiles of 32 px with pale mortar joints,
# sun-faded tiles, whitewashed patches (token roofEdge) and small square water tank bases with a hard shadow
# (light from the top-left)
rng = np.random.default_rng(2153)
ROOF = "#B8573C"
base = hexc(ROOF)
tones = [base, base * 1.05, base * 0.94, base * 0.7 + hexc("#E3A869") * 0.3]
img = np.zeros((N, N, 3), np.float32)
t = N // 16
for r in range(16):
    for c in range(16):
        img[r * t:(r + 1) * t, c * t:(c + 1) * t] = tones[rng.integers(len(tones))]
p = noise(rng, 3) > 0.72
img[p] = img[p] * 0.4 + hexc("#F4EFE4") * 0.6
mortar = hexc("#D9C3A8")
for k in range(16):
    img[(k * t) % N, :] = mortar
    img[:, (k * t) % N] = mortar
for _ in range(3):
    x, y = int(rng.integers(20, N - 60)), int(rng.integers(20, N - 60))
    img[y + 6:y + 42, x + 6:x + 42] = base * 0.55  # shadow toward bottom-right
    img[y:y + 36, x:x + 36] = hexc("#F4EFE4")
speckle(img, rng, 1500, [base * 0.82, base * 1.12, hexc("#F4EFE4")], 1.1)
save(img, f"{out}/cities/havana/roof.png")
print("ok")
