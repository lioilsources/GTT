#!/usr/bin/env python3
"""Procedural seamless Buenos Aires textures 512² (style P from above: flat solid fills, no gradients, palette
color.city.buenosaires): dark ochre asphalt, grooved square sidewalk tiles (baldosa vainilla), slate roofs with
staggered shingle rows. python3 proc_tex_buenosaires.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save
out = sys.argv[1]

# asphalt: dark ochre (token asphalt), two flat spot tones, sharp pebbles
rng = np.random.default_rng(2851)
ASPHALT = "#5A4A32"
base = hexc(ASPHALT)
hi, lo = base * 1.06, base * 0.94
n = quant(noise(rng, 8) * 0.5 + noise(rng, 16) * 0.5, 3)
img = np.where((n > 0.66)[..., None], hi, np.where((n < 0.34)[..., None], lo, base)).astype(np.float32)
speckle(img, rng, 2200, [base * 1.3, base * 0.8, base * 1.45], 1.1)
save(img, f"{out}/cities/buenosaires/asphalt.png")

# sidewalk: square cream tiles (token sidewalk) with the typical porteño groove pattern, 8 × 8 tiles of 64 px,
# each tile with three raised bands separated by two thin grooves (direction alternating like a checkerboard),
# dark joints of 3 px wrapping at the edges -> seamless
rng = np.random.default_rng(2852)
SIDEWALK = "#DCD1BA"
base = hexc(SIDEWALK)
tones = [base, base * 1.03, base * 0.96, base * 1.015]
img = np.zeros((N, N, 3), np.float32)
t = N // 8
groove = base * 0.84
for r in range(8):
    for c in range(8):
        tone = tones[rng.integers(len(tones))]
        img[r * t:(r + 1) * t, c * t:(c + 1) * t] = tone
        for g in (t // 3, 2 * t // 3):
            if (r + c) % 2 == 0:
                img[r * t + g:r * t + g + 2, c * t + 6:(c + 1) * t - 6] = groove
            else:
                img[r * t + 6:(r + 1) * t - 6, c * t + g:c * t + g + 2] = groove
joint = base * 0.72
for k in range(8):
    for o in (-1, 0, 1):
        img[(k * t + o) % N, :] = joint
        img[:, (k * t + o) % N] = joint
speckle(img, rng, 700, [base * 0.88, base * 1.06, base * 0.8], 1.0)
save(img, f"{out}/cities/buenosaires/sidewalk.png")

# roof: slate mansard (token roof) in staggered shingle rows of 16 px, each shingle 32 px wide with a light
# lower edge (light from the top-left) and a dark joint on the right, flat weathering patches, a few cream
# (token roofEdge) chimney stacks with a hard shadow toward bottom-right
rng = np.random.default_rng(2853)
ROOF, ROOF_EDGE = "#4E5763", "#EDE4D0"
base, edge = hexc(ROOF), hexc(ROOF_EDGE)
n = quant(noise(rng, 6), 3)
img = base + (n[..., None] - 0.5) * base * 0.08
p = noise(rng, 3) > 0.68
img[p] = img[p] * 0.94
rh, sw = 16, 32
for r in range(N // rh):
    y = r * rh
    img[(y - 1) % N:y + 1, :] = base * 0.74
    img[y + rh - 2:y + rh - 1, :] = base * 1.14
    off = (sw // 2) * (r % 2)
    for x in range(off, N + off, sw):
        img[y:y + rh - 1, x % N] = base * 0.74
for _ in range(4):
    x, y = int(rng.integers(16, N - 48)), int(rng.integers(16, N - 48))
    img[y + 5:y + 25, x + 5:x + 33] = base * 0.55  # shadow toward bottom-right
    img[y:y + 20, x:x + 28] = edge
    img[y + 4:y + 9, x + 4:x + 10] = base * 0.5  # two flue openings
    img[y + 4:y + 9, x + 16:x + 22] = base * 0.5
speckle(img, rng, 1500, [base * 0.88, base * 1.1, base * 0.92], 1.1)
save(img, f"{out}/cities/buenosaires/roof.png")
print("ok")
