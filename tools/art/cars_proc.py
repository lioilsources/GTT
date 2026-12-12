#!/usr/bin/env python3
"""Sprity aut kolmo shora, procedurálně (vektor, bez modelu), styl A. Formát: docs/art-requests.md kap. 3,
specs/art.md „Auta“, siluety podle specs/cars.md „Kreslení“.

  python3 tools/art/cars_proc.py --out assets/cars [id ...]

Na auto: body.png (lak světle šedý se stínováním), paint_mask.png (bílá = lak), wheel.png (jedno kolo
na střed), lights.png (rozsvícená světla). Kreslí se v 8× rozlišení a zmenší se (vyhlazené hrany).
Souřadnice auta: u podél (−1 záď … +1 předek, v násobcích hl), v napříč (−1 … +1, v násobcích hw).
"""
import argparse, math, os
from PIL import Image, ImageDraw, ImageChops

PX_M = 32          # px na metr
SS = 8             # supersampling
AXLE = 0.62        # drive.axle_offset
WHEEL_V = 0.92     # kola na ±0,92 hw

# barvy (nelakované části)
OUT = (27, 27, 31, 255)        # obrys
GLASS = (44, 56, 72, 255)
GLASS_HI = (86, 104, 124, 255)
BUMPER = (58, 60, 66, 255)
HEAD_OFF = (222, 220, 204, 255)
TAIL_OFF = (128, 30, 36, 255)
HEAD_ON = (255, 246, 214, 255)
TAIL_ON = (255, 40, 40, 255)
WELL = (20, 20, 24, 255)
# tóny laku (násobí se barvou laku)
P_TOP, P_MID, P_SIDE, P_DARK = 250, 232, 204, 178

# třída, délka, šířka m, kabina (u_zad, u_před), poloměr rohů (předek, záď) v hw
CARS = {
    "m0_coupe":      dict(cls="coupe", L=4.5, W=1.9, cab=(-0.42, 0.30), r=(0.55, 0.45)),
    "taxi_metro":    dict(cls="taxi", L=5.0, W=1.9, cab=(-0.45, 0.30), r=(0.45, 0.40)),
    "hatch_pip":     dict(cls="hatchback", L=3.9, W=1.75, cab=(-0.70, 0.25), r=(0.60, 0.40)),
    "sedan_harbor":  dict(cls="sedan", L=4.8, W=1.85, cab=(-0.45, 0.25), r=(0.50, 0.42)),
    "sedan_crown":   dict(cls="sedan", L=5.2, W=1.9, cab=(-0.45, 0.25), r=(0.40, 0.35), chrome=True),
    "van_courier":   dict(cls="van", L=5.4, W=2.0, cab=(0.62, 0.85), r=(0.40, 0.20)),
    "mini_pebble":   dict(cls="mini", L=3.0, W=1.6, cab=(-0.55, 0.35), r=(0.75, 0.60)),
    "pickup_hauler": dict(cls="pickup", L=5.4, W=2.0, cab=(0.05, 0.45), r=(0.40, 0.18)),
    "muscle_brute":  dict(cls="muscle", L=4.9, W=1.95, cab=(-0.50, 0.10), r=(0.30, 0.28)),
    "traffic_sedan": dict(cls="sedan", L=4.6, W=1.9, cab=(-0.45, 0.25), r=(0.50, 0.42)),
    "police_patrol": dict(cls="police", L=4.9, W=1.95, cab=(-0.45, 0.25), r=(0.45, 0.40)),
    # --- dávka 2 ---
    "sedan_regent":   dict(cls="sedan", L=5.0, W=1.88, cab=(-0.45, 0.25), r=(0.42, 0.36), chrome=True),
    "hatch_city":     dict(cls="hatchback", L=4.1, W=1.75, cab=(-0.70, 0.25), r=(0.55, 0.42)),
    "hatch_rally":    dict(cls="hatchback", L=4.0, W=1.8, cab=(-0.70, 0.25), r=(0.50, 0.38), rally=True),
    "kombi_fjord":    dict(cls="kombi", L=4.9, W=1.85, cab=(-0.75, 0.25), r=(0.48, 0.30)),
    "kombi_woody":    dict(cls="kombi", L=5.3, W=1.95, cab=(-0.75, 0.25), r=(0.40, 0.26), wood=True, chrome=True),
    "van_box":        dict(cls="van", L=6.6, W=2.2, cab=(0.66, 0.86), r=(0.35, 0.10), box=True),
    "van_wander":     dict(cls="van", L=4.6, W=1.8, cab=(0.62, 0.85), r=(0.60, 0.45), wander=True),
    "mini_bolt":      dict(cls="mini", L=3.4, W=1.7, cab=(-0.55, 0.35), r=(0.65, 0.55)),
    "mini_dot":       dict(cls="mini", L=2.7, W=1.55, cab=(-0.55, 0.35), r=(0.85, 0.75)),
    "coupe_nova":     dict(cls="coupe", L=4.4, W=1.82, cab=(-0.42, 0.30), r=(0.60, 0.50)),
    "coupe_strada":   dict(cls="coupe", L=4.6, W=1.85, cab=(-0.42, 0.30), r=(0.55, 0.45), stripe=(36, 38, 44, 255)),
    "taxi_classic":   dict(cls="taxi", L=5.4, W=2.0, cab=(-0.45, 0.30), r=(0.38, 0.34), chrome=True),
    "pickup_mesa":    dict(cls="pickup", L=5.6, W=2.05, cab=(0.05, 0.45), r=(0.38, 0.16)),
    "off_bloc":       dict(cls="offroad", L=4.8, W=1.98, cab=(-0.60, 0.30), r=(0.14, 0.12)),
    "off_ridge":      dict(cls="offroad", L=4.7, W=1.95, cab=(-0.60, 0.30), r=(0.30, 0.18)),
    "muscle_bulldog": dict(cls="muscle", L=5.1, W=1.98, cab=(-0.50, 0.10), r=(0.28, 0.26), stripe=(238, 238, 232, 255)),
    "muscle_thunder": dict(cls="muscle", L=5.0, W=1.95, cab=(-0.50, 0.10), r=(0.30, 0.28), stripe=(238, 238, 232, 255)),
    "limo_grand":     dict(cls="limo", L=8.2, W=2.05, cab=(-0.55, 0.35), r=(0.40, 0.36), chrome=True),
    "limo_stretch":   dict(cls="limo", L=7.6, W=2.0, cab=(-0.55, 0.35), r=(0.36, 0.32), chrome=True),
    "vet_skyliner":   dict(cls="veteran", L=5.6, W=2.0, cab=(-0.40, 0.15), r=(0.30, 0.30), chrome=True),
    "vet_tourer":     dict(cls="veteran", L=4.6, W=1.75, cab=(-0.40, 0.15), r=(0.22, 0.30)),
    "super_arrow":    dict(cls="supersport", L=4.5, W=1.95, cab=(-0.30, 0.15), r=(0.75, 0.40)),
    "super_lumen":    dict(cls="supersport", L=4.7, W=1.98, cab=(-0.30, 0.15), r=(0.85, 0.50)),
    "super_vento":    dict(cls="supersport", L=4.4, W=1.92, cab=(-0.30, 0.15), r=(0.70, 0.35)),
    "vega_roadster":  dict(cls="supersport", L=4.0, W=1.85, cab=(-0.30, 0.15), r=(0.70, 0.45), open=True),
    "bus_city":       dict(cls="bus", L=12.0, W=2.55, cab=(0.92, 1.0), r=(0.20, 0.16)),
    "spec_grill":     dict(cls="foodtruck", L=7.0, W=2.3, cab=(0.66, 0.86), r=(0.35, 0.12)),
    "spec_trike":     dict(cls="trike", L=3.2, W=1.5, cab=(-0.35, 0.10), r=(0.30, 0.35)),
    "spec_rickshaw":  dict(cls="rickshaw", L=2.6, W=1.2, cab=(-0.90, 0.10), r=(0.25, 0.30)),
    "lidovka":        dict(cls="sedan", L=4.2, W=1.6, cab=(-0.42, 0.22), r=(0.22, 0.20), chrome=True),
    # Moskva, dávka moscow-cars (fiktivní siluety, styl jako ostatní)
    "sedan_sokol":    dict(cls="sedan", L=4.8, W=1.8, cab=(-0.40, 0.24), r=(0.48, 0.42), chrome=True),
    "taxi_sokol":     dict(cls="taxi", L=4.8, W=1.8, cab=(-0.40, 0.24), r=(0.48, 0.42), chrome=True),
    "bus_iskra":      dict(cls="bus", L=11.8, W=2.5, cab=(0.92, 1.0), r=(0.24, 0.18), trolley=True),
    # Istanbul, dávka istanbul-cars (fiktivní siluety): hranatý sedan 70. let, jeho taxi a dolmuš (minibus)
    "sedan_ceylan":   dict(cls="sedan", L=4.2, W=1.65, cab=(-0.44, 0.18), r=(0.16, 0.14), chrome=True, hood=True),
    "taxi_ceylan":    dict(cls="taxi", L=4.2, W=1.65, cab=(-0.44, 0.18), r=(0.16, 0.14), chrome=True, hood=True),
    "van_dolmus":     dict(cls="van", L=6.0, W=2.0, cab=(0.66, 0.86), r=(0.30, 0.12), dolmus=True),
    # --- dávka hongkong-cars ---
    "taxi_hk_red":    dict(cls="taxi", L=4.7, W=1.7, cab=(-0.42, 0.22), r=(0.24, 0.20), chrome=True, hk_taxi=True),
    "van_hk_minibus": dict(cls="van", L=7.0, W=2.1, cab=(0.76, 0.90), r=(0.26, 0.10), hk_minibus=True),
    # Tokio, dávka tokyo-cars (fiktivní siluety): kei auto, taxi se zrcátky na blatnících, kei dodávka, skútr
    "mini_momiji":    dict(cls="mini", L=3.4, W=1.48, cab=(-0.78, 0.40), r=(0.30, 0.18)),
    "taxi_kumo":      dict(cls="taxi", L=4.7, W=1.7, cab=(-0.42, 0.22), r=(0.22, 0.18), chrome=True, fender_mirrors=True),
    "van_kotori":     dict(cls="van", L=3.4, W=1.48, cab=(0.52, 0.80), r=(0.22, 0.10)),
    "micro_suzume":   dict(cls="micro", L=1.75, W=0.68, moped=True),
    # Rio, dávka rio-cars (fiktivní siluety, bez znaků značek): zaoblený „brouk“ s motorem vzadu, kombi
    # lotação s dvoubarevnou střechou a moto-taxi se spolujezdcem
    "mini_tatu":      dict(cls="mini", L=4.05, W=1.55, cab=(-0.42, 0.22), r=(0.85, 0.80), beetle=True),
    "van_jangada":    dict(cls="van", L=4.5, W=1.75, cab=(0.70, 0.90), r=(0.55, 0.30), kombi_bus=True),
    "spec_mototaxi":  dict(cls="micro", L=2.0, W=0.75, moto=True),
    # Osm měst M13–M20, dávka cities8-cars (fiktivní siluety, bez znaků značek). roof = nelakovaná střecha,
    # plain = taxi bez šachovnice, side = barevný pruh po bocích, sign = cedule na střeše v jiné barvě
    # Havana: americký sedan 50. let jako taxi, kabriolet pro turisty, kokotaxi
    "taxi_almendra":  dict(cls="taxi", L=5.3, W=1.95, cab=(-0.46, 0.20), r=(0.34, 0.22), chrome=True, plain=True, fins=True,
                           roof=(244, 240, 226, 255)),
    "coupe_salitre":  dict(cls="sedan", L=5.2, W=1.95, cab=(-0.46, 0.20), r=(0.34, 0.22), chrome=True, fins=True, cabrio=True),
    "spec_coco":      dict(cls="rickshaw", L=2.3, W=1.3, cab=(-0.90, 0.10), r=(0.25, 0.30), coco=True),
    # Paříž: malé auto s plátěnou střechou, skútr
    "mini_canette":   dict(cls="mini", L=3.8, W=1.5, cab=(-0.72, 0.30), r=(0.70, 0.55), canvas=True),
    "micro_moineau":  dict(cls="micro", L=1.8, W=0.7, scooter=True),
    # Londýn: oblý černý taxík, červený patrový autobus
    "taxi_wexcombe":  dict(cls="taxi", L=4.6, W=1.75, cab=(-0.62, 0.22), r=(0.62, 0.55), chrome=True, plain=True, cabbie=True,
                           sign=(246, 160, 48, 255)),
    "bus_marchmont":  dict(cls="bus", L=10.5, W=2.5, cab=(0.94, 1.0), r=(0.30, 0.34), decker=-1, deck_roof=(238, 234, 222, 255)),
    # Berlín: slonovinové taxi, plastový kompakt, žlutý patrový autobus
    "taxi_panke":     dict(cls="taxi", L=4.8, W=1.8, cab=(-0.42, 0.22), r=(0.26, 0.24), chrome=True, plain=True, hood=True),
    "mini_fips":      dict(cls="mini", L=3.55, W=1.5, cab=(-0.50, 0.26), r=(0.36, 0.30), fips=True, roof=(238, 234, 220, 255)),
    "bus_mueggel":    dict(cls="bus", L=12.0, W=2.55, cab=(0.94, 1.0), r=(0.20, 0.14), decker=1),
    # Řím: malý hatchback s plátěným okénkem ve střeše, skútr pro dva, bílé taxi
    "hatch_briciola": dict(cls="hatchback", L=3.0, W=1.35, cab=(-0.66, 0.30), r=(0.66, 0.60), sunroof=True),
    "micro_ronzio":   dict(cls="micro", L=1.8, W=0.72, scooter=True, tandem=True),
    "taxi_tevere":    dict(cls="taxi", L=4.5, W=1.75, cab=(-0.48, 0.26), r=(0.50, 0.40), plain=True),
    # Teherán: hranatý sedan 70. let, jeho žluté taxi se zeleným pruhem a střechou, sdílené kombi
    "sedan_alborz":   dict(cls="sedan", L=4.3, W=1.6, cab=(-0.44, 0.20), r=(0.20, 0.18), chrome=True, hood=True),
    "taxi_alborz":    dict(cls="taxi", L=4.3, W=1.6, cab=(-0.44, 0.20), r=(0.20, 0.18), chrome=True, hood=True, plain=True,
                           roof=(64, 140, 84, 255), side=(64, 140, 84, 255)),
    "kombi_chenar":   dict(cls="kombi", L=4.5, W=1.68, cab=(-0.80, 0.22), r=(0.24, 0.16), chrome=True, hood=True,
                           side=(244, 242, 234, 255)),
    # Jakarta: modré taxi, tříkolka s plátěnou střechou, minibus
    "taxi_nusa":      dict(cls="taxi", L=4.4, W=1.7, cab=(-0.46, 0.26), r=(0.46, 0.38), plain=True, side=(244, 246, 248, 255)),
    "spec_tokek":     dict(cls="rickshaw", L=2.65, W=1.3, cab=(-0.90, 0.10), r=(0.25, 0.30), bajaj=True),
    "van_melati":     dict(cls="van", L=3.9, W=1.6, cab=(0.66, 0.88), r=(0.40, 0.18), angkot=True),
    # Buenos Aires: černožluté taxi, malovaný colectivo, rodinný sedan 70. let
    "taxi_ceibo":     dict(cls="taxi", L=4.5, W=1.7, cab=(-0.44, 0.22), r=(0.28, 0.24), chrome=True, hood=True, plain=True,
                           roof=(246, 200, 40, 255)),
    "van_jacaranda":  dict(cls="van", L=7.2, W=2.2, cab=(0.80, 0.93), r=(0.40, 0.24), colectivo=True, chrome=True),
    "sedan_ombu":     dict(cls="sedan", L=4.75, W=1.8, cab=(-0.44, 0.18), r=(0.22, 0.20), chrome=True, hood=True,
                           roof=(52, 44, 42, 255)),
    "kolo":           dict(cls="micro", L=1.8, W=0.6),
    "micro_cruiser":  dict(cls="micro", L=1.8, W=0.6, cruiser=True),
    "kolobezka":      dict(cls="micro", L=1.2, W=0.55),
    "micro_scoot":    dict(cls="micro", L=1.15, W=0.55),
}
BATCH1 = ["m0_coupe", "taxi_metro", "hatch_pip", "sedan_harbor", "sedan_crown", "van_courier", "mini_pebble",
          "pickup_hauler", "muscle_brute", "traffic_sedan", "police_patrol"]


