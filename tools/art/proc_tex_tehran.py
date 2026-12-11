#!/usr/bin/env python3
"""Procedural seamless Tehran textures 512² (style N from above: flat solid fills, no gradients, palette
color.city.tehran): dusty asphalt, sand brick pavers in a basket weave, flat roofs of square clay tiles.
  python3 proc_tex_tehran.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save
out = sys.argv[1]

# asphalt: dusty warm grey (token asphalt), two flat spot tones, sharp pebbles and a little sand dust
rng = np.random.default_rng(2651)
ASPHALT = "#6A645C"
base = hexc(ASPHALT)
hi, lo = base * 1.05, base * 0.95
n = quant(noise(rng, 8) * 0.5 + noise(rng, 16) * 0.5, 3)
img = np.where((n > 0.66)[..., None], hi, np.where((n < 0.34)[..., None], lo, base)).astype(np.float32)
speckle(img, rng, 2200, [base * 1.25, base * 0.8, hexc("#B8A888")], 1.1)
save(img, f"{out}/cities/tehran/asphalt.png")

# sidewalk: sand brick pavers (token sidewalk) in a basket weave, 8 × 8 squares of 64 px, each square two bricks
# horizontal or vertical in a checkerboard, a few bricks in a second tone, dark joints of 3 px wrapping at the
# edges -> seamless
rng = np.random.default_rng(2652)
SIDEWALK = "#D6C29E"
base = hexc(SIDEWALK)
tones = [base, base * 1.04, base * 0.95, base * 1.02, hexc("#C99A6B") * 0.35 + base * 0.65]
joint = base * 0.7
img = np.zeros((N, N, 3), np.float32)
t = N // 8
for r in range(8):
    for c in range(8):
        y0, x0 = r * t, c * t
        for b in range(2):
            tone = tones[rng.integers(len(tones))] if rng.random() < 0.9 else tones[-1]
            if (r + c) % 2:
                img[y0 + b * t // 2:y0 + (b + 1) * t // 2, x0:x0 + t] = tone
            else:
                img[y0:y0 + t, x0 + b * t // 2:x0 + (b + 1) * t // 2] = tone
        mid = t // 2
        if (r + c) % 2:
            img[(y0 + mid - 1) % N:y0 + mid + 1, x0:x0 + t] = joint
        else:
            img[y0:y0 + t, (x0 + mid - 1) % N:x0 + mid + 1] = joint
for k in range(8):
    for o in (-1, 0, 1):
        img[(k * t + o) % N, :] = joint
        img[:, (k * t + o) % N] = joint
speckle(img, rng, 700, [base * 0.88, base * 1.08, base * 0.8], 1.0)
save(img, f"{out}/cities/tehran/sidewalk.png")

# roof: flat roof of square clay tiles (token roof), 16 × 16 tiles of 32 px with thin pale mortar joints,
# weathered patches, a few small square vents and water tanks with a hard lapis shadow (light from the top-left)
rng = np.random.default_rng(2653)
ROOF = "#B89A70"
base = hexc(ROOF)
img = np.zeros((N, N, 3), np.float32)
t = N // 16
ttones = [base, base * 1.04, base * 0.96, base * 0.92]
for r in range(16):
    for c in range(16):
        img[r * t:(r + 1) * t, c * t:(c + 1) * t] = ttones[rng.integers(len(ttones))]
mortar = hexc("#E6D3B0") * 0.6 + base * 0.4
for k in range(16):
    img[(k * t) % N, :] = mortar
    img[:, (k * t) % N] = mortar
p = noise(rng, 3) > 0.68
img[p] = img[p] * 0.94
shadow = hexc("#2B3A67") * 0.45 + base * 0.55
for _ in range(6):
    x, y = int(rng.integers(20, N - 60)), int(rng.integers(20, N - 60))
    s = int(rng.choice([16, 22, 30]))
    img[y + 5:y + s + 5, x + 5:x + s + 5] = shadow  # shadow toward bottom-right
    img[y:y + s, x:x + s] = hexc("#E6D3B0") if s == 30 else base * 1.12
speckle(img, rng, 1500, [base * 0.85, base * 1.1, base * 0.9], 1.2)
save(img, f"{out}/cities/tehran/roof.png")
print("ok")
