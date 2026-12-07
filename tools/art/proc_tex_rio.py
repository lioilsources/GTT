#!/usr/bin/env python3
"""Procedurální bezešvé textury Rio 512² (styl G shora: plné ploché výplně, bez přechodů, paleta tropického
plakátu, plans/M10_RIO.md bod 3): teplý asfalt, mozaiková dlažba z bílého vápence s vlastním vlnitým vzorem
(ne kopie skutečné promenády), oranžovo-terakotové prejzy.
  python3 proc_tex_rio.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save
out = sys.argv[1]

# asfalt: teplá šedá (#565452), dva ploché tóny skvrn, světlé kamínky (písek z pláže)
rng = np.random.default_rng(1051)
base, hi, lo = hexc("#565452"), hexc("#5C5A57"), hexc("#504E4C")
n = quant(noise(rng, 8) * 0.5 + noise(rng, 16) * 0.5, 3)
img = np.where((n > 0.66)[..., None], hi, np.where((n < 0.34)[..., None], lo, base)).astype(np.float32)
speckle(img, rng, 2200, [hexc("#7A7670"), hexc("#46443F"), hexc("#B8A98C")], 1.1)
save(img, f"{out}/cities/rio/asphalt.png")

# chodník: drobná kostková mozaika (kamínky ~10 px, periodická Voronoiova mřížka), bílý vápenec a tmavé
# čedičové vlny: vlastní vzor, dvě sinusovky s periodou 512 px (2 vlny na šířku), pás tmavých kamenů
rng = np.random.default_rng(1052)
step = 16  # 32 × 32 kamínků
g = N // step
jx, jy = rng.uniform(-4, 4, (g, g)), rng.uniform(-4, 4, (g, g))
cx = ((np.arange(g)[None, :] + 0.5) * step + jx).ravel() % N
cy = ((np.arange(g)[:, None] + 0.5) * step + jy).ravel() % N
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
near = np.full((N, N), 1e9, np.float32)
second = np.full((N, N), 1e9, np.float32)
cell = np.zeros((N, N), np.int32)
for k in range(len(cx)):
    ddx = np.abs(xx - cx[k]); ddx = np.minimum(ddx, N - ddx)
    ddy = np.abs(yy - cy[k]); ddy = np.minimum(ddy, N - ddy)
    d = np.sqrt(ddx * ddx + ddy * ddy)
    closer = d < near
    second = np.where(closer, near, np.minimum(second, d))
    cell = np.where(closer, k, cell)
    near = np.where(closer, d, near)
# vzor podle středu kamínku: vlna y = A sin(2π·2x/N) + fáze; dvě tmavé vlny na výšku (perioda N/2)
wave = lambda x, y: ((y - 48 * np.sin(2 * np.pi * 2 * x / N)) % (N / 2))
dark_stone = (wave(cx, cy) > 70) & (wave(cx, cy) < 118)
white = [hexc("#F2EEE4"), hexc("#E9E3D5"), hexc("#F7F4EC"), hexc("#E4DCCB")]
black = [hexc("#3A3936"), hexc("#45433F"), hexc("#33322F")]
cols = np.array([black[rng.integers(3)] if dark_stone[k] else white[rng.integers(4)] for k in range(len(cx))])
img = cols[cell].astype(np.float32)
img[(second - near) < 2.2] = hexc("#B9AF9C")  # spáry s pískem
speckle(img, rng, 400, [hexc("#D8CFBD"), hexc("#FFFFFF")], 0.9)
save(img, f"{out}/cities/rio/sidewalk.png")

# střecha: koloniální prejzy, teplá oranžová terakota (#C8673A), 16 sloupců × 8 řad, kryjící (světlé)
# a ležaté (tmavé) tašky, tvrdý stín pod řadou (světlo zleva nahoře), občas vybledlá taška od slunce
rng = np.random.default_rng(1053)
base, hi, lo, shade = hexc("#C8673A"), hexc("#D67C4C"), hexc("#B0562F"), hexc("#874024")
img = np.zeros((N, N, 3), np.float32)
tc, tr = 16, 8
tw, th = N // tc, N // tr
for r in range(tr):
    off = (tw // 2) * (r % 2)
    for c in range(tc):
        xs = (np.arange(c * tw, (c + 1) * tw) + off) % N
        y0, y1 = r * th, (r + 1) * th
        img[y0:y1][:, xs] = lo
        cap = xs[tw // 5: tw - tw // 5]
        img[y0:y1][:, cap] = base
        img[y0:y1][:, cap[:len(cap) // 2]] = hi
        if rng.random() < 0.15:  # vybledlá taška
            img[y0:y1][:, cap] = base * 0.7 + hexc("#E8B48C") * 0.3
    img[r * th:r * th + 5, :] = shade
speckle(img, rng, 450, [hexc("#9E4B2A"), hexc("#E0956A"), hexc("#5E7A4A")], 1.0)
save(img, f"{out}/cities/rio/roof.png")
print("ok")
