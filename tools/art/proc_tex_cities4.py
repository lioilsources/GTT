#!/usr/bin/env python3
"""Procedural seamless Seoul, Bangkok, Sydney and Mumbai textures 512² (styles U, W, T, Q from above: flat solid
fills, no gradients, palettes color.city.<city>), like proc_tex_jakarta.py.
  Seoul: clean light asphalt, granite slabs, dark slate giwa roof (round ridge tiles between flat ones)
  Bangkok: concrete road with expansion joints, square pavement tiles with an inner square, glazed scale tiles
  Sydney: asphalt with bluestone pebbles, big sandstone slabs, terracotta tiles of federation houses
  Mumbai: dark wet asphalt, zigzag paver blocks, weathered flat concrete roof with monsoon stains
  python3 proc_tex_cities4.py OUTDIR [city ...]   then python3 surface_detail.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save

out = sys.argv[1]
todo = sys.argv[2:] or ["seoul", "bangkok", "sydney", "mumbai"]
Y, X = np.mgrid[0:N, 0:N]


def asphalt(city, seed, color, wet=None, pebbles=2200, amp=0.06, joints=0):
    rng = np.random.default_rng(seed)
    base = hexc(color)
    n = quant(noise(rng, 8) * 0.5 + noise(rng, 16) * 0.5, 3)
    img = np.where((n > 0.66)[..., None], base * (1 + amp),
                   np.where((n < 0.34)[..., None], base * (1 - amp), base)).astype(np.float32)
    if wet:
        m = quant(noise(rng, 4), 4) > wet
        img[m] = img[m] * 0.86
    speckle(img, rng, pebbles, [base * 1.28, base * 0.8, base * 1.42], 1.1)
    if joints:
        for p in range(0, N, joints):
            img[p:p + 3, :] = base * 0.72
        img[:, 0:3] = base * 0.72
    save(img, f"{out}/cities/{city}/asphalt.png")


def slabs(city, seed, color, rh, bw, tones, joint=0.76, jw=2, spots=700, off_step=2):
    """Slabs bw x rh, every row shifted by bw/off_step, joints wrap at the edges."""
    rng = np.random.default_rng(seed)
    base = hexc(color)
    img = np.zeros((N, N, 3), np.float32)
    for r in range(N // rh):
        off = (bw // off_step) * (r % off_step)
        for c in range(N // bw):
            xs = np.arange(c * bw + off, (c + 1) * bw + off) % N
            img[r * rh:(r + 1) * rh, xs] = base * float(rng.choice(tones))
            for k in range(jw):
                img[r * rh:(r + 1) * rh, (c * bw + off + k) % N] = base * joint
        img[r * rh:r * rh + jw, :] = base * joint
    return rng, base, img, spots


def finish(rng, base, img, spots, path):
    speckle(img, rng, spots, [base * 0.88, base * 1.07, base * 0.8], 1.0)
    save(img, f"{out}/cities/{path}")


if "seoul" in todo:
    asphalt("seoul", 4151, "#7A7D80", pebbles=1800, amp=0.04)
    finish(*slabs("seoul", 4152, "#DAD5CA", 64, 128, [1.0, 1.04, 0.95, 0.98, 0.91]), "seoul/sidewalk.png")
    rng = np.random.default_rng(4153)  # giwa: columns of 32 px, a round ridge tile (12 px, lit left) beside a channel
    base = hexc("#4A4E54")
    img = np.zeros((N, N, 3), np.float32)
    for c in range(N // 32):
        for r in range(N // 32):
            t = float(rng.choice([1.0, 1.06, 0.94]))
            y = slice(r * 32, (r + 1) * 32)
            img[y, c * 32:c * 32 + 20] = base * 0.86 * t
            img[y, c * 32 + 20:c * 32 + 32] = base * 1.16 * t
            img[y, c * 32 + 20:c * 32 + 23] = base * 1.4
            img[y, c * 32:c * 32 + 4] = base * 0.6
            img[r * 32:r * 32 + 2, c * 32:c * 32 + 32] = base * 0.66
    finish(rng, base, img, 900, "seoul/roof.png")

if "bangkok" in todo:
    asphalt("bangkok", 4251, "#5E6062", pebbles=1600, joints=256)
    rng, base, img, sp = slabs("bangkok", 4252, "#DCD2BC", 64, 64, [1.0, 1.04, 0.95, 0.98], off_step=1)
    inner = np.maximum(np.abs(X % 64 - 32.5), np.abs(Y % 64 - 32.5))
    img[(inner > 15) & (inner < 18)] = base * 0.82
    img[(np.abs(X % 64 - 32.5) + np.abs(Y % 64 - 32.5)) < 9] = hexc("#C97A52")
    finish(rng, base, img, sp, "bangkok/sidewalk.png")
    rng = np.random.default_rng(4253)  # glazed scales: rows of 32 px overlap downward, half a tile shifted
    base = hexc("#B85A2E")
    green = hexc("#2F8A4A")
    img = np.zeros((N, N, 3), np.float32)
    for r in range(N // 32, -2, -1):  # bottom rows first, the upper row covers the one below
        for c in range(N // 32):
            cx = c * 32 + (16 if r % 2 else 0) + 16
            dx = (X - cx + N // 2) % N - N // 2
            dy = Y - r * 32
            tile = (np.abs(dx) <= 16) & (dy >= 0) & ((dy <= 30) | (dx ** 2 + (dy - 30) ** 2 <= 256))
            col = green if (r // 2) % 4 == 0 else base
            img[tile] = col * float(rng.choice([1.0, 1.07, 0.93]))
            edge = tile & ((dx ** 2 + (dy - 30) ** 2 > 196) & (dy > 30) | (np.abs(dx) >= 15) & (dy <= 30))
            img[edge] = col * 0.62
    img[:32] = np.where(img[:32].sum(axis=2, keepdims=True) == 0, base, img[:32])
    finish(rng, base, img, 700, "bangkok/roof.png")

if "sydney" in todo:
    asphalt("sydney", 4351, "#555A5E", pebbles=2800)
    rng, base, img, sp = slabs("sydney", 4352, "#DCCFAE", 128, 128, [1.0, 1.05, 0.94, 0.98, 0.9], joint=0.72, jw=3)
    band = np.sin((Y + 10 * np.sin(X * 2 * np.pi / 256)) * 2 * np.pi / 64) > 0.94  # sandstone veins, flat
    img[band] = img[band] * 0.95
    finish(rng, base, img, 1100, "sydney/sidewalk.png")
    rng = np.random.default_rng(4353)  # terracotta Marseille tiles: 32 x 64 px with two ribs
    base = hexc("#B5583A")
    img = np.zeros((N, N, 3), np.float32)
    for r in range(N // 64):
        for c in range(N // 32):
            x = (c * 32 + 16 * (r % 2)) % N
            xs = (x + np.arange(32)) % N
            img[r * 64:(r + 1) * 64, xs] = base * float(rng.choice([1.0, 1.06, 0.94, 0.88]))
            for k, f in ((0, 0.68), (1, 0.68), (10, 1.2), (11, 0.8), (20, 1.2), (21, 0.8)):
                img[r * 64:(r + 1) * 64, (x + k) % N] = base * f
        img[(r + 1) * 64 - 6:(r + 1) * 64] = base * 0.6
        img[r * 64:r * 64 + 2] = base * 1.18
    finish(rng, base, img, 1200, "sydney/roof.png")

if "mumbai" in todo:
    asphalt("mumbai", 4451, "#4A4C4E", wet=0.5, pebbles=2400)
    rng = np.random.default_rng(4452)  # zigzag paver blocks 64 x 32 in two tones
    base = hexc("#CFC6B4")
    zig = np.abs((X % 64) - 32) // 4 * 4
    row = ((Y + zig // 2) % N) // 32
    col = X // 64
    tone = rng.choice([1.0, 1.04, 0.95, 0.9], size=(N // 32, N // 64))
    img = (base[None, None] * tone[row, col][..., None]).astype(np.float32)
    red = (row % 4 == 0)
    img[red] = (hexc("#B98268")[None] * tone[row, col][red][:, None])
    img[((Y + zig // 2) % 32 < 2) | (X % 64 < 2)] = base * 0.7
    moss = noise(rng, 6) > 0.78
    img[moss] = img[moss] * np.array([0.9, 0.97, 0.88], np.float32)
    finish(rng, base, img, 800, "mumbai/sidewalk.png")
    rng = np.random.default_rng(4453)  # flat concrete roof: pours of 256 px, dark rain stains, patches of waterproofing
    base = hexc("#8A8378")
    n = quant(noise(rng, 5) * 0.6 + noise(rng, 14) * 0.4, 4)
    img = (base[None, None] * np.choose(np.clip((n * 4).astype(int), 0, 3), [0.84, 0.95, 1.0, 1.06])[..., None]).astype(np.float32)
    for x0, y0, w, h in ((40, 60, 130, 70), (300, 330, 96, 120), (330, 60, 60, 100)):
        img[y0:y0 + h, x0:x0 + w] = hexc("#6F7F86") * 0.98
        img[y0:y0 + 2, x0:x0 + w] = base * 0.66
    for p in (0, 256):
        img[p:p + 3] = base * 0.66
        img[:, p:p + 3] = base * 0.66
    finish(rng, base, img, 1400, "mumbai/roof.png")
print("ok")
