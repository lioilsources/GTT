#!/usr/bin/env python3
"""GTT Istanbul (styl F, íznická dlaždice a miniatura): style board, 25 pohlednic, 8 fotomíst a 3 suvenýry.
Vypíše JSONL pro run_board.py. Id = content/cities/istanbul/landmarks.yaml a spots.yaml (kind: photo|souvenir).
Původní tvorba v duchu íznické keramiky a osmanské miniatury, ne kopie konkrétních děl; bez čitelného textu
(latinka, arabské písmo, kaligrafie), vlajek, státních a náboženských symbolů jako motivu a bez značek (R10).
Mešity jako architektura ano, kaligrafické medailony ne. Postavy jen malé, dospělé a bez rysů.
  python3 make_istanbul1.py style|postcards|fix1|fix2|fix3|fix4|photos|souvenirs
Várky: pohlednice s901–902, opravy s911–942, fotomísta s931–932, suvenýry s941–942; výběr a ploché opravy
v istanbul_pick.json (post_istanbul.py)."""
import json, sys

F = ("Iznik tile and Ottoman miniature painting inspired illustration, flat solid color fills, no gradients, "
     "ornamental but clean shapes, crisp edges, gentle flattened perspective, decorative stylized clouds, "
     "original artwork")
F_TOP = ("flat solid color fills, Iznik tile inspired graphic style, crisp clean shapes, no gradients, "
         "no outlines, clean game art")
PAL = ("strictly limited palette of warm ivory, cobalt blue, deep navy, turquoise, coral red, sage green, golden "
       "ochre and terracotta roofs; the sea is teal blue and trees are green")
NOSIGN = ("absolutely no text anywhere, no letters, no calligraphy, no arabic script, no inscriptions, no signs, no "
          "billboards, no flags, no emblems, no medallions with writing, plain blank walls")
NOCAR = "no cars, no taxis, no buses, no vehicles"
NEG = ("text, letters, words, latin letters, arabic script, ottoman script, arabic calligraphy, calligraphic "
       "roundel, calligraphy medallion, inscription, typography, caption, headline, title, glyphs, writing, "
       "signboard, shop sign, billboard, banner, logo, brand name, watermark, signature, license plate, flag, "
       "turkish flag, star and crescent symbol, emblem, coat of arms, political symbol, portrait of a leader, "
       "statue of a person, monument with figures, soldier, weapon, gradient, airbrush, photo, photorealistic, 3d "
       "render, blurry, low quality, deformed, child, nsfw, mockup, pennant, flagpole, printed caption, small print "
       "in the margin, artist signature, frame with text")
out = []


def job(name, w, h, seed, prompt, neg=NEG):
    out.append({"name": name, "w": w, "h": h, "seed": seed, "model": "qwen", "prompt": prompt, "neg": neg})


