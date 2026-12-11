#!/usr/bin/env python3
"""GTT Buenos Aires (style P, tango and filete porteño): style board, 25 postcards, 8 photo spots and 3 souvenirs.
Prints JSONL for run_board.py. Ids = content/cities/buenosaires/landmarks.yaml and spots.yaml (kind: photo|souvenir).
Original artwork, not a copy of any photo or poster; no readable text (no Latin letters, no street name plates,
no Subte logos, no shop or café signs), no logos, flags, political or state symbols and no brands (R10).
Filete porteño ornaments only as abstract colorful scrolls, leaves and lines, never with lettering (real filete
always carries words). No football club colors or crests: La Bombonera is a generic stadium, its blue and yellow
only as an abstract painted pattern on the architecture. No political murals, no portraits of real people.
Figures small, adult and featureless.
  python3 make_buenosaires1.py style|postcards|photos|souvenirs
Batches: board s2801-2802, postcards s2811-2812, photos s2831-2832, souvenirs s2841-2842."""
import json, sys

P_STYLE = ("flat vector illustration, travel poster style, flat solid color fills, no gradients, clean geometric "
           "shapes, crisp edges, gentle flattened perspective, thin decorative ornamental scroll lines in the "
           "spirit of filete porteño used only as abstract curls and leaves, original artwork")
P_TOP = ("flat solid color fills, clean flat vector game art seen from directly above, crisp clean shapes, "
         "no gradients, no outlines")
PAL = ("strictly limited palette: warm cream plaster and pale Parisian limestone, warm ochre ground, muddy "
       "lion-brown river water, dark ochre asphalt with filete yellow lines, accents of cobalt blue, tomato red, "
       "sunflower yellow and bottle green like painted tin houses, jacaranda purple blossoms, slate grey mansard "
       "roofs, verdigris green copper domes, soft gold details")
NOSIGN = ("absolutely no text anywhere, no letters, no numbers, no inscriptions, no street name plates, no signs "
          "with writing, no shop signs, no café signs, no metro signs, no theatre marquee letters, ornaments only "
          "as abstract scrolls without any words, no billboards, no posters, no murals with faces, no logos, no "
          "flags, no emblems, plain blank walls")
NOCAR = "no cars, no taxis, no buses, no vehicles"
NEG = ("text, letters, words, latin letters, numbers, digits, inscription, typography, caption, headline, title, "
       "glyphs, writing, lettering, calligraphy, filete lettering, ribbon banner with words, street sign, street "
       "name plate, signboard, shop sign, café sign, metro logo, subway sign, marquee letters, neon sign with "
       "letters, billboard, banner, poster, advertisement, graffiti, political mural, portrait mural, face mural, "
       "logo, brand name, company name, watermark, signature, license plate, flag, flagpole, national flag, "
       "argentine flag, sun emblem, emblem, coat of arms, political symbol, portrait of a leader, statue of a "
       "leader, football club crest, team colors, football jersey, soldier, police, weapon, gradient, airbrush, "
       "photo, photorealistic, 3d render, blurry, low quality, deformed, child, nsfw, mockup, printed caption, "
       "small print in the margin, artist signature, frame with text, border")
out = []


def job(name, w, h, seed, prompt, neg=NEG):
    out.append({"name": name, "w": w, "h": h, "seed": seed, "model": "qwen", "prompt": prompt, "neg": neg})