def wheel_size(L, W):
    """délka × šířka kola v m (docs/art-requests.md kap. 3)."""
    return min(0.36 * L / 2, W / 2), 0.32 * W / 2


class Car:
    def __init__(self, L, W):
        self.L, self.W = L, W
        self.cw = math.ceil(round(W * PX_M * 1.1, 3))
        self.ch = math.ceil(round(L * PX_M * 1.1, 3))
        S = SS
        self.size = (self.cw * S, self.ch * S)
        self.cx, self.cy = self.size[0] / 2, self.size[1] / 2
        self.hl, self.hw = L / 2 * PX_M * S, W / 2 * PX_M * S
        self.body = Image.new("RGBA", self.size, (0, 0, 0, 0))
        self.mask = Image.new("L", self.size, 0)
        self.lights = Image.new("RGBA", self.size, (0, 0, 0, 0))
        self.db, self.dm, self.dl = ImageDraw.Draw(self.body), ImageDraw.Draw(self.mask), ImageDraw.Draw(self.lights)

    def p(self, u, v):
        return (self.cx + v * self.hw, self.cy - u * self.hl)

    def box(self, u0, u1, v0, v1):
        (x0, y0), (x1, y1) = self.p(max(u0, u1), min(v0, v1)), self.p(min(u0, u1), max(v0, v1))
        return [x0, y0, x1, y1]

    def fill(self, shape, col, paint, **kw):
        """shape = ('rect', box, radius_px) | ('poly', [pts]) | ('ellipse', box). paint = tón laku (0–255) nebo None."""
        c = (paint, paint, paint, 255) if paint is not None else col
        m = 255 if paint is not None else 0
        for d, val in ((self.db, c), (self.dm, m)):
            if shape[0] == "rect":
                d.rounded_rectangle(shape[1], radius=shape[2], fill=val)
            elif shape[0] == "poly":
                d.polygon(shape[1], fill=val)
            else:
                d.ellipse(shape[1], fill=val)

    def rect(self, u0, u1, v0, v1, col=None, paint=None, rad=0.0):
        """rad v násobcích hw."""
        self.fill(("rect", self.box(u0, u1, v0, v1), rad * self.hw), col, paint)

    def poly(self, pts, col=None, paint=None):
        self.fill(("poly", [self.p(u, v) for u, v in pts]), col, paint)

    def light(self, u0, u1, v0, v1, on, rad=0.08):
        self.dl.rounded_rectangle(self.box(u0, u1, v0, v1), radius=rad * self.hw, fill=on)


