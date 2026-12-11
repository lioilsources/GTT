#!/usr/bin/env python3
"""GTT Havana (style I, colonial pastel and art deco): style board, 25 postcards, 8 photo spots and 3 souvenirs.
Prints JSONL for run_board.py. Ids = content/cities/havana/landmarks.yaml and spots.yaml (kind: photo|souvenir).
Original artwork, not a copy of any photo or poster; no readable text (no Spanish words, no letters, no numbers),
no logos, flags, political or state symbols, no murals, portraits or slogans and no brands (R10, X5, X7): the art
deco tower named descriptively, classic cars as fictional generic rounded 1950s-style cars without badges, brand
grilles or plates. Figures small, adult and featureless.
  python3 make_havana1.py style|postcards|photos|souvenirs
Batches: board s2101-2102, postcards s2111-2112, photos s2131-2132, souvenirs s2141-2142."""
import json, sys

I = ("flat vector illustration, travel poster style, flat solid color fills, no gradients, clean geometric "
     "shapes, crisp edges, gentle flattened perspective, sun-bleached pastel colors, original artwork")
I_TOP = ("flat solid color fills, clean flat vector game art seen from directly above, crisp clean shapes, "
         "no gradients, no outlines")
PAL = ("strictly limited palette: sun-faded pastel facades in turquoise, soft pink, canary yellow and mint green, "
       "weathered cream limestone, deep sea blue of the Caribbean, faded grey asphalt, terracotta roofs with white "
       "edges, palm green, small chrome silver accents")
NOSIGN = ("absolutely no text anywhere, no letters, no Spanish words, no numbers, no inscriptions, no signs with "
          "writing, no shop signs, no street name plates, no house numbers, no painted slogans, no murals, no "
          "portraits on walls, no billboards, no logos, no flags, no emblems, plain blank walls and blank lintels")
CLASSIC = ("fictional generic rounded 1950s-style classic cars with smooth plain bodies, plain chrome bumpers and "
           "a plain simple grille without any badge, no license plates")
NOCAR = "no cars, no taxis, no buses, no vehicles"
NEG = ("text, letters, words, spanish words, latin letters, numbers, digits, inscription, typography, caption, "
       "headline, title, glyphs, writing, signboard, shop sign, street name plate, house number, neon sign with "
       "letters, billboard, banner, advertisement, logo, brand name, car badge, car emblem, brand grille, hood "
       "ornament, license plate, rum brand, cigar band, watermark, signature, flag, flagpole, national flag, cuban "
       "flag, star symbol, emblem, coat of arms, political symbol, revolutionary imagery, mural, wall painting of a "
       "face, portrait on a facade, portrait of a leader, slogan, graffiti, statue of a person, soldier, police, "
       "military, weapon, gradient, airbrush, photo, photorealistic, 3d render, blurry, low quality, deformed, "
       "child, nsfw, mockup, printed caption, small print in the margin, artist signature, frame with text, border")
out = []


def job(name, w, h, seed, prompt, neg=NEG):
    out.append({"name": name, "w": w, "h": h, "seed": seed, "model": "qwen", "prompt": prompt, "neg": neg})