P = {
 "obelisco_ba": "the tall white Obelisco of Buenos Aires, a slender plain white stone obelisk with a small pointed "
                "top standing in the middle of an enormously wide avenue, rows of jacaranda trees in purple bloom "
                "and cream Beaux-Arts buildings around it, the obelisk completely blank without any inscription",
 "teatro_colon": "the Teatro Colón opera house, a grand cream stone Italian Renaissance and French style building "
                 "with tall arched windows, a columned entrance loggia, ornate balustrades and slate grey mansard "
                 "roofs with small domes, a plain blank frieze, palm and jacaranda trees in front",
 "plaza_de_mayo": "the Plaza de Mayo, a wide formal square with tall palm trees, flower beds and paved paths "
                  "around a small slender white stone obelisk-like column, cream colonial and Beaux-Arts "
                  "buildings around the square, small adult pedestrians and pigeons, bare flagpole-free rooftops",
 "catedral_metropolitana_ba": "the Catedral Metropolitana of Buenos Aires, a cream neoclassical building that "
                              "looks like a Greek temple, a row of twelve tall Corinthian columns under a wide "
                              "triangular pediment with plain low relief figures, a green copper dome behind",
 "cabildo_ba": "the Cabildo of Buenos Aires, a long low white colonial building with two storeys of round "
               "arched arcades, small iron balconies, terracotta tiled roofs and a small square bell tower in the "
               "middle with a plain round clock face with simple marks and no numerals",
 "palacio_barolo": "the Palacio Barolo, a tall eclectic cream stone office tower rising in stepped tiers, with "
                   "ornate balconies and a domed lighthouse-like top crowned by a glowing lantern, on a broad "
                   "avenue with old street lamps and plane trees",
 "plaza_del_congreso": "the Plaza del Congreso, a long park square with lawns, plane and jacaranda trees, a large "
                       "fountain of bronze figures with horses splashing in a basin of water and a long "
                       "reflecting pool, a distant green copper dome on the skyline, small adult pedestrians",
 "plaza_lavalle": "the Plaza Lavalle, a leafy square with big old tipa trees and jacarandas, benches and paths, "
                  "the side of a grand cream opera house and tall Beaux-Arts buildings around it",
 "caminito": "Caminito in La Boca, a short crooked pedestrian lane lined with old corrugated tin and wooden "
             "houses painted in patches of cobalt blue, tomato red, sunflower yellow and bottle green, iron "
             "balconies with potted plants, laundry lines, a pair of small adult tango dancers on the cobbles, "
             "abstract filete scroll ornaments without words on a door frame",
 "la_bombonera": "a large steep stadium in La Boca seen from the street, tall vertical stands like a box of "
                 "chocolates, its plain concrete walls painted in broad abstract stripes of blue and yellow, "
                 "absolutely no crest, no emblem, no letters, old painted tin houses in front, a generic "
                 "neighbourhood stadium",
 "puente_de_la_mujer": "the Puente de la Mujer in Puerto Madero, a sleek white pedestrian swing bridge over a "
                       "calm dock basin with a single tall slanted white mast like a needle and fanned white "
                       "cables, red brick warehouses with cranes and modern glass towers behind",
 "diques_puerto_madero": "the docks of Puerto Madero, long calm rectangular dock basins lined with restored red "
                         "brick warehouses with small balconies, old red harbour cranes along the quays, plane "
                         "trees and modern glass towers behind, an old three-masted sailing ship moored",
 "reserva_ecologica": "the Costanera Sur ecological reserve, wild green marshes with tall reeds and pampas grass, "
                      "lagoons with waterbirds, a gravel path and a few small adult walkers, the wide muddy brown "
                      "Río de la Plata on one side and a distant city skyline on the other",
 "mercado_san_telmo": "the San Telmo market hall, an old covered market with a wrought iron frame painted green, "
                      "a glazed roof letting in warm light, stalls with fruit, antiques and old furniture, small "
                      "adult shoppers, nothing labelled",
 "plaza_dorrego": "Plaza Dorrego in San Telmo, a small cobblestone square under big shady trees, café tables "
                  "with umbrellas, an antique fair with stalls of old siphon bottles and lamps, a pair of small "
                  "adult tango dancers, old colonial houses with iron balconies around",
 "plaza_san_martin_ba": "the Plaza San Martín, a large hilly park with huge old ombú and rubber trees, sloping "
                        "lawns, curved paths and benches, an ornate French style palace and tall towers on the "
                        "edge, small adult strollers, no statue",
 "torre_monumental": "the Torre Monumental, an English style red brick and white stone clock tower with a green "
                     "copper cupola, plain round clock faces with simple marks and no numerals, standing in a "
                     "small plaza near a big railway station with palm trees",
 "edificio_kavanagh": "the Edificio Kavanagh, a tall cream Art Deco skyscraper rising in setback stepped tiers "
                      "like a ship's prow, plain smooth walls and rows of windows, over a leafy hilly park with "
                      "jacaranda trees",
 "galerias_pacifico": "the Galerías Pacífico, a grand cream Beaux-Arts building with arched entrances and a "
                      "central glass dome, inside a painted dome ceiling with abstract swirling colorful figures "
                      "and clouds, completely plain storefronts without names",
 "cementerio_recoleta": "the Recoleta Cemetery, narrow paved alleys between rows of ornate marble and granite "
                        "mausoleums like tiny temples with domes, columns and small sculpted angels, a cat on a "
                        "step, tall cypress trees, quiet and dignified, no names on the tombs",
 "basilica_del_pilar": "the Basílica del Pilar, a small white colonial church with a plain facade, a single bell "
                       "tower with a blue and white tiled dome, a palm tree and a sloping lawn in front, big old "
                       "rubber trees around",
 "floralis_generica": "the Floralis Genérica, a huge giant steel and aluminium flower sculpture with six tall "
                      "silver petals opening toward the sky, standing in a round reflecting pool in a wide green "
                      "park, the sky reflected in the shiny petals",
 "museo_bellas_artes_ba": "the national fine arts museum of Buenos Aires, a long low dusty rose brick-red "
                          "neoclassical building with a columned portico and a plain blank frieze, a wide green "
                          "park with jacaranda trees in front",
 "palacio_aguas_corrientes": "the Palacio de Aguas Corrientes, a palace-like water works building covered in "
                             "thousands of glazed terracotta tiles in cream, ochre and red, ornate mansard roofs "
                             "in green and slate with small towers, filling a whole city block, trees in front",
 "teatro_grand_splendid": "the old Teatro Grand Splendid, an elegant cream Belle Époque theatre facade with a "
                          "domed corner cupola crowned by a small sculpted figure, tall arched windows and ornate "
                          "balconies on a busy avenue, plain blank frieze, no marquee",
}
PHOTO = {
 "photo_obelisco_nueve_de_julio": "an enormously wide avenue with many lanes and green median strips lined with "
                                  "jacaranda trees in purple bloom, a tall plain white obelisk rising in the "
                                  "middle distance, cream buildings on both sides",
 "photo_caminito_colours": "a crooked lane of old corrugated tin and wooden houses painted cobalt blue, tomato "
                           "red, sunflower yellow and bottle green, iron balconies, laundry lines and potted "
                           "plants",
 "photo_puente_dique": "a sleek white pedestrian bridge with one tall slanted needle-like mast and fanned cables "
                       "over a calm dock basin, red brick warehouses reflected in the water",
 "photo_plaza_de_mayo": "a long low white colonial building with two storeys of arcades and a small bell tower, "
                        "seen across a wide square with palm trees and flower beds",
 "photo_floralis": "a giant shining steel flower sculpture with six tall petals in a round reflecting pool, "
                   "green lawns around, the petals mirrored in the water",
 "photo_recoleta_tombs": "a quiet alley between ornate marble mausoleums with small domes, columns and sculpted "
                         "angels, a cat sitting on a step, cypress trees, no names on any tomb",
 "photo_barolo_mayo": "a grand avenue with old street lamps and plane trees, ornate cream Beaux-Arts buildings, "
                      "and a tall stepped eclectic tower with a domed lantern top rising above the roofline",
 "photo_torre_retiro": "a red brick clock tower with a green copper cupola seen from a hilly park with huge old "
                       "trees and lawns sloping down toward it, plain clock faces without numerals",
}
A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, "
     "clean geometric shapes, no gradients, crisp edges")