def silhouette(c, rf, rr, half_w=1.0, taper=0.0):
    """Obrys karoserie: obdélník s jinými poloměry rohů vpředu a vzadu, volitelně zúžený předek."""
    pts = []
    def arc(cu, cv, r_u, r_v, a0, a1, n=14):
        for i in range(n + 1):
            a = math.radians(a0 + (a1 - a0) * i / n)
            pts.append((cu + r_u * math.sin(a), cv + r_v * math.cos(a)))
    hw_f = half_w - taper
    ru_f, rv_f = rf * c.hw / c.hl, rf
    ru_r, rv_r = rr * c.hw / c.hl, rr
    # předek: levý → pravý, záď: pravý → levý (v = +1 vlevo)
    arc(1 - ru_f, hw_f - rv_f, ru_f, rv_f, 0, 90)        # předek vlevo
    arc(1 - ru_f, -hw_f + rv_f, ru_f, rv_f, 90, 180)     # předek vpravo
    arc(-1 + ru_r, -half_w + rv_r, ru_r, rv_r, 180, 270)  # záď vpravo
    arc(-1 + ru_r, half_w - rv_r, ru_r, rv_r, 270, 360)  # záď vlevo
    return pts


def wheels(c, cls):
    wl, ww = wheel_size(c.L, c.W)
    if cls in ("trike", "rickshaw"):
        # jedno přední kolo uprostřed na +0,75 hl, vzadu dvě
        return [(0.75, 0.0)] + [(-AXLE, s * WHEEL_V) for s in (1, -1)], wl * PX_M * SS, ww * PX_M * SS
    if cls == "bus":
        us = (0.60, -0.70)
    else:
        us = (AXLE, -AXLE)
    return [(u, s * WHEEL_V) for u in us for s in (1, -1)], wl * PX_M * SS, ww * PX_M * SS


def sil_shapes(c, cls, rf, rr, inset_v=0.0):
    """Polygony siluety v (u, v); inset_v > 0 = vnitřní obrys (o tolik hw menší)."""
    k = inset_v * c.hw / c.hl
    if cls == "veteran":
        hw_ = 0.80
        p = silhouette(c, max(rf - inset_v, 0.05), max(rr - inset_v, 0.05), half_w=hw_ - inset_v)
        return [[(u * (1 - k), v) for u, v in p]]
    if cls == "trike":
        # záď v plné šířce do +0,30 hl, příď zúžená na ±0,45 hw do +0,52 hl (kolo je před ní)
        rear = rounded_poly(c, -1 + k, 0.36 - k, 1 - inset_v, max(rr - inset_v, 0.05), max(0.5 - inset_v, 0.05))
        nose = rounded_poly(c, 0.20, 0.52 - k, 0.45 - inset_v, 0.10, max(0.30 - inset_v, 0.05))
        return [rear, nose]
    if cls == "rickshaw" and c.shell:
        # uzavřená tříkolka (kokotaxi, bajaj): karoserie i přes přední kolo, vpředu zaoblená
        rr_, rf_ = c.shell
        return [rounded_poly(c, -1 + k, 1 - k, 1 - inset_v, max(rr_ - inset_v, 0.05), max(rf_ - inset_v, 0.05))]
    if cls == "rickshaw":
        rear = rounded_poly(c, -1 + k, 0.16 - k, 1 - inset_v, max(rr - inset_v, 0.05), max(0.25 - inset_v, 0.05))
        beam = rounded_poly(c, 0.05, 0.58 - k, 0.16 - inset_v, 0.06, 0.06)
        return [rear, beam]
    p = silhouette(c, max(rf - inset_v, 0.05), max(rr - inset_v, 0.05), half_w=1 - inset_v)
    return [[(u * (1 - k), v) for u, v in p]]


def rounded_poly(c, u0, u1, half, rr, rf):
    """Obdélník u0…u1 × ±half s poloměry rohů rr (záď) a rf (předek) v hw."""
    pts = []
    def arc(cu, cv, r_u, r_v, a0, a1, n=12):
        for i in range(n + 1):
            a = math.radians(a0 + (a1 - a0) * i / n)
            pts.append((cu + r_u * math.sin(a), cv + r_v * math.cos(a)))
    rf, rr = min(rf, half), min(rr, half)
    ruf, rur = rf * c.hw / c.hl, rr * c.hw / c.hl
    arc(u1 - ruf, half - rf, ruf, rf, 0, 90)
    arc(u1 - ruf, -half + rf, ruf, rf, 90, 180)
    arc(u0 + rur, -half + rr, rur, rr, 180, 270)
    arc(u0 + rur, half - rr, rur, rr, 270, 360)
    return pts