P = {
 "capitolio": "El Capitolio in Havana, a grand white limestone neoclassical building with a tall slender dome "
              "on a drum of columns, a wide flight of steps and a long colonnaded facade, royal palms in front",
 "gran_teatro": "the Gran Teatro de La Habana, an ornate neo-baroque white stone palace with corner towers "
                "crowned by small sculpted angels, arched loggias and carved balconies, on a sunny corner",
 "catedral": "the Havana Cathedral, a baroque church of weathered honey-coloured coral limestone with a curving "
             "wavy facade and two unequal bell towers, on a small cobbled square with colonial arcades",
 "plaza_de_armas": "the Plaza de Armas in Old Havana, a shady square with royal palms, ceiba trees and a small "
                   "fountain in the middle, surrounded by colonial stone palaces with arcades and wooden balconies, "
                   "book stalls with plain covers under the trees",
 "plaza_vieja": "the Plaza Vieja in Old Havana, a wide cobbled square ringed by colonial buildings painted in "
                "faded turquoise, pink, yellow and mint, with stained glass half-moon windows, wrought iron "
                "balconies and shady arcades, a small marble fountain in the middle",
 "real_fuerza": "the Castillo de la Real Fuerza, a squat star-shaped colonial stone fortress with a moat and a "
                "drawbridge, a slender round watchtower on one corner topped by a small bronze weathervane figure",
 "el_morro": "the Castillo del Morro, a massive pale stone fortress on a rocky headland at the mouth of Havana "
             "bay, a tall white and grey lighthouse rising from its walls, waves breaking on the rocks below",
 "la_cabana": "the Fortaleza de La Cabaña, long low pale stone fortress walls and bastions along a ridge above "
              "the bay, old bronze cannons on a rampart, the city across the water",
 "la_punta": "the Castillo de San Salvador de la Punta, a small low square stone fort with corner bastions at "
             "the start of the seafront, the bay entrance and the lighthouse on the far headland behind",
 "malecon": "the Malecón seafront in Havana, a long curving sea wall with waves splashing over it, a wide "
            "seaside avenue and a row of weathered pastel colonial buildings with arcades, a few small adult "
            "strollers on the wall",
 "paseo_del_prado": "the Paseo del Prado in Havana, a raised tree-lined promenade with a marble floor, stone "
                    "benches, ornate iron lamps and bronze lion statues on low pedestals, pastel buildings on "
                    "both sides",
 "hotel_nacional": "the Hotel Nacional in Havana, a large cream and terracotta 1930s building with two square "
                   "towers and red tiled roofs on a green hill above the sea, a long drive lined with royal palms",
 "plaza_de_la_revolucion": "a vast open empty square in Havana with wide pale stone paving and lawns, rows "
                           "of royal palms and ceiba trees at its edges, low completely plain modernist "
                           "buildings with blank facades far behind, no monument, no tower, no statue, open "
                           "blue sky",
 "bellas_artes": "the Museo de Bellas Artes in Havana, an elegant early 20th century white stone palace with "
                 "carved stone ornaments, arched windows and a small rooftop dome, plain blank facade",
 "torre_art_deco": "an art deco office tower in Old Havana, stepped like a ziggurat, clad in warm ochre and pink "
                   "stone with geometric relief bands in terracotta and green, a slim stepped crown with a small "
                   "plain figure-free finial, completely unbranded",
 "callejon_de_hamel": "a narrow colourful alley in Havana with abstract painted patterns of circles, waves and "
                      "stripes on the walls, sculptures made of old bathtubs and iron wheels, potted plants, "
                      "no faces, no figures painted on walls",
 "coppelia": "the Coppelia ice cream park in Havana, a futuristic 1960s round concrete pavilion on slender legs "
             "with a spider-like radiating roof and stained glass panels, among tall leafy trees",
 "escalinata": "the grand stone stairway of the University of Havana, a very wide flight of steps rising to a "
               "neoclassical columned portico, tropical trees on both sides, a few small adult students "
               "sitting on the steps",
 "parque_central": "the Parque Central in Havana, a square park with royal palms, ornate iron lamps, stone "
                   "benches and round flower beds, grand white hotel facades and the Capitolio dome behind, "
                   "no statue",
 "fuente_india": "the Fuente de la India in Havana, a white marble fountain with a seated female allegorical "
                 "figure holding a horn of plenty, four marble dolphins spouting water, "
                 "palm trees around",
 "barrio_chino_gate": "the ornamental gate of Havana's Chinatown, a traditional Chinese gateway arch with red "
                      "columns and a green glazed tile roof with curved eaves over a colonial street, the panel "
                      "on the gate completely blank",
 "santo_angel": "the Iglesia del Santo Ángel Custodio in Havana, a slender white neo-gothic church with a tall "
                "pointed spire and lacy pinnacles, on a small hill above narrow colonial streets",
 "lonja": "the Lonja del Comercio in Old Havana, a large early 20th century stone building with a tall corner "
          "dome topped by a small bronze winged figure, arched windows and rusticated walls",
 "estacion_central": "the Estación Central in Havana, a Spanish colonial revival railway station with two tall "
                     "towers in red brick and cream stone, arched windows and an arched entrance, no clock "
                     "numerals",
 "torreon_chorrera": "the Torreón de La Chorrera, a small square colonial stone watchtower on the rocky shore "
                     "at the mouth of the Almendares river, sea waves and a few palms",
}
PHOTO = {
 "photo_morro_from_punta": "the stone fortress with a tall lighthouse on a rocky headland across the narrow "
                           "mouth of a bay, calm blue water, a low stone sea wall in the foreground",
 "photo_malecon_waves": "big white sea waves splashing high over a long curving stone sea wall, spray in the "
                        "sunlight, a few faded pastel buildings along the seafront avenue behind",
 "photo_city_from_cabana": "a low old colonial city seen across a bay from a fortress rampart, domes, bell "
                           "towers and pastel rooftops along the water",
 "photo_classic_cars_prado": f"a row of shiny {CLASSIC}, painted in pink, turquoise, red and cream, parked in "
                             "front of a white domed neoclassical capitol building with royal palms",
 "photo_pastel_facades": "a row of colonial buildings painted in faded turquoise, pink, yellow and mint with "
                         "stained glass half-moon windows, wrought iron balconies and arcades on a cobbled square",
 "photo_centro_balconies": "a narrow street of old crumbling colonial buildings with many small wrought iron "
                           "balconies, potted plants and laundry drying, peeling pastel paint",
 "photo_malecon_vedado": "a long curving seafront sea wall and avenue at sunset bending along the coast towards "
                         "a district of low towers, the sea glowing orange and blue",
 "photo_almendares_mouth": "a calm green river mouth meeting the sea, a small square colonial stone watchtower "
                           "on the rocky shore, mangroves and palm trees",
}
A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, "
     "clean geometric shapes, no gradients, crisp edges")