NEG_S = ("text, letters, words, latin letters, inscription, lettering, typography, calligraphy, filete lettering, "
         "ribbon banner with words, sign, label, sticker, logo, brand name, watermark, signature, price tag, "
         "photo, photorealistic, blurry, low quality, multiple objects, hands, people, table, shelf, cast shadow, "
         "background scenery, flag, emblem, sun emblem, political symbol, football crest, team colors, weapon")
SOUV = {
 "souvenir_mate_caminito": "a single round calabash gourd mate cup wrapped in brown leather with a simple "
                           "stitched seam and a thin silver rim, a slim silver metal drinking straw (bombilla) "
                           "standing in it, plain and undecorated",
 "souvenir_antiguedades_defensa": "a single antique soda siphon bottle of deep cobalt blue glass with a shiny "
                                  "plain metal pouring head and lever, completely plain glass without any "
                                  "writing or engraving",
 "souvenir_filete_taller": "a single small rectangular wooden plaque painted black with colorful filete porteño "
                           "style ornaments: symmetric curling acanthus scrolls, small flowers and leaves in "
                           "red, yellow, green and blue with thin gold lines and a small painted bird in the "
                           "middle, purely ornamental, absolutely no letters and no words",
}
mode = sys.argv[1]
if mode == "style":
    for s in (2801, 2802):
        job(f"styleboard/buenosaires/intersection_s{s}", 1088, 1920, s,
            "orthographic top-down view looking straight down at a Buenos Aires street intersection with a "
            "chamfered corner block (ochava) at dusk, dark ochre asphalt, filete yellow centre lines, white zebra "
            "crossings, pale cream square paving slab sidewalks, small cars seen from directly above driving on "
            "the right, a few small black and yellow taxis, tiny adult pedestrians from above, slate grey "
            "mansard roofs and flat roof terraces with plants, cream, cobalt blue and tomato red facades, a few "
            "jacaranda trees with purple crowns, light from the top-left, short hard shadows toward "
            f"bottom-right. Style: {P_TOP}, {PAL}. {NOSIGN}.")
    for s in (2801, 2802):
        job(f"styleboard/buenosaires/postcard_s{s}", 1088, 1360, s,
            f"illustrated travel postcard of {P['caminito']} in Buenos Aires in warm late afternoon light, "
            "vertical composition, full bleed illustration, the landmark is the main subject. "
            f"Style: {P_STYLE}, {PAL}. {NOSIGN}.")
