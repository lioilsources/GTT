#!/usr/bin/env python3
"""GTT facades, roof materials and roof items (plan 11 ch. 4.9, specs/citylook.md): JSONL for run_board.py.
Three pieces per archetype: body (upper storeys), ground and crown; roof materials and items seen from
straight above. Style strings and palettes follow specs/style.md; no text, numbers, logos, flags or people (R10).
  python3 make_facades.py havana_sample | pilot | roofs | items
Seeds: Havana sample 2401-2403, pilot 2411-2412, roofs 2421-2422, items 2431-2432. Picks: facades_pick.json."""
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
TOP_NEG = ("text, letters, numbers, logo, watermark, signature, perspective, isometric, horizon, sky, house, building, "
           "roof edge, parapet, wall, facade, window, door, chimney, people, car, tree, vignette, border, frame, "
           "directional shadows, rain, photo, photorealistic, 3d render, blurry, low quality, nsfw")
PAINTED = "crisp edges, a little hand-painted wear, original artwork"
STYLE = {
 "havana": f"painted flat vector illustration, travel poster style, flat colour fills, sun-bleached colonial colours, {PAINTED}",
 "sydney": f"painted flat vector illustration, sunny harbour travel poster, flat colour fills, bright hard southern light colours, {PAINTED}",
 "mumbai": f"painted flat vector illustration, monsoon-weathered travel poster, flat colour fills, muted humid colours, {PAINTED}",
 "jakarta": f"painted flat vector illustration, tropical batik-coloured travel poster, flat colour fills, {PAINTED}",
 "miami": f"painted flat vector illustration, 1950s pastel travel poster, flat colour fills, clean bright white and pastel, {PAINTED}",
}
# tint wall: neutral light grey plaster, coloured from the city palette by tools/art/facade_atlas.py.
WALL = "the plaster wall is a plain neutral very light grey (#E6E6E6), only the listed details have colour"
GRID = "a regular grid of exactly four equal bays across and three storeys down, evenly spaced, every storey identical in height"
B = "seamless repeating texture of the upper storeys only of"
G = "seamless horizontally repeating strip of the ground floor of"
C = "seamless horizontally repeating strip of the top of"