def draw_car(cid, spec):
    c = Car(spec["L"], spec["W"])
    cls = spec["cls"]
    if cls == "micro":
        return draw_micro(c, spec)
    # uzavřená tříkolka: poloměry rohů (záď, předek) v hw; přední kolo je pod karoserií
    c.shell = (0.98, 0.80) if spec.get("coco") else (0.22, 0.72) if spec.get("bajaj") else None
    rf, rr = spec["r"]
    police = cls == "police"
    S = SS

    # 1) silueta (alfa), obrys a základní lak
    sil = Image.new("L", c.size, 0)
    for pts in sil_shapes(c, cls, rf, rr):
        ImageDraw.Draw(sil).polygon([c.p(u, v) for u, v in pts], fill=255)
        c.poly(pts, col=OUT)
    inset = 1.6 * S / c.hw  # obrys ~1,6 px
    base = P_MID
    for pts in sil_shapes(c, cls, rf, rr, inset):
        c.poly(pts, paint=base)
    # boční pás tmavší, středový pruh světlejší (dva až tři tóny)
    side = 0.80 if cls == "veteran" else 1.0
    if cls == "rickshaw":
        pass
    elif cls == "trike":
        c.rect(-0.97, 0.30, 0.74, 0.92, paint=P_SIDE)
        c.rect(-0.97, 0.30, -0.92, -0.74, paint=P_SIDE)
    else:
        c.rect(-0.97, 0.97, 0.74 * side, 0.92 * side, paint=P_SIDE)
        c.rect(-0.97, 0.97, -0.92 * side, -0.74 * side, paint=P_SIDE)

    cab0, cab1 = spec["cab"]
    if police:
        # fiktivní hlídka: tmavá kapota a víko, bílá kabina a boky, bez masky laku
        NAVY, NAVY_S, WHITE, WHITE_S = (30, 40, 64, 255), (22, 30, 50, 255), (244, 244, 240, 255), (214, 216, 216, 255)
        c.rect(cab1 + 0.02, 0.98, -0.97, 0.97, col=NAVY)
        c.rect(-0.98, cab0 - 0.02, -0.97, 0.97, col=NAVY)
        c.rect(cab0 - 0.02, cab1 + 0.02, -0.97, 0.97, col=WHITE)
        for s in (1, -1):
            c.rect(cab0 - 0.02, cab1 + 0.02, s * 0.76, s * 0.94, col=WHITE_S)
            c.rect(cab1 + 0.02, 0.97, s * 0.76, s * 0.94, col=NAVY_S)
            c.rect(-0.97, cab0 - 0.02, s * 0.76, s * 0.94, col=NAVY_S)

    # 2) kabina / sklo podle třídy
    def cabin(u0, u1, half=0.80, roof_half=0.64, ws=0.20, rw=0.13, roof_paint=P_TOP, roof_col=None):
        c.poly([(u1, half - 0.12), (u1, -half + 0.12), (u1 - ws, -half), (u0 + rw, -half),
                (u0, -half + 0.10), (u0, half - 0.10), (u0 + rw, half), (u1 - ws, half)], col=GLASS)
        # odlesk na předním skle
        c.poly([(u1 - 0.02, 0.30), (u1 - 0.02, 0.10), (u1 - ws + 0.04, -0.05), (u1 - ws + 0.04, 0.18)], col=GLASS_HI)
        c.rect(u0 + rw, u1 - ws, -roof_half, roof_half, col=roof_col, paint=None if roof_col else roof_paint, rad=0.10)

    roof_col = (244, 244, 240, 255) if police else (196, 200, 206, 255) if spec.get("hk_taxi") else spec.get("roof")
    if spec.get("cabrio"):
        cabrio(c, cab0, cab1)
    elif cls in ("coupe", "sedan", "taxi", "muscle", "police"):
        cabin(cab0, cab1, roof_col=roof_col, ws=0.20 if cls != "muscle" else 0.16)
    elif cls == "hatchback":
        cabin(cab0, cab1, rw=0.08, ws=0.20)
    elif cls == "mini":
        cabin(cab0, cab1, half=0.82, roof_half=0.66, rw=0.10, ws=0.20, roof_col=roof_col)
    elif cls == "pickup":
        cabin(cab0, cab1, rw=0.07, ws=0.14)
    elif cls in ("van", "foodtruck"):
        # jen přední sklo, za ním nákladová střecha (lak + žebra)
        c.poly([(cab1, 0.72), (cab1, -0.72), (cab0, -0.84), (cab0, 0.84)], col=GLASS)
        c.poly([(cab1 - 0.02, 0.30), (cab1 - 0.02, 0.12), (cab0 + 0.03, -0.02), (cab0 + 0.03, 0.18)], col=GLASS_HI)
        if spec.get("box") or cls == "foodtruck":
            # skříň oddělená od kabiny tmavou spárou, střecha skříně bez žeber
            c.rect(cab0 - 0.10, cab0 - 0.07, -0.97, 0.97, col=OUT)
            c.rect(-0.96, cab0 - 0.12, -0.90, 0.90, paint=P_TOP, rad=0.03)
            c.rect(cab0 - 0.07, cab0 - 0.005, -0.80, 0.80, paint=P_SIDE, rad=0.04)
            u = -0.90
            while u < cab0 - 0.16:
                c.rect(u, u + 0.012, -0.86, 0.86, paint=P_SIDE)
                u += 0.10
        elif spec.get("dolmus"):
            # dolmuš: hladká vysoká střecha v laku, boční okna podél okrajů, střešní větrák, cedule bez nápisu
            c.rect(-0.96, cab0 - 0.02, -0.76, 0.76, paint=P_TOP, rad=0.06)
            for s_ in (1, -1):
                c.rect(-0.86, cab0 - 0.08, s_ * 0.76, s_ * 0.90, col=GLASS)
                for u in (-0.52, -0.18, 0.16):
                    c.rect(u, u + 0.03, s_ * 0.76, s_ * 0.90, paint=P_SIDE)
            c.rect(-0.62, -0.42, -0.30, 0.30, paint=P_SIDE, rad=0.10)
            c.rect(-0.58, -0.46, -0.24, 0.24, col=(70, 72, 80, 255), rad=0.08)
            c.rect(cab0 - 0.16, cab0 - 0.04, -0.46, 0.46, col=OUT, rad=0.10)
            c.rect(cab0 - 0.145, cab0 - 0.055, -0.42, 0.42, col=(246, 244, 236, 255), rad=0.08)
            # posuvné dveře na pravém boku (v > 0): spára, kolejnice a madlo, nelakované
            c.rect(0.12, 0.42, 0.93, 0.98, col=OUT)
            c.rect(0.14, 0.40, 0.945, 0.965, col=(70, 72, 80, 255))
            c.rect(-0.30, 0.12, 0.955, 0.97, col=(52, 54, 60, 255))
        elif spec.get("kombi_bus"):
            # kombi lotação: světlá střecha (nelakovaná, druhá barva) až k zádi, okna podél boků, malé
            # světlíky, odvětrání motoru na zádi; posuvné dveře na pravém boku
            c.rect(-0.92, cab0 - 0.02, -0.62, 0.62, col=OUT, rad=0.20)
            c.rect(-0.90, cab0 - 0.04, -0.58, 0.58, col=(244, 242, 234, 255), rad=0.18)
            for s_ in (1, -1):
                c.rect(-0.78, cab0 - 0.08, s_ * 0.63, s_ * 0.78, col=GLASS)
                for u in (-0.45, -0.05, 0.30):
                    c.rect(u, u + 0.035, s_ * 0.63, s_ * 0.78, col=(244, 242, 234, 255))
            for u in (-0.40, 0.05):
                c.rect(u, u + 0.18, -0.26, 0.26, col=(206, 210, 214, 255), rad=0.10)
            for k_ in range(4):
                uu = -0.985 + k_ * 0.018
                c.rect(uu, uu + 0.008, -0.50, 0.50, col=OUT)
            c.rect(-0.10, 0.36, 0.93, 0.98, col=OUT)
            c.rect(-0.08, 0.34, 0.945, 0.965, col=(70, 72, 80, 255))
        elif spec.get("hk_minibus"):
            # hongkongský minibus: krémová střecha (nelakovaná), zelený lak v pásu po obvodu, boční okna,
            # dva střešní poklopy, tmavá cedule nad čelním sklem bez nápisu, dveře na levém boku
            # (v < 0, chodník při jízdě vlevo)
            CREAM = (238, 230, 206, 255)
            c.rect(-0.94, cab0 - 0.04, -0.68, 0.68, col=CREAM, rad=0.05)
            for s_ in (1, -1):
                c.rect(-0.88, cab0 - 0.06, s_ * 0.80, s_ * 0.90, col=GLASS)
                for u in (-0.60, -0.30, 0.00, 0.30):
                    c.rect(u, u + 0.025, s_ * 0.80, s_ * 0.90, paint=P_SIDE)
            for u in (-0.55, 0.05):
                c.rect(u, u + 0.16, -0.30, 0.30, col=(206, 198, 176, 255), rad=0.08)
                c.rect(u + 0.02, u + 0.14, -0.26, 0.26, col=(120, 124, 132, 255), rad=0.06)
            c.rect(cab0 - 0.10, cab0 - 0.02, -0.56, 0.56, col=OUT, rad=0.10)
            c.rect(cab0 - 0.09, cab0 - 0.03, -0.52, 0.52, col=(48, 40, 32, 255), rad=0.08)
            c.rect(cab0 - 0.075, cab0 - 0.045, -0.46, 0.46, col=(232, 160, 48, 255), rad=0.06)
            c.rect(0.42, 0.66, -0.98, -0.93, col=OUT)
            c.rect(0.44, 0.64, -0.965, -0.945, col=(70, 72, 80, 255))
        elif spec.get("angkot"):
            angkot(c, cab0)
        elif spec.get("colectivo"):
            colectivo(c, cab0)
        elif spec.get("wander"):
            # obytná dodávka: zaoblená střecha, světlíky
            c.rect(-0.94, 0.56, -0.84, 0.84, paint=P_TOP, rad=0.30)
            for u in (-0.55, -0.10, 0.30):
                c.rect(u, u + 0.16, -0.40, 0.40, col=GLASS, rad=0.08)
            c.rect(-0.92, -0.70, -0.70, 0.70, paint=P_SIDE, rad=0.10)
        else:
            c.rect(-0.96, 0.55, -0.84, 0.84, paint=P_TOP, rad=0.06)
            u = -0.86
            while u < 0.50:
                c.rect(u, u + 0.025, -0.80, 0.80, paint=P_SIDE)
                u += 0.12
    elif cls == "kombi":
        cabin(cab0, cab1, rw=0.05, ws=0.20)
        for s in (1, -1):
            c.rect(-0.70, 0.20, s * 0.67, s * 0.73, col=(42, 44, 51, 255))
    elif cls == "offroad":
        cabin(cab0, cab1, half=0.84, roof_half=0.70, rw=0.06, ws=0.14)
        # žebra na střeše
        for u in (-0.40, -0.20, 0.00):
            c.rect(u, u + 0.03, -0.62, 0.62, paint=P_SIDE)
    elif cls == "limo":
        cabin(cab0, cab1, rw=0.08, ws=0.12)
        for u in (-0.25, 0.05):
            c.rect(u - 0.02, u + 0.02, -0.80, 0.80, col=(14, 15, 18, 255))
        c.rect(cab0 + 0.08, cab1 - 0.12, -0.64, 0.64, paint=P_TOP, rad=0.06)
    elif cls == "veteran":
        cabin(cab0, cab1, half=0.66, roof_half=0.52, rw=0.08, ws=0.12)
        # kapota s podélnou spárou
        c.rect(cab1 + 0.04, 0.95, -0.015, 0.015, paint=P_SIDE)
    elif cls == "supersport":
        if spec.get("open"):
            # roadster bez střechy: čelní sklo, dvě sedadla, ochranné oblouky
            c.poly([(cab1 + 0.06, 0.58), (cab1 + 0.06, -0.58), (cab1 - 0.02, -0.70), (cab1 - 0.02, 0.70)], col=GLASS)
            c.rect(cab0, cab1 - 0.02, -0.66, 0.66, col=(40, 34, 32, 255), rad=0.12)
            for s in (1, -1):
                c.rect(cab0 + 0.06, cab1 - 0.08, s * 0.08, s * 0.56, col=(92, 52, 40, 255), rad=0.10)
                c.rect(cab0 - 0.10, cab0 - 0.02, s * 0.14, s * 0.50, paint=P_SIDE, rad=0.20)
        else:
            cabin(cab0, cab1, half=0.70, roof_half=0.50, rw=0.08, ws=0.14)
        # nasávání po stranách za kabinou
        for s in (1, -1):
            c.rect(cab0 - 0.22, cab0 - 0.04, s * 0.70, s * 0.84, col=(36, 36, 42, 255), rad=0.10)
    elif cls == "bus" and spec.get("decker"):
        decker_bus(c, spec["decker"], spec.get("deck_roof"))
    elif cls == "bus":
        c.rect(-0.97, 0.90, -0.90, 0.90, paint=P_TOP, rad=0.04)
        c.rect(0.91, 0.99, -0.86, 0.86, col=GLASS, rad=0.06)
        for a, b in ((-0.30, -0.10), (0.20, 0.40)):
            c.rect(a, b, -0.40, 0.40, col=OUT, rad=0.06)
            c.rect(a + 0.01, b - 0.01, -0.37, 0.37, col=(201, 205, 211, 255), rad=0.05)
            for k in range(1, 4):
                uu = a + (b - a) * k / 4
                c.rect(uu - 0.003, uu + 0.003, -0.32, 0.32, col=(160, 166, 174, 255))
        for u in (-0.75, 0.62):
            c.rect(u, u + 0.06, -0.20, 0.20, col=(96, 100, 108, 255), rad=0.04)
    elif cls == "trike":
        cabin(cab0, cab1, rw=0.10, ws=0.14)
        # řídítka a světlo na přídi
        c.rect(0.40, 0.44, -0.40, 0.40, col=(40, 40, 46, 255), rad=0.02)
    elif cls == "rickshaw" and c.shell:
        (coco if spec.get("coco") else bajaj)(c)
    elif cls == "rickshaw":
        # plachta v laku přes celou šířku, žebra; vpředu nosník a jezdec
        c.rect(-0.90, 0.10, -0.96, 0.96, col=OUT, rad=0.20)
        c.rect(-0.88, 0.08, -0.92, 0.92, paint=P_TOP, rad=0.18)
        for u in (-0.62, -0.34, -0.06):
            c.rect(u, u + 0.03, -0.92, 0.92, paint=P_SIDE)
        c.rect(-0.98, -0.92, -0.80, 0.80, col=BUMPER, rad=0.10)

    # 3) detaily třídy
    if cls == "coupe":
        for s in (1, -1):
            for a, b in ((cab1 + 0.02, 0.96), (-0.96, cab0 - 0.02)):
                c.rect(a, b, s * 0.06, s * 0.20, col=spec.get("stripe", (240, 240, 234, 255)))
    if cls == "muscle":
        for s in (1, -1):
            c.rect(-0.97, 0.97, s * 0.14, s * 0.30, col=spec.get("stripe", (30, 30, 35, 255)))
        # nasávání na kapotě
        c.rect(0.38, 0.62, -0.10, 0.10, col=(40, 40, 46, 255), rad=0.04)
    if cls == "taxi":
        # šachovnicový pruh po bocích mezi koly (hongkongské taxi bez něj), cedule bez nápisu na střeše
        n, u0, u1 = 8, -0.40, 0.36
        for s in ((1, -1) if not (spec.get("hk_taxi") or spec.get("plain")) else ()):
            for i in range(n):
                a = u0 + (u1 - u0) * i / n
                b = u0 + (u1 - u0) * (i + 1) / n
                for j, (v0, v1) in enumerate(((0.80, 0.87), (0.87, 0.94))):
                    col = (27, 27, 31, 255) if (i + j) % 2 == 0 else (246, 246, 240, 255)
                    c.rect(a, b, s * v0, s * v1, col=col)
        # (místní taxi osmi měst ji mají uprostřed střechy, aby nezasahovala do skla)
        m = (cab0 + 0.13 + cab1 - 0.20) / 2 + 0.05 if spec.get("plain") else 0.0
        c.rect(m - 0.15, m + 0.05, -0.37, 0.37, col=OUT, rad=0.10)
        c.rect(m - 0.13, m + 0.03, -0.33, 0.33, col=(255, 246, 208, 255), rad=0.08)
        c.rect(m - 0.05, m + 0.02, -0.30, 0.30, col=spec.get("sign", (250, 214, 92, 255)), rad=0.05)
    if cls == "pickup":
        # korba s lemem v laku, tmavé dno se žebry
        c.rect(-0.96, -0.02, -0.90, 0.90, paint=P_SIDE, rad=0.08)
        c.rect(-0.92, -0.06, -0.78, 0.78, col=(47, 58, 40, 255))
        for k in range(5):
            u = -0.86 + k * 0.17
            c.rect(u, u + 0.03, -0.74, 0.74, col=(36, 44, 30, 255))
    if cls == "police":
        # prázdné pouzdro majáku napříč (±0,6 hw, hloubka 0,12 hl, střed střechy)
        mid = (cab0 + 0.13 + cab1 - 0.20) / 2
        c.rect(mid - 0.06, mid + 0.06, -0.60, 0.60, col=OUT, rad=0.04)
        c.rect(mid - 0.045, mid + 0.045, -0.56, 0.56, col=(70, 72, 80, 255), rad=0.03)
    if spec.get("rally"):
        # bílý pruh mimo osu přes celé auto, světla na kapotě
        c.rect(-0.96, 0.96, -0.36, -0.20, col=(240, 240, 234, 255))
        for s in (1, -1):
            c.rect(0.74, 0.82, s * 0.30, s * 0.58, col=HEAD_OFF, rad=0.30)
    if spec.get("trolley"):
        # trolejbus: dva sběrače ve směru jízdy (nelakované, tmavé) uvnitř obrysu, základna před zadním světlíkem
        c.rect(0.02, 0.14, -0.40, 0.40, col=(52, 54, 60, 255), rad=0.04)
        for s in (1, -1):
            c.rect(-0.90, 0.10, s * 0.27, s * 0.33, col=(30, 30, 34, 255))
            c.rect(-0.94, -0.88, s * 0.24, s * 0.36, col=(78, 80, 88, 255), rad=0.02)
        # dveře na pravém boku (v > 0)
        for u in (0.66, 0.06, -0.54):
            c.rect(u, u + 0.15, 0.91, 0.98, col=OUT)
            c.rect(u + 0.07, u + 0.08, 0.91, 0.98, col=(70, 72, 80, 255))
    if spec.get("wood"):
        # dřevěné boční panely (ne lak)
        for s in (1, -1):
            c.rect(-0.95, 0.30, s * 0.80, s * 0.97, col=(148, 98, 56, 255))
            c.rect(-0.93, 0.28, s * 0.82, s * 0.95, col=(176, 122, 72, 255))
            for u in (-0.60, -0.20, 0.10):
                c.rect(u, u + 0.02, s * 0.82, s * 0.95, col=(120, 78, 44, 255))
    if cls == "offroad":
        # rezerva na zádi uvnitř obrysu
        r_u = 0.45 * c.hw / c.hl
        uc = -1.0 + r_u + 0.02
        c.fill(("ellipse", [c.p(uc + r_u, -0.45)[0], c.p(uc + r_u, 0)[1], c.p(uc - r_u, 0.45)[0], c.p(uc - r_u, 0)[1]]), (34, 36, 42, 255), None)
        rr_ = 0.24
        r2 = rr_ * c.hw / c.hl
        c.fill(("ellipse", [c.p(uc, -rr_)[0], c.p(uc + r2, 0)[1], c.p(uc, rr_)[0], c.p(uc - r2, 0)[1]]), (190, 192, 198, 255), None)
    if cls == "veteran":
        # blatníky jen na vnitřní straně kol a před a za nimi (kolo zvenku zůstává vidět)
        wl, _ = wheel_size(c.L, c.W)
        h = wl / (c.L / 2) / 2
        for u in (AXLE, -AXLE):
            for s in (1, -1):
                c.rect(u - h - 0.06, u + h + 0.06, s * 0.70, s * 0.80, col=(20, 20, 26, 255), rad=0.30)
                for e in (u + h + 0.03, u - h - 0.06):
                    c.rect(e, e + 0.03, s * 0.70, s * 0.98, col=(20, 20, 26, 255), rad=0.4)
        # chromové nárazníky přes celou šířku
        c.rect(0.975, 1.0, -0.96, 0.96, col=(200, 204, 210, 255), rad=0.2)
        c.rect(-1.0, -0.975, -0.96, 0.96, col=(200, 204, 210, 255), rad=0.2)
    if cls == "supersport":
        # spoiler −1,00 … −0,90 hl × ±0,95 hw
        c.rect(-1.0, -0.90, -0.95, 0.95, col=(27, 27, 31, 255), rad=0.06)
    if cls == "foodtruck":
        # markýza na pravém boku (posunutá mimo kola), střídavé pruhy po 0,15 hl
        u = -0.42
        i = 0
        while u < 0.40:
            col = (244, 240, 230, 255) if i % 2 == 0 else (210, 58, 46, 255)
            c.rect(u, min(u + 0.15, 0.40), 0.78, 0.98, col=col)
            u += 0.15
            i += 1
        # komín grilu a ventilace na střeše
        c.fill(("ellipse", c.box(-0.55, -0.45, -0.40, -0.10)), (60, 62, 68, 255), None)
        c.rect(-0.20, -0.05, -0.50, -0.20, col=(150, 154, 162, 255), rad=0.1)
    if spec.get("hood"):
        # hranatá kapota a víko kufru: dvě podélné prolisy (tmavší tón laku)
        for s_ in (1, -1):
            c.rect(cab1 + 0.04, 0.92, s_ * 0.36, s_ * 0.40, paint=P_SIDE)
            c.rect(-0.92, cab0 - 0.04, s_ * 0.40, s_ * 0.44, paint=P_SIDE)
    if spec.get("fender_mirrors"):
        # zrcátka na předních blatnících (tmavá, nelakovaná)
        for s_ in (1, -1):
            c.rect(0.76, 0.84, s_ * 0.58, s_ * 0.74, col=OUT, rad=0.3)
            c.rect(0.775, 0.825, s_ * 0.61, s_ * 0.71, col=(110, 114, 122, 255), rad=0.3)
    if spec.get("beetle"):
        # „brouk“: středový prolis kapoty vpředu, mřížka chlazení motoru na víku vzadu, nášlapné lišty
        # mezi koly (tmavé, nelakované), oblé blatníky = velké poloměry rohů siluety
        c.rect(cab1 + 0.06, 0.90, -0.03, 0.03, paint=P_SIDE)
        c.rect(-0.90, cab0 - 0.06, -0.46, 0.46, paint=P_SIDE, rad=0.20)
        for u in (-0.84, -0.78, -0.72, -0.66):
            c.rect(u, u + 0.025, -0.30, 0.30, col=OUT, rad=0.1)
        for s_ in (1, -1):
            c.rect(-AXLE + 0.20, AXLE - 0.20, s_ * 0.90, s_ * 0.98, col=(40, 42, 48, 255))
    city_details(c, spec, cab0, cab1)
    if spec.get("chrome"):
        # chromová lišta mezi kapotou a maskou
        c.rect(0.93, 0.955, -0.70, 0.70, col=(200, 204, 210, 255))

    # 4) nárazníky a světla
    if cls == "trike":
        c.rect(0.47, 0.515, -0.30, 0.30, col=HEAD_OFF, rad=0.10)
        c.light(0.47, 0.515, -0.30, 0.30, on=HEAD_ON)
    if cls not in ("veteran", "rickshaw", "trike"):
        c.rect(0.955, 1.0, -0.86, 0.86, col=BUMPER, rad=0.10)
        c.rect(-1.0, -0.96, -0.86, 0.86, col=BUMPER, rad=0.10)
    for s in ((1, -1) if cls != "rickshaw" else ()):
        hv = (s * 0.46, s * 0.80)
        tv = (s * 0.50, s * 0.84)
        c.rect(0.90, 0.975, *hv, col=HEAD_OFF, rad=0.06)
        c.light(0.90, 0.975, *hv, on=HEAD_ON)
        c.rect(-0.975, -0.915, *tv, col=TAIL_OFF, rad=0.05)
        c.light(-0.975, -0.915, *tv, on=TAIL_ON)

    # 5) ořez siluetou a výřezy pro kola (zvenku nic nezakrývá kolo, podběh tmavý)
    whs, wl_px, ww_px = wheels(c, cls)
    db_ = ImageDraw.Draw(c.body)
    for u, v in whs:
        x, y = c.p(u, v)
        s = 1 if v > 0 else -1
        gap = 0.6 * S
        if v == 0 and c.shell:
            continue
        if v == 0:
            # přední kolo uprostřed (tříkolka, rikša): průhledné okno přes celé kolo
            ImageDraw.Draw(sil).rounded_rectangle([x - ww_px / 2 - gap, y - wl_px / 2 - gap, x + ww_px / 2 + gap,
                                                   y + wl_px / 2 + gap], radius=1.0 * S, fill=0)
            continue
        # tmavý podběh na vnitřní straně kola
        well = [x - s * (ww_px / 2 + 1.2 * S), y - wl_px / 2 - 1.4 * S, x + s * 4 * ww_px, y + wl_px / 2 + 1.4 * S]
        db_.rounded_rectangle([min(well[0], well[2]), well[1], max(well[0], well[2]), well[3]], radius=1.5 * S, fill=WELL)
        ImageDraw.Draw(c.mask).rounded_rectangle([min(well[0], well[2]), well[1], max(well[0], well[2]), well[3]], radius=1.5 * S, fill=0)
        # průhledný výřez od vnitřní hrany kola ven (kolo pod karoserií je vidět)
        cut = [x - s * (ww_px / 2 - 0.2 * S - gap), y - wl_px / 2 - gap, x + s * 4 * ww_px, y + wl_px / 2 + gap]
        ImageDraw.Draw(sil).rounded_rectangle([min(cut[0], cut[2]), cut[1], max(cut[0], cut[2]), cut[3]], radius=1.0 * S, fill=0)
    a = ImageChops.multiply(c.body.getchannel("A"), sil)
    c.body.putalpha(a)
    c.mask = ImageChops.multiply(c.mask, sil)
    c.lights.putalpha(ImageChops.multiply(c.lights.getchannel("A"), sil))

    out = {
        "body": c.body.resize((c.cw, c.ch), Image.LANCZOS),
        "lights": c.lights.resize((c.cw, c.ch), Image.LANCZOS),
        "wheel": draw_wheel(c.L, c.W),
    }
    if cls == "rickshaw":
        del out["lights"]
        c.dm = ImageDraw.Draw(c.mask)  # maska je po ořezu nový obrázek
        if not c.shell:
            rider(c, 0.42, 0.62)
        out["body"] = c.body.resize((c.cw, c.ch), Image.LANCZOS)
    if not police:
        m = c.mask.resize((c.cw, c.ch), Image.LANCZOS)
        out["paint_mask"] = Image.merge("LA", (m, out["body"].getchannel("A")))
    return out


