#!/usr/bin/env python3
"""GTT loteria (Mexico City local minigame, specs/minigames/loteria.md): 54 card pictures of our own.
Prints JSONL for run_board.py. Ids = content/tuning.yaml minigames.loteria.cards (order = card number).
Original artwork, not a copy of any existing loteria deck: our own subjects and names, no card frame, no number,
no caption, no readable text, no logos or brands (R10). One object or creature per card, centred, flat vector.
  python3 make_loteria.py > jobs.jsonl
Seeds 2201-2202 (two per card), pick in post_loteria.py."""
import json

M = ("flat vector illustration, single subject centred on a plain warm cream background, bold flat solid "
     "color fills, thick clean dark outline, no gradients, crisp edges, folk art poster style, cheerful, "
     "original artwork")
PAL = ("limited palette: tezontle red, marigold orange, turquoise, magenta pink, deep cobalt blue, "
       "nopal green, warm ochre, charcoal outline, cream background")
NOSIGN = ("absolutely no text anywhere, no letters, no numbers, no caption, no title banner, no card frame, "
          "no border, no logo, no brand, no flag")
NEG = ("text, letters, words, numbers, digits, caption, title, banner with text, label, typography, glyphs, "
       "writing, card frame, border, playing card, tarot, logo, brand name, trademark, watermark, signature, "
       "flag, emblem, coat of arms, religious symbol, skull, weapon, alcohol, bottle, cigarette, gradient, "
       "airbrush, photo, photorealistic, 3d render, blurry, low quality, deformed, extra limbs, nsfw, mockup, "
       "multiple subjects, collage, grid, scene with many objects")

CARDS = [
 ("ajolote", "a smiling pink axolotl with frilly gills, swimming sideways"),
 ("colibri", "a turquoise and green hummingbird hovering with blurred wings"),
 ("mariposa", "an orange and black monarch butterfly with open wings, seen from above"),
 ("xolo", "a sleek hairless grey Mexican dog standing in profile with big pointed ears"),
 ("jaguar", "a spotted jaguar sitting upright, calm, seen from the front"),
 ("quetzal", "a green quetzal bird with a red chest and a very long flowing tail on a branch"),
 ("guajolote", "a proud turkey with fanned tail feathers and a red wattle"),
 ("chapulin", "a bright green grasshopper in profile with long jumping legs"),
 ("tortuga", "a small land tortoise with a patterned domed shell walking in profile"),
 ("burro", "a friendly little grey donkey standing in profile"),
 ("elote", "a grilled corn cob on a stick with a sprinkle of red chili powder"),
 ("taco", "a single folded soft corn tortilla taco with meat, onion and cilantro"),
 ("tamal", "an unwrapped tamale sitting on its open corn husk"),
 ("concha", "a round Mexican sweet bread bun with a pink sugar shell pattern on top"),
 ("churro", "two long ridged churros dusted with sugar crossed over each other"),
 ("aguacate", "an avocado cut in half with the round brown pit"),
 ("chile", "a shiny red chili pepper with a green stem"),
 ("tuna", "three prickly pear fruits, one cut open showing magenta flesh"),
 ("molcajete", "a round black volcanic stone mortar on three short legs with a stone pestle"),
 ("comal", "a round flat clay griddle with two tortillas on it"),
 ("olla", "a round brown clay cooking pot with two small handles and painted dots"),
 ("pinata", "a colourful star-shaped pinata with seven cones and paper tassels"),
 ("papel", "a string of colourful cut paper flags with lace-like cut-out flower patterns"),
 ("alebrije", "a fantastical folk art creature with wings, painted in many bright patterns"),
 ("mascara", "a colourful wrestling mask with flame patterns, on a plain stand, empty, no face"),
 ("trompo", "a wooden spinning top with painted rings spinning on its metal tip"),
 ("balero", "a wooden cup-and-ball toy, a painted wooden barrel tied by a string to a stick"),
 ("papalote", "a diamond-shaped paper kite with a long tail of bows flying in the sky"),
 ("canica", "three shiny glass marbles with coloured swirls inside"),
 ("matraca", "a wooden ratchet noisemaker with a handle, painted in bright stripes"),
 ("guitarra", "an acoustic guitar with a round sound hole, standing upright"),
 ("trompeta", "a shiny brass trumpet in profile"),
 ("marimba", "a wooden marimba with bars of different lengths and two mallets"),
 ("sombrero", "a wide-brimmed straw hat with an embroidered band"),
 ("sarape", "a folded woven blanket with bright horizontal rainbow stripes and fringe"),
 ("huarache", "a single woven leather sandal"),
 ("trajinera", "a small flat canal boat with a painted arch of flowers and a pole, on calm water"),
 ("bicicleta", "a classic delivery bicycle with a big basket on the front"),
 ("globo", "a big bunch of colourful round balloons tied together"),
 ("farol", "an old cast iron street lamp post with a glowing lantern"),
 ("fuente", "a round stone fountain with water spraying up and falling into the basin"),
 ("volcan", "a snow-capped volcano with a small plume of smoke"),
 ("biznaga", "a round barrel cactus with ribs, spines and a crown of yellow flowers"),
 ("maguey", "a big agave plant with thick spiky blue-green leaves"),
 ("cempasuchil", "a bunch of round marigold flowers with orange petals"),
 ("nube", "a fluffy white cloud with a small rain shower"),
 ("rayo", "a zigzag yellow lightning bolt coming from a dark cloud"),
 ("arcoiris", "a rainbow arching between two small clouds"),
 ("llave", "an old-fashioned ornate iron key"),
 ("reloj", "a round brass alarm clock with two bells on top and no numbers on the face"),
 ("vela", "a tall lit candle with a teardrop flame in a clay holder"),
 ("abanico", "an open folding hand fan with painted flowers"),
 ("escoba", "a broom made of straw bristles tied to a wooden handle"),
 ("organillo", "an old wooden barrel organ on a strap with a crank handle"),
]


def main():
    for i, (cid, what) in enumerate(CARDS):
        for seed in (2201, 2202):
            print(json.dumps({"name": f"{cid}_s{seed}", "w": 896, "h": 1152, "seed": seed, "model": "qwen",
                              "prompt": f"{what}. {M}. {PAL}. {NOSIGN}", "neg": NEG}))


if __name__ == "__main__":
    assert len(CARDS) == 54 and len({c for c, _ in CARDS}) == 54
    main()
