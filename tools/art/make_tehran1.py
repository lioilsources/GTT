#!/usr/bin/env python3
"""GTT Tehran (style N, Persian tile and turquoise): style board, 25 postcards, 8 photo spots and 3 souvenirs.
Prints JSONL for run_board.py. Ids = content/cities/tehran/landmarks.yaml and spots.yaml (kind: photo|souvenir).
Original artwork, not a copy of any photo or poster; no readable text (no Persian or Arabic script, no
calligraphy, no Latin letters, no numbers): tile bands and portals carry only abstract geometric and floral
arabesque patterns, never inscriptions. No flags, emblems, murals, portraits or posters of people, no slogans and
no political, religious-political, government or military imagery, no brands (R10, X5, X7): the mosque and the
cathedral appear only as architecture, the poet's square without its statue. Figures small, adult and
featureless.
  python3 make_tehran1.py style|postcards|photos|souvenirs
Batches: board s2601-2602, postcards s2611-2612, photos s2631-2632, souvenirs s2641-2642."""
import json, sys

N = ("flat vector illustration, travel poster style inspired by Persian tilework, flat solid color fills, no "
     "gradients, clean geometric shapes, crisp edges, gentle flattened perspective, abstract geometric and floral "
     "arabesque tile patterns as decoration, original artwork")
N_TOP = ("flat solid color fills, clean flat vector game art seen from directly above, crisp clean shapes, "
         "no gradients, no outlines")
PAL = ("strictly limited palette: sandy beige and sun-dried clay earth, dusty warm grey asphalt, brick and sand "
       "facades, turquoise and deep lapis blue tile accents, saffron yellow, pomegranate red used for small "
       "accents, plane tree green, turquoise pool water, pale flat roofs, shadows in deep lapis blue")
NOSIGN = ("absolutely no text anywhere, no letters, no Persian script, no Arabic script, no calligraphy, no "
          "inscriptions, tile bands and friezes only with abstract geometric and floral patterns, no shop signs, "
          "no street name plates, no house numbers, no billboards, no banners, no posters, no murals, no "
          "portraits on walls, no slogans, no logos, no flags, no flagpoles, no emblems, plain blank walls")
CARS = ("small generic modern compact cars with plain smooth bodies, no badges, no license plates, a few plain "
        "pale yellow and green taxis without roof signs")
NOCAR = "no cars, no taxis, no buses, no vehicles"
NEG = ("text, letters, words, persian script, farsi, arabic script, arabic calligraphy, nastaliq, kufic, "
       "calligraphy, calligraphic tile band, inscription frieze, tile inscription, latin letters, numbers, digits, "
       "inscription, typography, caption, headline, title, glyphs, writing, signboard, shop sign, street name "
       "plate, house number, billboard, banner, poster, advertisement, logo, brand name, car badge, license plate, "
       "watermark, signature, flag, flagpole, national flag, iranian flag, tricolor, emblem, coat of arms, lion and "
       "sun, political symbol, religious symbol, mural, wall painting of a face, portrait on a facade, portrait of a "
       "leader, poster of a person, slogan, graffiti, statue of a person, government building, soldier, police, "
       "military, weapon, chador, black chador, veiled figure, gradient, airbrush, photo, photorealistic, 3d render, "
       "blurry, low quality, deformed, child, nsfw, mockup, printed caption, small print in the margin, artist "
       "signature, frame with text, border")
out = []


def job(name, w, h, seed, prompt, neg=NEG):
    out.append({"name": name, "w": w, "h": h, "seed": seed, "model": "qwen", "prompt": prompt, "neg": neg})