P = {
 "hagia_sophia": "Hagia Sophia, a huge Byzantine building with a wide shallow central dome, cascading half-domes and "
                 "heavy buttresses in pink-ochre stone, four slender pencil minarets at the corners, garden in front",
 "blue_mosque": "the Sultan Ahmed Mosque with its cascade of grey lead domes and half-domes and six slender pencil "
                "minarets with balconies, a garden with tulip beds in front",
 "topkapi_palace": "the Gate of Salutation of Topkapı Palace, a white gate between two pointed octagonal towers with "
                   "conical grey roofs, a garden with cypress and plane trees",
 "basilica_cistern": "the underground Basilica Cistern, a forest of marble columns with brick arches reflected in "
                     "shallow still water, warm lamps, a dim vaulted hall",
 "hippodrome": "the long Hippodrome square with an ancient pink granite obelisk on a marble pedestal, a rough stone "
               "masonry obelisk and a thin twisted bronze column, plane trees, a few small adult strollers",
 "grand_bazaar": "inside the Grand Bazaar, a long vaulted covered street with painted arches in ivory and cobalt, "
                 "shopfronts displaying colorful hanging lamps, carpets and ceramics, a few small adult shoppers, "
                 "no shop signs",
 "spice_bazaar": "inside the Spice Bazaar, a vaulted Ottoman market hall with stalls of colorful cones of spices, "
                 "dried fruits and loose tea in baskets, no labels, no price tags",
 "new_mosque": "the New Mosque at Eminönü with its stepped grey domes and two minarets above the waterfront, pigeons "
               "on the wide stairs, a white ferry on the water",
 "suleymaniye": "the Süleymaniye Mosque on a hill above the Golden Horn, a large central dome with half-domes and "
                "four minarets rising above terracotta roofs",
 "fatih_mosque": "the Fatih Mosque with a large central dome and four half-domes, two minarets and an arcaded "
                 "courtyard with a domed fountain and plane trees",
 "valens_aqueduct": "the Aqueduct of Valens, a long ancient two-tiered stone arched aqueduct spanning a wide "
                    "boulevard, trees around it",
 "beyazit_square": "Beyazıt Square, a wide open paved square with the tall slender white stone Beyazıt fire watch "
                   "tower, an ornate white gate with horseshoe arches, a mosque dome on the side, pigeons and plane "
                   "trees",
 "sirkeci_station": "Sirkeci railway station, an orientalist terminus building of ivory and red stone bands with "
                    "horseshoe arched windows, round rose windows and a small clock tower with plain marks and no "
                    "numerals, an old steam locomotive at the platform",
 "galata_bridge": "the Galata Bridge across the Golden Horn with a row of small adult fishermen with long fishing "
                  "rods along the railing, the skyline of domes and minarets behind",
 "galata_tower": "the medieval round stone Galata Tower with a conical grey roof rising above steep streets of old "
                 "houses with terracotta roofs",
 "istiklal_avenue": "İstiklal Avenue, a long pedestrian street with ornate 19th century European-style facades and a "
                    "small red and cream vintage tram on a single track, small adult strollers, plain shopfronts",
 "taksim_square": "Taksim Square, a wide open paved square with the trees of Gezi Park, a small red and cream vintage "
                  "tram at its terminus, a long modern building with a glass facade behind, pigeons, small adult "
                  "strollers, no statues, no monument",
 "dolmabahce_palace": "the Dolmabahçe Palace, a long white marble baroque Ottoman palace facade with ornate gates "
                      "along the Bosphorus waterfront",
 "ortakoy_mosque": "the small white baroque Ortaköy Mosque with a single dome and two slender minarets on the "
                   "waterfront, a long steel suspension bridge behind it over the Bosphorus",
 "bosphorus_bridge": "the Bosphorus Bridge, a long steel suspension bridge with two tall towers and swooping cables "
                     "over the wide Bosphorus strait, ferries below, green hills with wooden waterfront mansions",
 "beylerbeyi_palace": "the Beylerbeyi Palace, a white marble Ottoman summer palace with two small seaside pavilions "
                      "with pointed roofs on the shore, a long suspension bridge above in the distance",
 "maidens_tower": "the Maiden's Tower, a small white stone tower with a grey domed lantern spire on a tiny islet in "
                  "the Bosphorus, seagulls, the old city skyline with domes and minarets far behind",
 "mihrimah_uskudar": "the Mihrimah Sultan Mosque in Üsküdar on a raised terrace with a single dome, a wide covered "
                     "portico in front and a domed fountain, the Bosphorus waterfront with a ferry",
 "rustem_pasha": "the interior of a small Ottoman mosque, walls entirely covered with Iznik tiles of tulip, carnation "
                 "and leafy floral patterns in cobalt, turquoise and coral red, pointed arched windows, purely floral "
                 "ornament, no roundels",
 "haydarpasa_station": "the Haydarpaşa railway station, a massive neo-Renaissance stone building with two conical "
                       "towers at the corners standing at the water's edge, a ferry pier in front, seagulls",
}
PHOTO = {
 "photo_galata_from_bridge": "the round stone Galata Tower with its conical roof rising above the old terraced "
                             "houses of Karaköy, seen from a bridge over the Golden Horn water",
 "photo_blue_mosque_square": "the Sultan Ahmed Mosque with its cascade of domes and six slender minarets seen across "
                             "a wide garden square with tulip beds",
 "photo_hagia_sophia_fountain": "the massive pink-ochre Hagia Sophia with its wide dome and four minarets seen "
                                "across a round fountain in a garden square",
 "photo_bridge_ortakoy": "a long steel suspension bridge spanning the Bosphorus seen from a waterfront square, a small "
                         "white mosque with two slender minarets at the water's edge, seagulls",
 "photo_maidens_salacak": "the small white Maiden's Tower on its islet in the Bosphorus seen from a seaside promenade, "
                          "the old city skyline of domes and minarets across the water at sunset",
 "photo_golden_horn": "the Golden Horn inlet seen from a high hill terrace, terracotta roofs going down to the water, "
                      "a long low bridge and the round stone Galata Tower across the water, ferries",
 "photo_new_mosque_eminonu": "the New Mosque with its stepped domes and two minarets seen across a waterfront square "
                             "with pigeons and white ferries docking",
 "photo_dolmabahce_gate": "the ornate white baroque gate of Dolmabahçe Palace and a slender ornate clock tower with "
                          "plain marks and no numerals beside it, palm trees",
}
A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, "
     "clean geometric shapes, no gradients, crisp edges")