elif mode == "postcards":
    for k, v in P.items():
        for s in (2811, 2812):
            job(f"postcards/buenosaires/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Buenos Aires in warm late afternoon light, vertical "
                f"composition, full bleed illustration, the landmark is the main subject. "
                f"Style: {P_STYLE}, {PAL}. {NOSIGN}.")
elif mode == "photos":
    for k, v in PHOTO.items():
        for s in (2831, 2832):
            job(f"photos/buenosaires/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {v} in Buenos Aires in warm late afternoon light, vertical "
                f"composition, full bleed illustration, calm and uncluttered. Style: {P_STYLE}, {PAL}. "
                f"{NOSIGN}, {NOCAR}.",
                NEG + ", car, taxi, bus, vehicle")
elif mode == "fix1":
    # Review of b4 (2026-12-11, with clean_jobs.py): names on theatres, the gallery and the stadium, club
    # crest, garbled shop signs, prams. Re-render with blank signage (seeds 2821-2822, 2833-2834).
    CLEAN = ("full bleed illustration edge to edge with no border and no frame, no flags, no bunting, no banners, "
             "blank facades without names or plaques, shopfronts and awnings plain with no lettering at all, no "
             "marquee letters, no crest or emblem, no prams or strollers")
    NEGF = (NEG + ", flag, flagpole, bunting, banner, plaque, name on the facade, signboard, shop sign, marquee, "
            "lettering, crest, emblem, club badge, frame, border, pram, stroller")
    for k in ("galerias_pacifico", "la_bombonera", "mercado_san_telmo", "museo_bellas_artes_ba",
              "palacio_aguas_corrientes", "plaza_dorrego", "plaza_lavalle", "plaza_san_martin_ba",
              "teatro_grand_splendid", "torre_monumental"):
        for s in (2821, 2822):
            job(f"postcards/buenosaires/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {P[k]} in Buenos Aires in warm late afternoon sun, vertical "
                f"composition, the landmark is the main subject. Style: {P_STYLE}, {PAL}. {CLEAN}. {NOSIGN}.", NEGF)
    for k in ("photo_barolo_mayo", "photo_obelisco_nueve_de_julio", "photo_puente_dique"):
        for s in (2833, 2834):
            job(f"photos/buenosaires/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {PHOTO[k]} in Buenos Aires in warm late afternoon sun, vertical "
                f"composition, calm and uncluttered. Style: {P_STYLE}, {PAL}. {CLEAN}. {NOSIGN}.", NEGF)
elif mode == "souvenirs":
    for k, v in SOUV.items():
        for s in (2841, 2842):
            job(f"souvenirs/{k}_s{s}", 1024, 1024, s,
                f"a single souvenir object: {v}, seen from the front, centered, filling most of the frame, isolated "
                f"on a plain flat white background. Style: {A}, warm cheerful colors. Absolutely no text, no "
                "letters, no logos.", NEG_S)
for j in out:
    print(json.dumps(j, ensure_ascii=False))