P = {
 "azadi_tower": "the Azadi Tower, a tall white marble monument shaped like an inverted Y, with a great pointed "
                "arch at its base rising into a slender tapering crown with small turquoise tile panels, standing "
                "alone in the middle of a vast oval square with lawns and fountains, plain bare surroundings",
 "university_tehran_gate": "the modernist University of Tehran gate on a busy tree-lined avenue, two tall curved "
                           "concrete shells leaning toward each other like an open book above the entrance, behind "
                           "it green trees, completely blank surfaces",
 "laleh_park": "Laleh Park, wide green lawns, tall plane trees and pines, a round pond with a fountain, winding "
               "paths and benches, modern low museum buildings among the trees, the snowy Alborz mountains far "
               "behind",
 "carpet_museum": "the Carpet Museum of Iran, a modern low building whose facade is wrapped in a white concrete "
                  "lattice of slender vertical fins that curve outward like the frame of a carpet loom, set in a "
                  "garden with trees",
 "contemporary_art_museum": "the Museum of Contemporary Art in a park, a low modern building of beige concrete "
                            "with stepped volumes topped by tall square windcatcher towers, a sculpture garden of "
                            "abstract geometric shapes in front",
 "daneshjoo_park": "Daneshjoo Park, a small leafy city park with tall plane trees, paved paths, benches and a "
                   "small fountain, a round modern theater building visible through the trees",
 "city_theater_tehran": "the City Theater, a round cylindrical modern building ringed by a colonnade of tall slim "
                        "columns, crowned by a band of turquoise and lapis geometric tilework, set among plane "
                        "trees and fountains",
 "valiasr_street": "Valiasr Street, a long straight avenue under a high green tunnel of huge old plane trees "
                   "lining both sides, narrow stone water channels running along the curbs, low shopfronts with "
                   "plain blank awnings, the snowy Alborz mountains at the end of the street",
 "artists_forum": "the Iranian Artists Forum, a low modern brick building with long horizontal windows and a wide "
                  "terrace café set in a green park with plane trees, abstract sculptures on the lawn",
 "saint_sarkis": "Saint Sarkis Cathedral, an Armenian church of pale grey and cream stone with a tall drum and a "
                 "pointed conical dome, an open arched bell tower at the front, tall narrow arched windows, a "
                 "small courtyard with trees",
 "tabiat_bridge": "the Tabiat Bridge, a long curving three-level pedestrian bridge with a slender steel frame on "
                  "tree-like branching columns, spanning between two green hilly parks over a wide highway, the "
                  "snowy Alborz mountains behind, a few small adult walkers on the deck",
 "ferdowsi_square": "Ferdowsi Square, a round square with a circular lawn and a fountain at its centre, old four "
                    "and five storey brick and stone buildings with balconies around it, plane trees",
 "lalehzar_street": "Lalehzar Street, a narrow old shopping street of early twentieth century brick and stucco "
                    "facades with arched windows and wrought iron balconies, shop windows glowing with hanging "
                    "chandeliers and lamps, plain blank shopfronts",
 "negarestan_garden": "Negarestan Garden, a walled Persian garden with a long rectangular turquoise pool, "
                      "symmetric rows of cypress and plane trees, a small octagonal brick pavilion with a tiled "
                      "portal of geometric patterns",
 "sepahsalar_mosque": "the Sepahsalar Mosque seen as architecture, a large courtyard with a long reflecting pool "
                      "facing a tall arched portal and a big turquoise tiled dome flanked by slender minarets, "
                      "every tile surface covered only with abstract geometric and floral patterns in turquoise, "
                      "lapis and saffron",
 "masoudieh_palace": "the Masoudieh Palace, a nineteenth century Persian mansion of buff brick with tall arched "
                     "windows and a wooden columned veranda, tile panels of flowers and geometric stars, a garden "
                     "courtyard with a pool and tall plane trees",
 "abgineh_museum": "the Glassware and Ceramic Museum, an elegant two-storey mansion of buff brick and white "
                   "stucco with ornate carved wooden window frames and a pillared entrance porch, a garden of "
                   "pines in front",
 "national_museum_iran": "the National Museum of Iran, a monumental building of red-brown brick with a huge "
                         "central brick arch portal in ancient Persian style, a paved forecourt with plane trees",
 "bagh_e_melli_gate": "the Bagh-e Melli Gate, a tall ornate nineteenth century Persian gateway with a large "
                      "central arch and slender columns, its facade covered in turquoise, lapis and white tiles "
                      "with abstract geometric star and floral patterns only, a tree-lined street in front",
 "hasan_abad_square": "Hasan Abad Square, a round square framed by four identical cream stone buildings with "
                      "arcades on the ground floor and a small dome on each corner, a fountain in the middle",
 "toopkhaneh_square": "Toopkhaneh Square, a wide old square with a large round fountain pool, low cream and brick "
                      "buildings with arcades around it, plane trees",
 "golestan_palace": "the Golestan Palace, a royal garden with a long turquoise pool and rows of trees facing a "
                    "low palace facade covered in bright tiles of flowers, birds and geometric stars, a pillared "
                    "open veranda and mirror-work in the arches",
 "shams_ol_emareh": "the Shams-ol-Emareh, a tall slender nineteenth century tiled tower of several storeys with "
                    "arched balconies, two small open cupolas on top and a plain clock face with simple marks and "
                    "no numerals, every surface in turquoise, yellow and white floral tiles",
 "sabzeh_meydan": "Sabzeh Meydan, a small busy square at the entrance of the old bazaar, low brick arcades and a "
                  "vaulted gateway, stacks of rugs and baskets of spices, a few small adult shoppers",
 "grand_bazaar_tehran": "inside the Grand Bazaar of Tehran, a long vaulted brick lane with a row of small domes "
                        "and round skylights letting in beams of light, shop alcoves full of rolled carpets, copper "
                        "pots and bags of spices, a few small adult shoppers, no shop signs",
}
PHOTO = {
 "photo_azadi_tower": "a tall white marble monument shaped like an inverted Y with a great pointed arch, rising "
                      "above a wide oval green square under a big clear sky, seen from down a long avenue",
 "photo_golestan_tiles": "tall tiled palace towers and facades seen across a garden pool, walls covered in "
                         "turquoise, yellow and white floral tiles, reflected in the still water",
 "photo_bazaar_lanes": "a long vaulted brick bazaar lane with a row of small domes and round skylights casting "
                       "beams of light onto rolled carpets and copper pots",
 "photo_valiasr_planes": "a long straight avenue under a high green tunnel of huge old plane trees, narrow stone "
                         "water channels along the curbs, dappled sunlight on the pavement",
 "photo_tabiat_bridge": "a long curving multi-level pedestrian bridge with a slender steel frame on tree-like "
                        "columns, spanning between two green hills, mountains behind",
 "photo_alborz": "a wide view over green park hills and low city roofs to a long range of high snow-capped "
                 "mountains under a clear blue sky",
 "photo_sepahsalar": "two slender tiled minarets and a turquoise dome rising above a courtyard with a long "
                     "reflecting pool, tiles only with abstract geometric patterns",
 "photo_university_gate": "a modernist gate of two tall curved concrete shells leaning toward each other like an "
                          "open book above an entrance, green trees behind, blank surfaces",
}
A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, "
     "clean geometric shapes, no gradients, crisp edges")
