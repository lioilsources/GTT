#!/usr/bin/env python3
"""GTT facades and roof materials (plan 11 ch. 4.9, specs/citylook.md): JSONL for run_board.py.
Three pieces per archetype: body (4 bays x 4 storeys, tiles both ways), ground and crown (tile across),
plus roof materials seen from straight above. Style strings and palettes follow specs/style.md; no text,
numbers, logos, flags or people (R10). Only the K0 sample of Havana so far: the rest waits for the
sample to be approved.
  python3 make_facades.py havana_sample
Seeds: Havana 2401-2403."""
import json, sys

FLAT = ("flat even neutral lighting, no cast shadows, straight-on orthographic elevation, perfectly vertical and "
        "horizontal lines, no perspective, the wall fills the whole picture edge to edge")
NOSIGN = ("absolutely no text anywhere, no letters, no numbers, no signs, no shop signs, no house numbers, no murals, "
          "no logos, no flags, plain blank walls")
NEG = ("text, letters, words, numbers, digits, inscription, typography, glyphs, writing, signboard, shop sign, street "
       "name plate, house number, neon sign, billboard, banner, logo, brand name, watermark, signature, flag, emblem, "
       "coat of arms, mural, portrait, graffiti, statue, people, person, face, child, car, vehicle, tree, plant in the "
       "foreground, sky, clouds, street, pavement, horizon, perspective, vanishing point, side view, corner of a "
       "building, tilted, vignette, picture frame, border, margin, photo, photorealistic, 3d render, blurry, low "
       "quality, deformed, nsfw")
TOP_NEG = NEG + ", facade, window, door, wall elevation, chimney, objects, directional shadows"

HAVANA = ("painted flat vector illustration, travel poster style, flat colour fills with a little hand-painted wear, "
          "crisp edges, original artwork")
# tint: wall - the plaster is neutral light grey, the game colours it from the palette.
WALL = "the plaster wall is a plain neutral very light grey (#E6E6E6), only the listed details have colour"
WEAR = "weathered plaster with a few flaked patches showing bare brick and soft grey stains"
SAMPLE = {
 "havana/arcade/body": (1024, 1024, NEG,
    "seamless repeating texture of an old Havana colonial apartment house facade, upper storeys only: a regular grid "
    "of exactly four windows across and exactly four storeys down, evenly spaced, each a tall French door with "
    "turquoise louvred wooden shutters, a half-round fanlight of coloured glass in amber, blue and red above it, and "
    f"a narrow balcony with a black wrought-iron railing; thin plaster mouldings between storeys; {WEAR}; {WALL}"),
 "havana/arcade/ground": (1024, 512, NEG,
    "seamless horizontally repeating strip of the ground floor of an old Havana colonial street arcade: exactly four "
    "equal bays, each a tall round arch between plain stone columns, a deep dark shaded portico behind with a tall "
    f"louvred turquoise door, a plain stone base along the bottom edge and a moulding along the top edge; {WEAR}; {WALL}"),
 "havana/arcade/crown": (1024, 512, NEG,
    "seamless horizontally repeating strip of the top of an old Havana colonial house: a heavy plaster cornice with "
    "small brackets, above it a parapet of stone balusters between exactly four equal plain square piers, plain wall "
    f"below the cornice; {WEAR}; {WALL}; the picture ends exactly at the top of the parapet"),
 "havana/roof/concrete": (1024, 1024, TOP_NEG,
    "seamless tileable texture, orthographic view looking straight down, of a flat Havana roof terrace: sun-bleached "
    "cream concrete and worn clay tiles in large square panels, thin joints, whitewashed patches, a few hairline "
    "cracks and grey rain stains, colours #D9CFBC, #C9BFA8, #C98F6B, uniform pattern filling the whole square"),
}


def main():
    if sys.argv[1:] != ["havana_sample"]:
        sys.exit(__doc__)
    for name, (w, h, neg, text) in SAMPLE.items():
        look = f"{NOSIGN}. {FLAT}" if neg is NEG else "flat even neutral lighting, no shadows, no text"
        for s in (2401, 2402, 2403):
            print(json.dumps({"name": f"{name}_s{s}", "w": w, "h": h, "seed": s, "model": "qwen",
                              "prompt": f"{text}. Style: {HAVANA}. {look}.", "neg": neg}))


main()