CHROME = (200, 204, 210, 255)


def cabrio(c, cab0, cab1):
    """Kabriolet bez střechy: čelní sklo, dvě řady sedadel, složená plátěná střecha za nimi."""
    SEAT, SEAT2, TUB = (238, 232, 216, 255), (206, 196, 176, 255), (44, 38, 38, 255)
    c.rect(cab0 + 0.02, cab1 - 0.04, -0.80, 0.80, col=OUT, rad=0.16)
    c.rect(cab0 + 0.04, cab1 - 0.06, -0.75, 0.75, col=TUB, rad=0.14)
    c.poly([(cab1 + 0.02, 0.66), (cab1 + 0.02, -0.66), (cab1 - 0.07, -0.82), (cab1 - 0.07, 0.82)], col=GLASS)
    c.poly([(cab1, 0.30), (cab1, 0.10), (cab1 - 0.05, -0.02), (cab1 - 0.05, 0.18)], col=GLASS_HI)
    for a in (cab0 + 0.20, cab0 + 0.40):
        c.rect(a, a + 0.12, -0.70, 0.70, col=SEAT, rad=0.12)
        c.rect(a, a + 0.035, -0.70, 0.70, col=SEAT2, rad=0.08)
        c.rect(a, a + 0.12, -0.02, 0.02, col=SEAT2)
    # volant vlevo (v < 0)
    c.fill(("ellipse", c.box(cab1 - 0.125, cab1 - 0.095, -0.56, -0.20)), (230, 230, 224, 255), None)
    c.rect(cab0 - 0.02, cab0 + 0.16, -0.78, 0.78, col=OUT, rad=0.24)
    c.rect(cab0, cab0 + 0.14, -0.73, 0.73, col=(240, 236, 224, 255), rad=0.22)
    for u in (cab0 + 0.04, cab0 + 0.08):
        c.rect(u, u + 0.012, -0.68, 0.68, col=(204, 198, 184, 255))