NEG_S = ("text, letters, words, persian script, arabic script, calligraphy, inscription, lettering, typography, "
         "sign, label, sticker, logo, brand name, watermark, signature, price tag, photo, photorealistic, blurry, "
         "low quality, multiple objects, hands, people, face, portrait, table, shelf, cast shadow, background "
         "scenery, flag, emblem, political symbol, religious symbol, weapon")
SOUV = {
 "souvenir_carpet_bazaar": "a single small hand-knotted Persian rug laid flat and seen from above, deep "
                           "pomegranate red field with a central lapis blue medallion, floral corner pieces and a "
                           "patterned border, short cream fringes at both ends",
 "souvenir_miniature_ferdowsi": "a single small Persian miniature painting in a gilded frame showing a "
                                "nightingale on a flowering rose branch in a garden, fine turquoise and gold "
                                "floral margin, no people",
 "souvenir_turquoise_manouchehri": "a single small round enamel plate standing upright, bright turquoise blue "
                                   "with fine white, gold and lapis floral and bird patterns",
}
mode = sys.argv[1]
if mode == "style":
    for s in (2601, 2602):
        job(f"styleboard/tehran/intersection_s{s}", 1088, 1920, s,
            "orthographic top-down view looking straight down at a Tehran street intersection in bright dry "
            "sunlight, dusty warm grey asphalt, saffron yellow centre lines, white zebra crossings, sandy beige "
            f"paved sidewalks with narrow stone water channels along the curbs, {CARS} seen from directly above "
            "driving on the right, tiny adult pedestrians from above, pale flat roofs of brick and sand coloured "
            "buildings with small turquoise tile accents, a courtyard with a turquoise pool, rows of green plane "
            "trees, light from the top-left, short hard shadows in lapis blue toward bottom-right. "
            f"Style: {N_TOP}, {PAL}. {NOSIGN}.")
    for s in (2601, 2602):
        job(f"styleboard/tehran/postcard_s{s}", 1088, 1360, s,
            f"illustrated travel postcard of {P['shams_ol_emareh']} in Tehran on a clear afternoon, a garden pool "
            "in front, vertical composition, full bleed illustration, the landmark is the main subject. "
            f"Style: {N}, {PAL}. {NOSIGN}.")