NEG_S = ("text, letters, words, inscription, lettering, typography, arabic script, calligraphy, sign, label, "
         "sticker, logo, brand name, watermark, signature, price tag, photo, photorealistic, blurry, low quality, "
         "multiple objects, hands, people, table, shelf, cast shadow, background scenery, flag, emblem, star and "
         "crescent, political symbol, weapon")
SOUV = {
 "souvenir_bazaar_lamps": "a single Turkish mosaic hanging lamp: a round glass globe made of small colorful glass "
                          "mosaic pieces in turquoise, cobalt, coral red and gold, with a brass cap and a short chain",
 "souvenir_arasta": "a single round decorative Iznik ceramic plate standing upright, with a cobalt blue, turquoise and "
                    "coral red tulip and carnation floral pattern on white",
 "souvenir_kadikoy": "a single nazar amulet: a flat round glass bead with concentric rings of dark cobalt blue, white, "
                     "light blue and a black center, hanging on a short blue string with a small loop",
}
mode = sys.argv[1]
if mode == "style":
    for s in (11, 12):
        job(f"styleboard/istanbul/intersection_s{s}", 1088, 1920, s,
            "orthographic top-down view looking straight down at an old Istanbul street intersection, cool grey "
            "asphalt, golden ochre centre lines, ivory paved sidewalks, small cars seen from directly above driving "
            "on the right, tiny adult pedestrians from above, terracotta tiled rooftops and a few small grey lead "
            "domes, ivory, cobalt and coral facades, a few green trees, light from the top-left, short hard shadows "
            f"toward bottom-right. Style: {F_TOP}, {PAL}. {NOSIGN}.")
    for s in (11, 12):
        job(f"styleboard/istanbul/postcard_s{s}", 1088, 1360, s,
            f"illustrated travel postcard of {P['galata_tower']} in Istanbul, vertical composition, full bleed "
            f"illustration, the landmark is the main subject, seagulls and stylized curling clouds in the sky. "
            f"Style: {F}, {PAL}. {NOSIGN}.")
elif mode == "postcards":
    for k, v in P.items():
        for s in (901, 902):
            job(f"postcards/istanbul/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Istanbul, vertical composition, full bleed illustration, the "
                f"landmark is the main subject. Style: {F}, {PAL}. {NOSIGN}.")
elif mode == "fix1":  # oprava 1 (s911–912): v1 měla nápisy, kaligrafii, vlajky, sochy a dětské kočárky („strollers“)
    PEOPLE = "a few small adult pedestrians walking"
    FIX1 = {
     "topkapi_palace": (P["topkapi_palace"] + ", a plain blank golden panel above the arch, no flags",
                        "flag, banner, plaque with writing"),
     "hippodrome": (P["hippodrome"].replace("an ancient pink granite obelisk", "a smooth plain pink granite "
                    "obelisk without any carvings or hieroglyphs").replace("a few small adult strollers", PEOPLE),
                    "hieroglyphs, carved symbols, flag, stroller, pram, baby carriage"),
     "basilica_cistern": (P["basilica_cistern"] + ", plain brick vaults without ornament bands",
                          "flag, ornament band, frieze with writing"),
     "grand_bazaar": (P["grand_bazaar"] + ", no hanging signboards", "hanging sign, shop sign, plaque, signboard"),
     "spice_bazaar": (P["spice_bazaar"] + ", no tags, no hanging signs, no awnings with writing",
                      "tag, label, price tag, sign, card, signboard"),
     "dolmabahce_palace": (P["dolmabahce_palace"] + ", plain clear sky, no medallions, nothing on the roof",
                           "tughra, medallion, golden seal, flag, flagpole"),
     "istiklal_avenue": (P["istiklal_avenue"].replace("a few small adult strollers", PEOPLE),
                         "stroller, pram, baby carriage, shop sign, storefront writing"),
     "taksim_square": ("Taksim Square, a wide empty open paved square with the trees of Gezi Park, a small red and "
                       "cream vintage tram at its terminus, a long modern building with a glass facade behind, "
                       "pigeons, " + PEOPLE,
                       "statue, sculpture, monument, column, obelisk, stroller, pram, baby carriage, flag"),
    }
    for k, (v, extra) in FIX1.items():
        for s in (911, 912):
            job(f"postcards/istanbul/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Istanbul, vertical composition, full bleed illustration, the "
                f"landmark is the main subject. Style: {F}, {PAL}. {NOSIGN}.", NEG + ", " + extra)