def coco(c):
    """Kokotaxi: kulatá skořápka v laku, za řidičem lavice pro dva; otevřená nahoře vpředu."""
    c.rect(-0.94, 0.30, -0.90, 0.90, paint=P_TOP, rad=0.86)
    for v in (-0.50, 0.0, 0.50):
        c.rect(-0.90, -0.42, v - 0.015, v + 0.015, paint=P_SIDE)
    c.rect(-0.44, 0.62, -0.72, 0.72, col=OUT, rad=0.50)
    c.rect(-0.42, 0.60, -0.67, 0.67, col=(56, 52, 50, 255), rad=0.46)
    c.rect(-0.38, -0.12, -0.60, 0.60, col=(176, 60, 48, 255), rad=0.20)
    c.rect(-0.38, -0.30, -0.60, 0.60, col=(140, 44, 38, 255), rad=0.12)
    c.rect(0.64, 0.90, -0.50, 0.50, paint=P_TOP, rad=0.40)
    c.rect(0.86, 0.94, -0.20, 0.20, col=HEAD_OFF, rad=0.18)
    c.light(0.86, 0.94, -0.20, 0.20, on=HEAD_ON)
    c.rect(0.585, 0.625, -0.58, 0.58, col=DARK, rad=0.06)
    rider(c, 0.22, 0.60, helmet=(244, 240, 228, 255), half=0.52)
    tail_pair(c)


def bajaj(c):
    """Uzavřená tříkolka: plátěná střecha s oblouky, čelní sklo, zúžená příď s jedním světlem."""
    CLOTH, RIB = (52, 56, 66, 255), (82, 88, 100, 255)
    c.rect(-0.90, 0.40, -0.84, 0.84, col=OUT, rad=0.20)
    c.rect(-0.875, 0.375, -0.78, 0.78, col=CLOTH, rad=0.17)
    for u in (-0.62, -0.30, 0.02, 0.28):
        c.rect(u, u + 0.028, -0.78, 0.78, col=RIB)
    c.poly([(0.60, 0.52), (0.60, -0.52), (0.42, -0.76), (0.42, 0.76)], col=GLASS)
    c.poly([(0.58, 0.28), (0.58, 0.10), (0.45, -0.04), (0.45, 0.16)], col=GLASS_HI)
    c.rect(0.64, 0.88, -0.34, 0.34, paint=P_TOP, rad=0.26)
    c.rect(0.86, 0.94, -0.18, 0.18, col=HEAD_OFF, rad=0.16)
    c.light(0.86, 0.94, -0.18, 0.18, on=HEAD_ON)
    tail_pair(c)


def tail_pair(c):
    for s in (1, -1):
        c.rect(-0.97, -0.90, s * 0.34, s * 0.60, col=TAIL_OFF, rad=0.08)
        c.light(-0.97, -0.90, s * 0.34, s * 0.60, on=TAIL_ON)


def angkot(c, cab0):
    """Jakartský minibus: střecha v laku s příčnými prolisy a větrákem, boční okna, dveře vlevo (v < 0,
    jízda vlevo), krémový pruh po obvodu střechy."""
    c.rect(-0.95, cab0 - 0.03, -0.74, 0.74, col=(240, 236, 224, 255), rad=0.12)
    c.rect(-0.91, cab0 - 0.06, -0.64, 0.64, paint=P_TOP, rad=0.08)
    for s in (1, -1):
        c.rect(-0.86, cab0 - 0.08, s * 0.78, s * 0.90, col=GLASS)
        for u in (-0.45, -0.02, 0.36):
            c.rect(u, u + 0.035, s * 0.78, s * 0.90, paint=P_SIDE)
    for u in (-0.70, 0.20, 0.42):
        c.rect(u, u + 0.03, -0.58, 0.58, paint=P_SIDE)
    c.rect(-0.46, -0.10, -0.28, 0.28, paint=P_SIDE, rad=0.10)
    c.rect(-0.41, -0.15, -0.22, 0.22, col=(70, 72, 80, 255), rad=0.08)
    c.rect(0.02, 0.42, -0.98, -0.92, col=OUT)
    c.rect(0.05, 0.39, -0.965, -0.94, col=(70, 72, 80, 255))


