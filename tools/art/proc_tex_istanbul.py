#!/usr/bin/env python3
"""Procedurální bezešvé textury Istanbul 512² (styl F shora: plné ploché výplně, bez přechodů, paleta
color.city.istanbul): asfalt, šestiúhelníková dlažba chodníku, terakotové prejzy.
  python3 proc_tex_istanbul.py OUTDIR"""
import sys, os, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from proc_tex import N, hexc, noise, speckle, quant, save
out = sys.argv[1]

# asfalt: chladná modrošedá (#4D5560), dva ploché tóny skvrn, ostré kamínky
rng = np.random.default_rng(941)
base, hi, lo = hexc("#4D5560"), hexc("#525A65"), hexc("#49505B")
n = quant(noise(rng, 8) * 0.5 + noise(rng, 16) * 0.5, 3)
img = np.where((n > 0.66)[..., None], hi, np.where((n < 0.34)[..., None], lo, base)).astype(np.float32)
speckle(img, rng, 2200, [hexc("#6E7580"), hexc("#3E444E"), hexc("#7D838C")], 1.1)
save(img, f"{out}/cities/istanbul/asphalt.png")

# chodník: šestiúhelníková dlažba ve slonovinových tónech (#DDD2BC), tmavé spáry; mřížka 8 sloupců × 7 řad
# (posun lichých sloupců o půl řady), Voronoi s periodickou vzdáleností -> bezešvé
rng = np.random.default_rng(942)
cols, rows = 8, 7
dx, dy = N / cols, N / rows
cx = np.array([(i + 0.5) * dx for i in range(cols) for j in range(rows)])
cy = np.array([((j + 0.5) * dy + (dy / 2 if i % 2 else 0)) % N for i in range(cols) for j in range(rows)])
yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
d = np.empty((len(cx), N, N), np.float32)
for k in range(len(cx)):
    ddx = np.abs(xx - cx[k]); ddx = np.minimum(ddx, N - ddx)
    ddy = np.abs(yy - cy[k]); ddy = np.minimum(ddy, N - ddy)
    d[k] = np.sqrt(ddx * ddx + ddy * ddy)
order = np.argsort(d, axis=0)
near, second = np.take_along_axis(d, order[:1], 0)[0], np.take_along_axis(d, order[1:2], 0)[0]
cell = order[0]
tones = [hexc("#DDD2BC"), hexc("#D6CAB2"), hexc("#E3D9C5"), hexc("#D9CDB6")]
pick = rng.integers(len(tones), size=len(cx))
img = np.stack([np.choose(pick[cell], [t[c] for t in tones]) for c in range(3)], axis=-1).astype(np.float32)
img[(second - near) < 3.0] = hexc("#A89B84")
speckle(img, rng, 700, [hexc("#C9BCA2"), hexc("#ECE4D3"), hexc("#8FA9A0")], 1.0)
save(img, f"{out}/cities/istanbul/sidewalk.png")

# střecha: terakotové prejzy (#C96A4A) v řadách, 16 sloupců × 8 řad, kryjící (světlé) a ležaté (tmavé) tašky
# střídavě, tvrdý stín pod každou řadou (světlo zleva nahoře), řady posunuté o půl tašky
rng = np.random.default_rng(943)
base, hi, lo, shade = hexc("#C96A4A"), hexc("#D47B59"), hexc("#B65C3F"), hexc("#8E4530")
img = np.zeros((N, N, 3), np.float32)
tc, tr = 16, 8
tw, th = N // tc, N // tr
for r in range(tr):
    off = (tw // 2) * (r % 2)
    for c in range(tc):
        xs = (np.arange(c * tw, (c + 1) * tw) + off) % N
        y0, y1 = r * th, (r + 1) * th
        img[y0:y1][:, xs] = lo  # ležatá taška
        cap = xs[tw // 6: tw - tw // 6]  # kryjící taška, užší a světlejší, levá polovina osvětlená
        img[y0:y1][:, cap] = base
        img[y0:y1][:, cap[:len(cap) // 2]] = hi
        if rng.random() < 0.12:  # občas tmavší taška
            img[y0:y1][:, cap] = base * 0.9 + shade * 0.1
    img[r * th:r * th + 4, :] = shade
speckle(img, rng, 500, [hexc("#A9533A"), hexc("#DB8A68")], 1.0)
save(img, f"{out}/cities/istanbul/roof.png")
print("ok")