NEG_S = ("text, letters, words, inscription, lettering, typography, sign, label, sticker, cigar band, logo, "
         "brand name, rum brand, watermark, signature, price tag, photo, photorealistic, blurry, low quality, "
         "multiple objects, hands, people, table, shelf, cast shadow, background scenery, flag, star symbol, "
         "emblem, political symbol, portrait, face, weapon")
SOUV = {
 "souvenir_almacenes": "a single small hand-carved wooden model of a fictional rounded 1950s-style classic car "
                       "painted glossy turquoise with plain silver bumpers and a plain grille, no badge, no plate",
 "souvenir_cigar_box": "a single open Spanish hand fan with thin wooden ribs and a pleated fabric leaf painted "
                       "with simple pink and red hibiscus flowers on cream",
 "souvenir_hamel": "a pair of small wooden maracas with round gourd heads painted in bright yellow, turquoise "
                   "and red stripes and dots, plain wooden handles",
}
mode = sys.argv[1]
if mode == "style":
    for s in (2101, 2102):
        job(f"styleboard/havana/intersection_s{s}", 1088, 1920, s,
            "orthographic top-down view looking straight down at a Havana street intersection in bright sunlight, "
            "faded grey asphalt, yellow centre lines, white zebra crossings, cream limestone sidewalks, small "
            f"{CLASSIC} seen from directly above driving on the right, tiny adult pedestrians from above, flat "
            "roof terraces of low colonial buildings in terracotta with white parapet edges, facades in faded "
            "turquoise, pink, canary yellow and mint, a few palm trees, light from the top-left, short hard "
            f"shadows toward bottom-right. Style: {I_TOP}, {PAL}. {NOSIGN}.")
    for s in (2101, 2102):
        job(f"styleboard/havana/postcard_s{s}", 1088, 1360, s,
            f"illustrated travel postcard of {P['capitolio']} in Havana on a sunny afternoon, two {CLASSIC} "
            "parked in front, vertical composition, full bleed illustration, the landmark is the main subject. "
            f"Style: {I}, {PAL}. {NOSIGN}.")
elif mode == "postcards":
    for k, v in P.items():
        for s in (2111, 2112):
            job(f"postcards/havana/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Havana in warm late afternoon sun, vertical composition, "
                f"full bleed illustration, the landmark is the main subject, any cars are {CLASSIC}. "
                f"Style: {I}, {PAL}. {NOSIGN}.")
elif mode == "photos":
    for k, v in PHOTO.items():
        cars = k == "photo_classic_cars_prado"
        for s in (2131, 2132):
            job(f"photos/havana/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {v} in Havana in warm late afternoon sun, vertical composition, full "
                f"bleed illustration, calm and uncluttered. Style: {I}, {PAL}. {NOSIGN}"
                + ("." if cars else f", {NOCAR}."),
                NEG if cars else NEG + ", car, taxi, bus, vehicle")
elif mode == "fix1":
    # Review of b1 (2026-12-11): the same mint car in nearly every postcard, small flags on roofs and poles,
    # readable names on facades. Re-render without cars, flags or signs (seeds 2121-2122, 2133-2134).
    NOFLAG = ("no flags, no flagpoles, no banners, no pennants on roofs or towers, blank facades without any "
              "names or plaques, no signboards")
    NEGF = NEG + ", car, taxi, bus, vehicle, flag, flagpole, pennant, banner, plaque, name on the facade, frame, border"
    for k in ("bellas_artes", "callejon_de_hamel", "capitolio", "el_morro", "escalinata", "parque_central",
              "real_fuerza", "torreon_chorrera"):
        for s in (2121, 2122):
            job(f"postcards/havana/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {P[k]} in Havana in warm late afternoon sun, vertical composition, "
                f"full bleed illustration edge to edge, the landmark is the main subject, empty street. "
                f"Style: {I}, {PAL}. {NOSIGN}, {NOCAR}, {NOFLAG}.", NEGF)
    for k in ("photo_centro_balconies", "photo_city_from_cabana", "photo_classic_cars_prado"):
        cars = k == "photo_classic_cars_prado"
        for s in (2133, 2134):
            job(f"photos/havana/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {PHOTO[k]} in Havana in warm late afternoon sun, vertical composition, "
                f"full bleed illustration edge to edge, calm and uncluttered. Style: {I}, {PAL}. {NOSIGN}, {NOFLAG}"
                + ("." if cars else f", {NOCAR}."),
                (NEG if cars else NEG + ", car, taxi, bus, vehicle") + ", flag, flagpole, pennant, banner, plaque")
elif mode == "souvenirs":
    for k, v in SOUV.items():
        for s in (2141, 2142):
            job(f"souvenirs/{k}_s{s}", 1024, 1024, s,
                f"a single souvenir object: {v}, seen from the front, centered, filling most of the frame, isolated "
                f"on a plain flat white background. Style: {A}, warm cheerful colors. Absolutely no text, no "
                "letters, no logos.", NEG_S)
for j in out:
    print(json.dumps(j, ensure_ascii=False))