def colectivo(c, cab0):
    """Malovaný městský autobus: krémová střecha s ornamentem filete (svinuté úponky, květ uprostřed),
    barevné linky po obvodu, boční okna, dveře vpravo (v > 0). Bez čísel a nápisů."""
    CREAM, RED, GOLD, GREEN = (242, 234, 212, 255), (198, 48, 44, 255), (226, 168, 44, 255), (52, 128, 84, 255)
    c.rect(-0.95, cab0 - 0.02, -0.74, 0.74, col=RED, rad=0.16)
    c.rect(-0.94, cab0 - 0.03, -0.70, 0.70, col=GOLD, rad=0.14)
    c.rect(-0.93, cab0 - 0.04, -0.65, 0.65, col=CREAM, rad=0.12)
    for s in (1, -1):
        c.rect(-0.88, cab0 - 0.04, s * 0.79, s * 0.90, col=GLASS)
        for u in (-0.64, -0.40, -0.16, 0.08, 0.32, 0.56):
            c.rect(u, u + 0.022, s * 0.79, s * 0.90, paint=P_SIDE)

    def curl(u, v, du, dv, col, turns=1.35, r=0.30):
        """Úponka: spirála od (u, v) ve směru (du, dv), poloměr v hw."""
        pts = []
        for i in range(48):
            t = i / 47
            a = t * turns * 2 * math.pi
            q = r * (1 - 0.86 * t)
            pts.append(c.p(u + du * (r - q * math.cos(a)) * c.hw / c.hl, v + dv * q * math.sin(a)))
        c.db.line(pts, fill=col, width=max(int(0.065 * c.hw), SS), joint="curve")

    for uc in (-0.52, 0.28):
        for du in (1, -1):
            for dv in (1, -1):
                curl(uc + du * 0.05, dv * 0.06, du, dv, RED)
                curl(uc + du * 0.20, dv * 0.10, du, dv, GREEN, r=0.20)
        k = c.hw / c.hl
        for i in range(6):
            a = i * math.pi / 3
            pu, pv = uc + 0.13 * k * math.cos(a), 0.13 * math.sin(a)
            c.fill(("ellipse", c.box(pu - 0.08 * k, pu + 0.08 * k, pv - 0.08, pv + 0.08)), RED, None)
        c.fill(("ellipse", c.box(uc - 0.08 * k, uc + 0.08 * k, -0.08, 0.08)), GOLD, None)
    for a in (-0.16, -0.08):
        c.rect(a, a + 0.05, -0.34, 0.34, col=(198, 190, 168, 255), rad=0.10)
    # dveře vpředu a uprostřed na pravém boku
    for u in (0.60, -0.18):
        c.rect(u, u + 0.16, 0.92, 0.98, col=OUT)
        c.rect(u + 0.07, u + 0.085, 0.92, 0.98, col=(110, 114, 122, 255))


def decker_bus(c, door, roof):
    """Patrový autobus: hladká střecha bez klimatizací, okna horního patra po celém obvodu, vpředu
    široké sklo obou pater; dveře na straně chodníku (door: 1 vpravo, −1 vlevo)."""
    for s in (1, -1):
        c.rect(-0.93, 0.86, s * 0.80, s * 0.92, col=GLASS)
        for i in range(9):
            u = -0.76 + i * 0.185
            c.rect(u, u + 0.014, s * 0.80, s * 0.92, paint=P_SIDE)
    c.rect(-0.965, -0.94, -0.70, 0.70, col=GLASS, rad=0.04)
    c.rect(0.89, 0.935, -0.84, 0.84, col=GLASS, rad=0.08)
    c.rect(0.895, 0.93, -0.02, 0.02, paint=P_SIDE)
    c.rect(0.945, 0.975, -0.80, 0.80, col=GLASS, rad=0.05)
    c.rect(-0.92, 0.87, -0.72, 0.72, col=OUT, rad=0.16)
    c.rect(-0.915, 0.865, -0.69, 0.69, col=roof, paint=None if roof else P_TOP, rad=0.14)
    edge = tuple(int(x * 0.86) for x in roof[:3]) + (255,) if roof else None
    for i in range(8):
        u = -0.78 + i * 0.21
        c.rect(u, u + 0.008, -0.66, 0.66, col=edge, paint=None if roof else P_SIDE)
    for u in (-0.62, 0.28):
        c.rect(u, u + 0.09, -0.24, 0.24, col=(120, 124, 132, 255), rad=0.08)
        c.rect(u + 0.01, u + 0.08, -0.20, 0.20, col=(176, 180, 188, 255), rad=0.06)
    for u in (0.70, -0.06):
        c.rect(u, u + 0.12, door * 0.94, door * 0.99, col=OUT)


def city_details(c, spec, cab0, cab1):
    """Detaily místních aut osmi měst (dávka cities8-cars)."""
    if spec.get("fins"):
        # americký křižník 50. let: chromové ploutve na zadních blatnících, lišty po bocích, ozdoba kapoty
        for s in (1, -1):
            c.poly([(-0.98, s * 0.80), (-0.98, s * 0.97), (-0.50, s * 0.93), (-0.50, s * 0.89)], col=CHROME)
            c.rect(-0.92, -0.60, s * 0.855, s * 0.90, col=(236, 238, 242, 255))
            c.rect(-0.46, 0.90, s * 0.93, s * 0.965, col=CHROME)
        c.rect(0.52, 0.92, -0.025, 0.025, col=CHROME, rad=0.02)
        c.rect(0.80, 0.90, -0.07, 0.07, col=CHROME, rad=0.06)
        c.rect(-0.90, cab0 - 0.04, -0.015, 0.015, paint=P_SIDE)
    if spec.get("canvas"):
        # plátěná střecha přes celou kabinu: režná látka se švy, vzadu srolovaný okraj
        CLOTH, SEAM = (84, 78, 72, 255), (112, 104, 94, 255)
        c.rect(cab0 + 0.04, cab1 - 0.18, -0.66, 0.66, col=OUT, rad=0.12)
        c.rect(cab0 + 0.055, cab1 - 0.195, -0.62, 0.62, col=CLOTH, rad=0.10)
        n = 5
        for i in range(1, n):
            u = cab0 + 0.055 + (cab1 - 0.25 - cab0) * i / n
            c.rect(u, u + 0.014, -0.60, 0.60, col=SEAM)
        c.rect(cab1 - 0.245, cab1 - 0.195, -0.62, 0.62, col=SEAM, rad=0.06)
        # samostatné blatníky a vroubkovaná kapota
        for v in (-0.36, -0.18, 0.0, 0.18, 0.36):
            c.rect(cab1 + 0.05, 0.90, v - 0.02, v + 0.02, paint=P_SIDE)
        for s in (1, -1):
            c.rect(0.40, 0.92, s * 0.60, s * 0.64, paint=P_DARK)
    if spec.get("fips"):
        # plastový kompakt: hladká kapota se středovým prolisem, světlá lišta po bocích
        c.rect(cab1 + 0.05, 0.92, -0.20, -0.16, paint=P_SIDE)
        c.rect(cab1 + 0.05, 0.92, 0.16, 0.20, paint=P_SIDE)
        c.rect(0.93, 0.955, -0.50, 0.50, col=(52, 54, 60, 255))
        for s in (1, -1):
            c.rect(-0.94, 0.90, s * 0.93, s * 0.97, col=(238, 234, 220, 255))
    if spec.get("sunroof"):
        # shrnovací plátěné okénko ve střeše, mřížka motoru na zádi
        c.rect(cab0 + 0.22, cab1 - 0.24, -0.46, 0.46, col=OUT, rad=0.12)
        c.rect(cab0 + 0.245, cab1 - 0.265, -0.41, 0.41, col=(58, 56, 60, 255), rad=0.09)
        c.rect(cab0 + 0.245, cab0 + 0.32, -0.41, 0.41, col=(92, 88, 90, 255), rad=0.09)
        for u in (-0.90, -0.84, -0.78):
            c.rect(u, u + 0.025, -0.34, 0.34, col=OUT, rad=0.08)
        c.rect(cab1 + 0.06, 0.90, -0.03, 0.03, paint=P_SIDE)
        c.rect(0.91, 0.945, -0.20, 0.20, col=CHROME, rad=0.10)
    if spec.get("cabbie"):
        # londýnský taxík: dlouhá střecha (prostor pro cestující), přepážka, úzká kapota mezi blatníky
        c.rect(-0.30, -0.275, -0.62, 0.62, paint=P_DARK)
        for s in (1, -1):
            c.rect(cab1 + 0.04, 0.92, s * 0.50, s * 0.55, paint=P_DARK)
        c.rect(cab1 + 0.05, 0.90, -0.02, 0.02, paint=P_DARK)
    if spec.get("side"):
        # barevný pruh po bocích mezi koly
        for s in (1, -1):
            c.rect(-0.94, 0.90, s * 0.86, s * 0.95, col=spec["side"])


SKIN = (226, 186, 152, 255)
HAIR = (66, 48, 38, 255)
JACKET = (40, 44, 58, 255)
DARK = (34, 34, 40, 255)