elif mode == "fix2":  # oprava 2 (s921–922): kaligrafie v orámování, obelisk s hieroglyfy
    FIX2 = {
     "ortakoy_mosque": (P["ortakoy_mosque"] + ", no frame, no border", "border, frame, calligraphy border, "
                        "writing in the frame, flag"),
     "hippodrome": ("the long Hippodrome square with a tall smooth plain pink granite obelisk with completely blank "
                    "faces on a marble pedestal and a thin twisted bronze column, plane trees, a few small adult "
                    "pedestrians walking", "hieroglyphs, carvings, engraved symbols, inscription, flag, stroller"),
    }
    for k, (v, extra) in FIX2.items():
        for s in (921, 922):
            job(f"postcards/istanbul/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Istanbul, vertical composition, full bleed illustration, the "
                f"landmark is the main subject. Style: {F}, {PAL}. {NOSIGN}.", NEG + ", " + extra)
elif mode == "fix3":  # oprava 3 (s931–932): Rüstem Paşa v1 měla kaligrafické vlysy -> exteriér nad bazarem
    v = ("the small Rüstem Pasha Mosque raised on a terrace above a busy old market street, a single grey lead dome, "
         "a slender minaret and a covered portico with columns, its porch wall decorated with Iznik tulip and "
         "carnation tile panels in cobalt, turquoise and coral red, plane trees")
    for s in (931, 932):
        job(f"postcards/istanbul/rustem_pasha_s{s}", 1088, 1360, s,
            f"illustrated travel postcard of {v} in Istanbul, vertical composition, full bleed illustration, the "
            f"landmark is the main subject. Style: {F}, {PAL}. {NOSIGN}.",
            NEG + ", frieze with writing, calligraphy band, shop sign, flag")
elif mode == "fix4":  # oprava 4 (s941–942): bazary pořád s cedulkami -> zátiší bez stánků a obchodů
    FIX4 = {
     "spice_bazaar": "a still life inside the vaulted Spice Bazaar: large woven baskets heaped with tall colorful cones "
                     "of ground spices, dried apricots, figs and loose tea under pointed arches, nothing else",
     "grand_bazaar": "inside the Grand Bazaar, a long vaulted covered street with painted arches in ivory and cobalt, "
                     "colorful mosaic glass lamps hanging from the vault, piles of carpets and blue ceramics on the "
                     "floor, a few small adult shoppers, open archways without any signboards",
    }
    for k, v in FIX4.items():
        for s in (941, 942):
            job(f"postcards/istanbul/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Istanbul, vertical composition, full bleed illustration. "
                f"Style: {F}, {PAL}. {NOSIGN}.",
                NEG + ", tag, label, price tag, card, sign, hanging sign, shop sign, plaque, awning, stall, "
                "storefront, signboard")
elif mode == "photos":
    for k, v in PHOTO.items():
        for s in (931, 932):
            job(f"photos/istanbul/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {v} in Istanbul, vertical composition, full bleed illustration, calm "
                f"and uncluttered. Style: {F}, {PAL}. {NOSIGN}, {NOCAR}.", NEG + ", car, taxi, bus, vehicle")
elif mode == "souvenirs":
    for k, v in SOUV.items():
        for s in (941, 942):
            job(f"souvenirs/{k}_s{s}", 1024, 1024, s,
                f"a single souvenir object: {v}, seen from the front, centered, filling most of the frame, isolated "
                f"on a plain flat white background. Style: {A}, warm cheerful colors. Absolutely no text, no "
                "letters, no logos.", NEG_S)
for j in out:
    print(json.dumps(j, ensure_ascii=False))
