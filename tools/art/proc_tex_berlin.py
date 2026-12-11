#!/usr/bin/env python3
"""Procedural seamless Berlin textures 512² (style L from above: flat solid fills, no gradients, palette
color.city.berlin): asphalt, Berlin sidewalk (a middle band of large slabs between strips of small mosaic
cobbles), flat gravel roofs with membrane seams.
  python3 proc_tex_berlin.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save
out = sys.argv[1]

# asphalt: neutral dark grey (token asphalt), two flat spot tones, sharp pebbles
rng = np.random.default_rng(2451)
ASPHALT = "#45474A"
base = hexc(ASPHALT)
hi, lo = base * 1.06, base * 0.94
n = quant(noise(rng, 8) * 0.5 + noise(rng, 16) * 0.5, 3)
img = np.where((n > 0.66)[..., None], hi, np.where((n < 0.34)[..., None], lo, base)).astype(np.float32)
speckle(img, rng, 2200, [base * 1.3, base * 0.8, base * 1.45], 1.1)
save(img, f"{out}/cities/berlin/asphalt.png")

# sidewalk (token sidewalk): rows 96..416 = band of large slabs 128 × 160 px (two rows, staggered),
# rows 416..512 + 0..96 (contiguous across the wrap) = small mosaic cobbles of 16 px in random tones,
# dark joints wrapping at the edges -> seamless
rng = np.random.default_rng(2452)
SIDEWALK = "#CBC9C2"
base = hexc(SIDEWALK)
img = np.zeros((N, N, 3), np.float32)
joint = base * 0.72
c0, c1 = 96, 416
slab_tones = [base * 1.03, base * 1.0, base * 0.97]
for r, y0 in enumerate((c0, c0 + 160)):
    off = 64 * r
    for c in range(4):
        x0 = (c * 128 + off) % N
        cols = (np.arange(128) + x0) % N
        img[y0:y0 + 160][:, cols] = slab_tones[rng.integers(len(slab_tones))]
    for o in (-1, 0, 1):
        img[y0 + o, :] = joint
        for c in range(4):
            img[y0:y0 + 160, (c * 128 + off + o) % N] = joint
for o in (-1, 0, 1):
    img[c1 + o, :] = joint
cob_tones = [base * 0.92, base * 0.86, base * 0.98, base * 0.8, base * 1.04]
rows = [(y % N) for y in range(c1, c1 + 192)]
for i in range(0, 192, 16):
    shift = rng.integers(0, 8)
    for j in range(0, N, 16):
        ys = [rows[(i + k) % 192] for k in range(16)]
        xs = (np.arange(16) + j + shift) % N
        img[np.ix_(ys, xs)] = cob_tones[rng.integers(len(cob_tones))]
        img[np.ix_(ys, [xs[0]])] = joint
    img[rows[i], :] = joint
for o in (-1, 0, 1):
    img[c1 + o, :] = joint
    img[c0 + o, :] = joint
speckle(img, rng, 700, [base * 0.88, base * 1.08, base * 0.8], 1.0)
save(img, f"{out}/cities/berlin/sidewalk.png")

# roof: flat grey gravel roof (token roof), membrane seams in a 2 × 2 grid, darker weathering patches,
# small square vents with a hard shadow (light from the top-left)
rng = np.random.default_rng(2453)
ROOF = "#9A9893"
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
speckle(img, rng, 2600, [base * 0.85, base * 1.1, base * 0.9], 1.3)
save(img, f"{out}/cities/berlin/roof.png")
print("ok")