def rider(c, u_sh, u_bar, helmet=False, half=0.85):
    """Jezdec shora: ramena (elipsa), ruce k řídítkům, hlava (vlasy nebo helma v laku)."""
    S = SS
    # ramena a trup
    dv = half
    du = 0.13 / (c.L / 2)  # hloubka ramen ±13 cm
    c.fill(("ellipse", c.box(u_sh - du, u_sh + du, -dv, dv)), OUT, None)
    c.fill(("ellipse", c.box(u_sh - du * 0.85, u_sh + du * 0.85, -dv * 0.9, dv * 0.9)), JACKET, None)
    # ruce
    for s in (1, -1):
        x0, y0 = c.p(u_sh + du * 0.3, s * dv * 0.72)
        x1, y1 = c.p(u_bar - 0.02, s * dv * 0.80)
        for d, col in ((c.db, JACKET),):
            d.line([(x0, y0), (x1, y1)], fill=col, width=int(max(c.hw * 0.26, 2 * S)))
        c.db.ellipse([x1 - 0.9 * S, y1 - 0.9 * S, x1 + 0.9 * S, y1 + 0.9 * S], fill=SKIN)
        c.dm.ellipse([x1 - 0.9 * S, y1 - 0.9 * S, x1 + 0.9 * S, y1 + 0.9 * S], fill=0)
        c.dm.line([(x0, y0), (x1, y1)], fill=0, width=int(max(c.hw * 0.26, 2 * S)))
    # hlava
    r = 0.36
    ru = r * c.hw / c.hl
    uh = u_sh + du * 0.35
    c.fill(("ellipse", c.box(uh - ru, uh + ru, -r, r)), OUT, None)
    if isinstance(helmet, tuple):  # helma v pevné barvě (spolujezdec)
        c.fill(("ellipse", c.box(uh - ru * 0.85, uh + ru * 0.85, -r * 0.85, r * 0.85)), helmet, None)
    elif helmet:
        c.fill(("ellipse", c.box(uh - ru * 0.85, uh + ru * 0.85, -r * 0.85, r * 0.85)), None, P_TOP)
        c.rect(uh - 0.01, uh + 0.01, -0.06, 0.06, col=DARK)
    else:
        c.fill(("ellipse", c.box(uh - ru * 0.85, uh + ru * 0.85, -r * 0.85, r * 0.85)), HAIR, None)


def draw_micro(c, spec):
    """Kolo (délka ≥ 1,5 m) nebo koloběžka, kola i jezdec v body.png, bez wheel.png a světel."""
    S = SS
    bike = c.L >= 1.5
    tire = (28, 28, 32, 255)
    if spec.get("moto"):
        # moto-taxi: motocykl s nádrží v laku, dlouhé sedlo, jezdec a spolujezdec v helmách (jezdcova helma
        # v laku), bez čísel a nápisů na vestě
        for a, b in ((0.64, 0.98), (-0.98, -0.66)):
            c.rect(a, b, -0.24, 0.24, col=tire, rad=0.22)
        c.rect(-0.80, 0.70, -0.20, 0.20, col=OUT, rad=0.20)
        c.rect(0.10, 0.52, -0.44, 0.44, col=OUT, rad=0.40)
        c.rect(0.12, 0.50, -0.38, 0.38, paint=P_TOP, rad=0.36)
        c.rect(-0.62, 0.12, -0.32, 0.32, col=DARK, rad=0.25)
        c.rect(-0.84, -0.60, -0.34, 0.34, paint=P_SIDE, rad=0.10)
        c.rect(0.60, 0.65, -0.95, 0.95, col=DARK, rad=0.3)
        c.rect(0.82, 0.92, -0.18, 0.18, col=HEAD_OFF, rad=0.3)
        rider(c, -0.40, 0.0, helmet=(232, 232, 226, 255), half=0.82)
        rider(c, 0.02, 0.62, helmet=True, half=0.88)
    elif spec.get("scooter"):
        # skútr s oblými kapotami zadního kola a širokým štítem v laku; tandem = spolujezdec
        for a, b in ((0.66, 0.98), (-0.98, -0.66)):
            c.rect(a, b, -0.22, 0.22, col=tire, rad=0.20)
        c.rect(-0.94, -0.08, -0.66, 0.66, col=OUT, rad=0.56)
        c.rect(-0.92, -0.10, -0.60, 0.60, paint=P_TOP, rad=0.52)
        c.rect(-0.20, 0.50, -0.38, 0.38, col=OUT, rad=0.10)
        c.rect(-0.20, 0.50, -0.32, 0.32, paint=P_SIDE, rad=0.08)
        c.rect(-0.80, -0.14, -0.28, 0.28, col=(96, 60, 42, 255) if spec.get("tandem") else DARK, rad=0.24)
        c.rect(0.44, 0.66, -0.74, 0.74, col=OUT, rad=0.34)
        c.rect(0.46, 0.64, -0.68, 0.68, paint=P_TOP, rad=0.30)
        c.rect(0.64, 0.92, -0.28, 0.28, paint=P_MID, rad=0.24)
        c.rect(0.66, 0.71, -0.95, 0.95, col=DARK, rad=0.3)
        c.rect(0.72, 0.80, -0.16, 0.16, col=HEAD_OFF, rad=0.14)
        if spec.get("tandem"):
            rider(c, -0.46, -0.08, helmet=(236, 226, 196, 255), half=0.80)
        rider(c, -0.04, 0.68, helmet=True, half=0.88)
    elif spec.get("moped"):
        # skútr: širší pneu, štít a podlážka v laku, sedlo, nosič s rozvážkovým boxem (nelakovaný)
        for a, b in ((0.62, 0.98), (-0.98, -0.62)):
            c.rect(a, b, -0.22, 0.22, col=tire, rad=0.20)
        c.rect(-0.70, 0.74, -0.46, 0.46, col=OUT, rad=0.36)
        c.rect(-0.68, 0.72, -0.40, 0.40, paint=P_MID, rad=0.32)
        c.rect(0.40, 0.70, -0.58, 0.58, col=OUT, rad=0.30)
        c.rect(0.42, 0.68, -0.52, 0.52, paint=P_TOP, rad=0.26)
        c.rect(-0.05, 0.38, -0.30, 0.30, paint=P_SIDE, rad=0.12)
        c.rect(-0.42, -0.06, -0.30, 0.30, col=DARK, rad=0.25)
        c.rect(-0.98, -0.60, -0.70, 0.70, col=OUT, rad=0.08)
        c.rect(-0.96, -0.62, -0.64, 0.64, col=(236, 234, 226, 255), rad=0.06)
        c.rect(-0.80, -0.78, -0.56, 0.56, col=(196, 194, 186, 255))
        c.rect(0.74, 0.79, -0.95, 0.95, col=DARK, rad=0.3)
        c.rect(0.86, 0.94, -0.16, 0.16, col=HEAD_OFF, rad=0.3)
        rider(c, -0.16, 0.76, helmet=True, half=0.88)
    elif bike:
        # kola jako tenké pneu (shora úzké), blatníky v laku
        for a, b in ((0.56, 0.98), (-0.98, -0.56)):
            c.rect(a, b, -0.16, 0.16, col=tire, rad=0.16)
            c.rect(a + 0.08, b - 0.08, -0.08, 0.08, paint=P_MID, rad=0.08)
        # rám
        c.rect(-0.60, 0.62, -0.12, 0.12, col=OUT, rad=0.12)
        c.rect(-0.58, 0.60, -0.08, 0.08, paint=P_TOP, rad=0.08)
        # sedlo, nosič u cruiseru
        c.rect(-0.30, -0.16, -0.22, 0.22, col=DARK, rad=0.2)
        if spec.get("cruiser"):
            c.rect(-0.62, -0.34, -0.34, 0.34, paint=P_SIDE, rad=0.1)
            c.rect(-0.60, -0.36, -0.30, 0.30, col=DARK)
            c.rect(-0.58, -0.38, -0.26, 0.26, paint=P_SIDE)
        # řídítka (cruiser širší, zahnutá)
        bw = 0.95 if spec.get("cruiser") else 0.85
        c.rect(0.50, 0.55, -bw, bw, col=DARK, rad=0.2)
        rider(c, 0.06, 0.53, helmet=True, half=0.88)
    else:
        # koloběžka: deska v laku, malá kola, sloupek a řídítka
        for a, b in ((0.74, 0.98), (-0.98, -0.76)):
            c.rect(a, b, -0.20, 0.20, col=tire, rad=0.20)
        c.rect(-0.80, 0.50, -0.44, 0.44, col=OUT, rad=0.30)
        c.rect(-0.78, 0.48, -0.38, 0.38, paint=P_MID, rad=0.26)
        c.rect(-0.70, 0.40, -0.24, 0.24, col=(52, 54, 60, 255), rad=0.2)
        c.rect(0.50, 0.80, -0.10, 0.10, paint=P_TOP)
        c.rect(0.70, 0.76, -0.90, 0.90, col=DARK, rad=0.3)
        rider(c, -0.02, 0.72, helmet=True, half=0.92)
    body = c.body.resize((c.cw, c.ch), Image.LANCZOS)
    m = c.mask.resize((c.cw, c.ch), Image.LANCZOS)
    return {"body": body, "paint_mask": Image.merge("LA", (m, body.getchannel("A")))}


def draw_wheel(L, W):
    wl, ww = wheel_size(L, W)
    w, h = max(round(ww * PX_M), 4), max(round(wl * PX_M), 6)
    S = SS
    im = Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([0, 0, w * S - 1, h * S - 1], radius=min(w, h) * S * 0.28, fill=(30, 30, 34, 255))
    # vzorek běhounu
    for k in range(1, 7):
        y = h * S * k / 7
        d.line([(0.6 * S, y), (w * S - 0.6 * S, y)], fill=(16, 16, 19, 255), width=max(S // 2, 1))
    # světlý disk (hra ho tónuje barvou kol z garáže)
    d.rounded_rectangle([w * S * 0.24, h * S * 0.22, w * S * 0.76, h * S * 0.78], radius=w * S * 0.12, fill=(214, 216, 222, 255))
    d.rounded_rectangle([w * S * 0.36, h * S * 0.42, w * S * 0.64, h * S * 0.58], radius=w * S * 0.06, fill=(150, 154, 162, 255))
    return im.resize((w, h), Image.LANCZOS)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("ids", nargs="*")
    a = ap.parse_args()
    for cid in a.ids or CARS:
        res = draw_car(cid, CARS[cid])
        d = os.path.join(a.out, cid)
        os.makedirs(d, exist_ok=True)
        for k, im in res.items():
            im.save(os.path.join(d, k + ".png"), optimize=True)
        print(cid, res["body"].size, "kolo", res["wheel"].size if "wheel" in res else "-")


if __name__ == "__main__":
    main()