elif mode == "postcards":
    for k, v in P.items():
        for s in (2611, 2612):
            job(f"postcards/tehran/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Tehran in warm late afternoon sun, vertical composition, "
                f"full bleed illustration edge to edge, the landmark is the main subject, empty street. "
                f"Style: {N}, {PAL}. {NOSIGN}, {NOCAR}, no flags, no flagpoles, no banners.",
                NEG + ", car, taxi, bus, vehicle, flag, flagpole, banner, frame, border")
elif mode == "photos":
    for k, v in PHOTO.items():
        for s in (2631, 2632):
            job(f"photos/tehran/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {v} in Tehran in warm late afternoon sun, vertical composition, full "
                f"bleed illustration, calm and uncluttered. Style: {N}, {PAL}. {NOSIGN}, {NOCAR}.",
                NEG + ", car, taxi, bus, vehicle")
elif mode == "fix1":
    # Review of b4 (2026-12-11): ornamental tile frames around the picture, script-like bands and shop signs,
    # flags on roofs. Re-render with a plain travel-poster style, tiles only as abstract star and flower
    # patterns on the buildings (seeds 2621-2622, 2633-2634).
    N2 = N.replace("travel poster style inspired by Persian tilework", "travel poster style")
    CLEAN = ("full bleed illustration edge to edge with no border and no ornamental frame around the picture, "
             "tiles only as abstract geometric star and flower patterns, no inscription bands, no calligraphy, "
             "no shop signs, plain blank shopfronts, no flags, no flagpoles, no banners")
    NEGF = (NEG + ", car, taxi, bus, vehicle, flag, flagpole, banner, frame, border, ornamental frame, tile border "
            "around the picture, inscription band, calligraphy frieze, shop sign, signboard, lettering")
    for k in ("azadi_tower", "bagh_e_melli_gate", "city_theater_tehran", "contemporary_art_museum", "daneshjoo_park",
              "ferdowsi_square", "golestan_palace", "grand_bazaar_tehran", "laleh_park", "lalehzar_street",
              "national_museum_iran", "sabzeh_meydan", "saint_sarkis", "shams_ol_emareh", "toopkhaneh_square",
              "valiasr_street"):
        for s in (2621, 2622):
            job(f"postcards/tehran/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {P[k]} in Tehran in warm late afternoon sun, vertical composition, "
                f"the landmark is the main subject, empty street. Style: {N2}, {PAL}. {CLEAN}. {NOSIGN}, {NOCAR}.",
                NEGF)
    for k in ("photo_golestan_tiles", "photo_tabiat_bridge"):
        for s in (2633, 2634):
            job(f"photos/tehran/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {PHOTO[k]} in Tehran in warm late afternoon sun, vertical composition, "
                f"calm and uncluttered. Style: {N2}, {PAL}. {CLEAN}. {NOSIGN}, {NOCAR}.", NEGF)