# city/archetype: (tint, subject, body details, ground details, crown details)
PILOT = {
 "havana/deco": ("wall", "a worn Havana art deco apartment house",
    "ribbon windows with dark green frames under thin projecting concrete eyebrow ledges, vertical fluted fins between the bays, horizontal grooves, soft grey rain stains",
    "a plain terrace base with four wide openings closed by dark green folding wooden doors under one thin concrete canopy, a row of small round porthole windows above",
    "a stepped art deco parapet with vertical fluting and horizontal speed lines, plain wall below"),
 "havana/stucco": ("wall", "a faded neoclassical Havana town house",
    "tall rectangular windows with white moulded frames and small pediments, brown louvred shutters, white wrought-iron window grilles, flaking plaster with bare brick patches",
    "four tall windows with white iron grilles down to the floor and one wide brown wooden panelled door between plain pilasters",
    "a heavy moulded cornice with dentils and a solid parapet with plain rectangular panels"),
 "sydney/terrace": ("wall", "a row of Victorian terrace houses in inner Sydney",
    "deep verandas with ornate white cast-iron lacework railings, friezes and slender white posts, dark green French doors behind, a dividing wall between the houses",
    "a ground floor veranda with white cast-iron lace frieze and posts, dark green panelled doors with fanlights and tall sash windows, a low iron palisade fence along the bottom",
    "a parapet with small urns, a moulded cornice and round arched pediments, one per house"),
 "sydney/stone": ("none", "a colonial Sydney commercial building of honey-yellow sandstone",
    "large rough honey sandstone blocks (#D9B56A, #C9A057), round-arched sash windows with dark frames and carved keystones, a string course between storeys",
    "a rusticated honey sandstone base with four round arches, dark green timber doors and tall windows inside the arches",
    "a carved honey sandstone cornice with brackets and a plain parapet"),
 "sydney/glass": ("none", "a modern harbour office tower",
    "a clean curtain wall of steel-blue glass panes with thin silver mullions and a white spandrel band at each floor, a few panes lighter or darker, some with half-drawn blinds",
    "a tall transparent lobby of large clear glass panes between slender white columns, dark interior",
    "two rows of horizontal silver louvres in front of a plant room and a thin white edge"),
 "sydney/shed": ("none", "a wharf warehouse of painted corrugated iron",
    "vertical corrugated iron sheets in faded slate grey-blue and white with small square windows and riveted timber beams",
    "wide timber sliding doors in oxide red on iron rails between corrugated iron sheets, a heavy timber beam above",
    "corrugated iron under a simple timber gutter board"),
 "mumbai/deco": ("wall", "a Mumbai Marine Drive art deco apartment block",
    "wide balconies with rounded parapets and thin concrete eyebrow ledges over ribbon windows, some balconies closed with glass shutters, thin window air conditioners, dark monsoon streaks running down under every ledge",
    "a plain base with rounded columns, dark brown wooden doors and porthole windows, damp stains along the bottom",
    "a stepped parapet with three vertical fins above each second bay and horizontal bands, monsoon streaks"),
 "mumbai/stone": ("none", "a Victorian Gothic public building in Mumbai",
    "blue-grey basalt blocks (#7D8A93) with buff limestone trim (#D9C19A), pointed arches over paired windows, slender columns, dark teak shutters",
    "an arcade of four pointed arches in buff limestone on short round columns, deep dark shade behind, basalt walls",
    "a buff limestone cornice with carved brackets, small pointed gablets and pierced quatrefoil parapet"),
 "mumbai/chawl": ("wall", "an old Mumbai chawl tenement",
    "continuous open galleries on every storey with turned wooden railings and slim wooden posts painted green, rows of simple doors and barred windows in the shade behind, laundry in plain colours hanging on the railings",
    "small shops with grey roller shutters half open, dark interiors with stacked goods without labels, a sagging blue tarpaulin awning",
    "deep wooden eaves on brackets with a row of old clay tiles above the last gallery"),
 "mumbai/glass": ("none", "a tall Mumbai residential tower",
    "stacked balconies with greenish glass railings, off-white concrete frames, brown-tinted windows, air conditioner boxes on ledges, faint monsoon stains",
    "a two-storey podium with vertical off-white concrete fins and dark ventilation openings",
    "a concrete crown with deep horizontal slots and a water tank screen"),
 "jakarta/shophouse": ("wall", "a row of narrow Jakarta ruko shophouses",
    "narrow bays separated by pilasters, wide sliding windows with metal burglar bars, air conditioner units, faded striped awnings in green and orange, plastic water pipes",
    "four open shop fronts with metal roller shutters, two closed and two open on dark interiors with crates, striped canvas awnings above, blank sign boards in plain colours",
    "a plain parapet with vertical concrete louvres and a thin tiled ledge of red-orange clay tiles"),
 "jakarta/colonial": ("wall", "a Dutch colonial building in Kota Tua",
    "tall windows with many small panes and dark green panelled wooden shutters, thin white pilasters, a white string course between storeys, a little mould and flaking",
    "a base with four tall round-arched openings with dark green double doors and white surrounds, a grey stone plinth",
    "a wide white moulded cornice under a low overhanging edge of red-orange clay tiles with small dormers"),
 "jakarta/glass": ("none", "a Jakarta business district tower",
    "a curtain wall of sea-green and teal reflective glass in tall panes, thin dark mullions, a pale horizontal sunshade at each floor",
    "a high lobby with pale stone columns and dark green glass, a wide flat canopy",
    "a glass crown with vertical pale fins"),
 "jakarta/house": ("wall", "low Jakarta neighbourhood houses",
    "plain plastered walls with small louvred windows, decorative concrete ventilation blocks in geometric patterns, painted window frames in turquoise and yellow",
    "simple houses side by side with painted wooden double doors, low barred windows, tiled doorsteps in patterned tiles, a corrugated awning",
    "the overhanging edge of a red-orange clay tile roof with a wooden fascia board"),
 "miami/deco": ("wall", "a Miami Beach art deco hotel",
    "symmetrical ribbon windows with white frames under bright white concrete eyebrow ledges, vertical fluted fins, round porthole windows in the middle bays, horizontal racing stripes in white",
    "a white terrace porch with slim columns, a wide glass door with a porthole in the middle, a low white balustrade, a terrazzo step",
    "a stepped white and pastel parapet rising to a central vertical fin, with three thin horizontal bands"),
 "miami/condo": ("none", "a white Miami bayfront condominium",
    "continuous curved white balconies with aqua glass railings on every storey, dark blue floor-to-ceiling windows behind",
    "a white podium with vertical white fins and aqua glass, a row of slim round columns",
    "a white flat crown with a wide opening and an aqua glass railing"),
 "miami/glass": ("none", "a Brickell office tower",
    "a clean curtain wall of deep ocean-blue and turquoise glass with thin white mullions and a white band at each floor",
    "a double-height lobby of clear blue glass between white square columns",
    "tall blue glass panes ending in a thin white frame"),
 "miami/stucco": ("wall", "small Little Havana stucco houses and shops",
    "smooth stucco with white window surrounds, jalousie windows with horizontal glass slats, small decorative iron grilles, white shutters",
    "low shop fronts with wide windows under striped canvas awnings in coral and white, painted wooden doors, a decorative tiled base",
    "a plain white parapet with a row of barrel tiles in terracotta along the edge"),
}
ROOFS = {
 "havana/concrete": "worn cream and terracotta square paving tiles, sun-bleached, whitewashed patches, hairline cracks, thin joints, colours #D9CFBC, #C9BFA8, #C98F6B",
 "havana/tile": "overlapping rows of old terracotta barrel roof tiles running straight from top to bottom, faded orange and brown tones, colours #B8573C, #C96F4A, #A24A34",
 "sydney/corrugated": "corrugated galvanised iron sheets, straight vertical ridges, silver grey with a few lighter sheets and small rust spots, colours #C4CBD0, #AEB7BE, #D9DEE1",
 "sydney/tile": "overlapping rows of flat terracotta roof tiles, warm orange-red, straight horizontal rows, colours #B5583A, #C66A48, #9E4A30",
 "mumbai/corrugated": "patched rusty corrugated iron sheets of different ages with straight vertical ridges, two sheets of plain blue tarpaulin, colours #8A8378, #A0745A, #6F7F86, #3F6FA8",
 "mumbai/concrete": "weathered grey waterproofed concrete with dark monsoon stains and faint square joints, a little green moss, colours #8A8378, #9C958A, #6E6A60",
 "jakarta/tile": "overlapping rows of small red-orange Indonesian clay roof tiles, straight horizontal rows, a few darker mossy tiles, colours #B5583A, #C96A42, #8F452E",
 "jakarta/corrugated": "corrugated metal sheets with straight vertical ridges in faded grey, green and rust, colours #9AA3A0, #6F8F7C, #A8664A",
 "miami/paint": "smooth bright white painted flat roofing membrane with faint square seams and pale grey patches, colours #F2EFE8, #E9E4D8, #D8D6CE",
 "miami/tile": "overlapping rows of pale orange barrel tiles running straight from top to bottom, colours #E0A07A, #D98C64, #F0C2A0",
}
ITEMS = {
 "tank_black": "one round black plastic water tank with a round lid", "tank_blue": "one round blue plastic water tank with a round lid",
 "tank_orange": "one round orange plastic water tank with a round lid", "ac": "one square light grey rooftop air conditioning unit with a round fan grille",
 "solar": "one rectangular array of six dark blue solar panels with thin silver frames", "pool": "one rectangular turquoise swimming pool with a white rim and two plain sun loungers",
 "laundry": "two parallel clothes lines with plain coloured laundry hanging flat", "plants": "a group of six terracotta flower pots with green leafy plants",
 "tarp": "one wrinkled rectangular blue tarpaulin held down by bricks", "dish": "one round white satellite dish on a short mast",
}