elif mode == "fix2":
    # fix1 brought ornamental tile frames on nearly every card, script and flags stayed: the city name and the
    # tile cue pull them in. fix2 drops "Tehran" and every tile/Persian word from the prompt (seeds 2623-2624).
    import re as _re
    def plain(v):
        v = _re.sub(r"(?i)\b(tehran|persian|iranian|tile[sd]?|tilework|calligraph\w*|inscription\w*|arabesque\w*)\b", "", v)
        return _re.sub(r"\s+", " ", v).strip(" ,")
    S2 = ("flat vector illustration, mid-century travel poster, flat solid color fills, clean geometric shapes, "
          "crisp edges, simple plain surfaces")
    CLEAN = ("one single picture filling the whole canvas edge to edge, no border, no frame, no margin, no flags, "
             "no flagpoles, no signs, no text, plain blank walls and shopfronts, empty clear sky")
    NEGF = (NEG + ", car, vehicle, flag, flagpole, banner, frame, border, margin, ornamental frame, decorative border, "
            "tile border, mosaic frame, inscription band, calligraphy, shop sign, signboard, lettering, persian script, "
            "arabic script")
    for k in ("azadi_tower", "bagh_e_melli_gate", "city_theater_tehran", "contemporary_art_museum", "daneshjoo_park",
              "ferdowsi_square", "golestan_palace", "grand_bazaar_tehran", "laleh_park", "lalehzar_street",
              "national_museum_iran", "sabzeh_meydan", "saint_sarkis", "shams_ol_emareh", "toopkhaneh_square",
              "valiasr_street"):
        for s in (2623, 2624):
            job(f"postcards/tehran/{k}_s{s}", 1088, 1360, s,
                f"{CLEAN}. A sunny illustration of {plain(P[k])}, warm late afternoon light, vertical composition. "
                f"Style: {S2}, {plain(PAL)}.", NEGF)
    for k in ("photo_golestan_tiles", "photo_tabiat_bridge"):
        for s in (2635, 2636):
            job(f"photos/tehran/{k}_s{s}", 1088, 1360, s,
                f"{CLEAN}. A calm sunny view of {plain(PHOTO[k])}, vertical composition. Style: {S2}, {plain(PAL)}.", NEGF)
elif mode == "fix3":
    # fix2 lost the frames and the script, but naming "no flags, no border" in the positive prompt still drew
    # flags: fix3 keeps fix2's plain descriptions and puts every unwanted thing only in the negative prompt
    # (seeds 2625-2626, 2637-2638).
    import re as _re
    def plain(v):
        v = _re.sub(r"(?i)\b(tehran|persian|iranian|tile[sd]?|tilework|calligraph\w*|inscription\w*|arabesque\w*)\b", "", v)
        v = _re.sub(r"(?i),?\s*\bno [^,.]*", "", v)
        return _re.sub(r"\s+", " ", v).strip(" ,")
    S2 = ("flat vector illustration, mid-century travel poster, flat solid color fills, clean geometric shapes, "
          "crisp edges, simple plain surfaces")
    NEGF = (NEG + ", car, vehicle, flag, national flag, flagpole, pennant, banner, frame, border, margin, ornamental "
            "frame, decorative border, tile border, inscription band, calligraphy, shop sign, signboard, lettering, "
            "name on the facade, persian script, arabic script")
    for k in ("azadi_tower", "bagh_e_melli_gate", "city_theater_tehran", "contemporary_art_museum", "daneshjoo_park",
              "ferdowsi_square", "golestan_palace", "grand_bazaar_tehran", "laleh_park", "lalehzar_street",
              "national_museum_iran", "sabzeh_meydan", "saint_sarkis", "shams_ol_emareh", "toopkhaneh_square",
              "valiasr_street"):
        for s in (2625, 2626):
            job(f"postcards/tehran/{k}_s{s}", 1088, 1360, s,
                f"A sunny full bleed illustration of {plain(P[k])}, warm late afternoon light, clear empty blue sky, "
                f"vertical composition, a few small adult people walking. Style: {S2}, {plain(PAL)}.", NEGF)
    for k in ("photo_golestan_tiles", "photo_tabiat_bridge"):
        for s in (2637, 2638):
            job(f"photos/tehran/{k}_s{s}", 1088, 1360, s,
                f"A calm sunny full bleed view of {plain(PHOTO[k])}, clear empty blue sky, vertical composition. "
                f"Style: {S2}, {plain(PAL)}.", NEGF)
elif mode == "souvenirs":
    for k, v in SOUV.items():
        for s in (2641, 2642):
            job(f"souvenirs/{k}_s{s}", 1024, 1024, s,
                f"a single souvenir object: {v}, seen from the front, centered, filling most of the frame, isolated "
                f"on a plain flat white background. Style: {A}, warm cheerful colors. Absolutely no text, no "
                "letters, no Persian script, no calligraphy, no logos.", NEG_S)
for j in out:
    print(json.dumps(j, ensure_ascii=False))