# The approved sample (24. 12. 2026): body s2403, ground and crown s2401.
HAVANA = ("painted flat vector illustration, travel poster style, flat colour fills with a little hand-painted wear, "
          "crisp edges, original artwork")
WEAR = "weathered plaster with a few flaked patches showing bare brick and soft grey stains"
SAMPLE_TOP_NEG = NEG + ", facade, window, door, wall elevation, chimney, objects, directional shadows"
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
 "havana/roof/concrete": (1024, 1024, SAMPLE_TOP_NEG,
    "seamless tileable texture, orthographic view looking straight down, of a flat Havana roof terrace: sun-bleached "
    "cream concrete and worn clay tiles in large square panels, thin joints, whitewashed patches, a few hairline "
    "cracks and grey rain stains, colours #D9CFBC, #C9BFA8, #C98F6B, uniform pattern filling the whole square"),
}


def emit(name, w, h, seeds, prompt, neg):
    for s in seeds:
        print(json.dumps({"name": f"{name}_s{s}", "w": w, "h": h, "seed": s, "model": "qwen", "prompt": prompt, "neg": neg}))


def main():
    what = sys.argv[1] if len(sys.argv) == 2 else ""
    if what == "havana_sample":
        for name, (w, h, neg, text) in SAMPLE.items():
            look = f"{NOSIGN}. {FLAT}" if neg is NEG else "flat even neutral lighting, no shadows, no text"
            emit(name, w, h, (2401, 2402, 2403), f"{text}. Style: {HAVANA}. {look}.", neg)
    elif what == "pilot":
        for key, (tint, subject, body, ground, crown) in PILOT.items():
            st, wall = STYLE[key.split("/")[0]], f"; {WALL}" if tint == "wall" else ""
            tail = f"Style: {st}. {NOSIGN}. {FLAT}."
            emit(f"{key}/body", 1024, 1024, (2411, 2412), f"{B} {subject}: {GRID}; {body}{wall}. {tail}", NEG)
            emit(f"{key}/ground", 1024, 512, (2411, 2412), f"{G} {subject}: exactly four equal bays; {ground}{wall}. {tail}", NEG)
            emit(f"{key}/crown", 1024, 512, (2411, 2412), f"{C} {subject}: {crown}{wall}; the picture ends exactly at the top edge of the building. {tail}", NEG)
    elif what == "roofs":
        for key, text in ROOFS.items():
            emit(f"{key.split('/')[0]}/roof/{key.split('/')[1]}", 1024, 1024, (2421, 2422),
                 f"seamless tileable flat surface pattern, a plain material swatch filling the whole square edge to edge: {text}. "
                 f"Orthographic flat texture seen exactly from the front, even neutral lighting, no shadows, no depth. Style: {STYLE[key.split('/')[0]]}.", TOP_NEG)
    elif what == "items":
        for key, text in ITEMS.items():
            emit(f"items/{key}", 1024, 1024, (2431, 2432),
                 f"game sprite seen exactly from directly above, bird's-eye plan view: {text}, centred, alone on a plain flat pure white background, "
                 "flat vector illustration, crisp edges, even light, no shadow, no text", TOP_NEG.replace("roof edge, parapet, ", ""))
    else:
        sys.exit(__doc__)


main()
