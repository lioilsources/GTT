#!/usr/bin/env python3
"""GTT Rio de Janeiro (styl G, tropický plakát): style board, 25 pohlednic, 8 fotomíst a 3 suvenýry.
Vypíše JSONL pro run_board.py. Id = plans/M10_RIO.md (Identifikátory), content/cities/rio/landmarks.yaml
a spots.yaml (kind: photo|souvenir).
Původní tvorba v duchu starých cestovních plakátů (ploché výplně, vržené stíny), ne kopie konkrétních děl;
bez čitelného textu, vlajek, státních a klubových symbolů, dresů a bez značek (R10). Socha na Corcovadu jen
jako malá obecná silueta na vrcholu (X7). Favely s respektem: barevné domy na svahu, všední život.
Postavy jen malé, dospělé a bez rysů.
  python3 make_rio1.py style|postcards|fix1|photos|souvenirs
Várky: style board s11–s12, pohlednice s1001 (s1002 nespuštěna) a oprava fix1 s1011–1012, fotomísta s1031 (s1032 nespuštěna), suvenýry s1041–1042; výběr
a ploché opravy v rio_pick.json (post_rio.py)."""
import json, sys

G = ("vintage tropical travel poster illustration, flat solid color fills, no gradients, bold simple shapes, "
     "crisp edges, strong hard cast shadows, sunny light, gentle flattened perspective, original artwork")
G_TOP = ("flat solid color fills, tropical travel poster graphic style, crisp clean shapes, no gradients, "
         "no outlines, hard cast shadows, clean game art")
PAL = ("strictly limited palette of lime white, warm sand, ocean turquoise, deep Atlantic forest green, sunset "
       "coral, pastel yellow, pastel pink and sky blue facades, terracotta roofs; the sea is turquoise and the "
       "mountains are dark green")
NOSIGN = ("absolutely no text anywhere, no letters, no numbers, no inscriptions, no signs, no billboards, no "
          "flags, no emblems, no logos, plain blank walls")
NOCAR = "no cars, no taxis, no buses, no vehicles"
STATUE = ("on the very summit only a tiny distant pale statue silhouette with outstretched arms, very small, "
          "simple shape without any detail")
NEG = ("text, letters, words, numbers, inscription, typography, caption, headline, title, glyphs, writing, "
       "signboard, shop sign, billboard, banner, logo, brand name, watermark, signature, license plate, flag, "
       "brazilian flag, emblem, coat of arms, political symbol, football jersey, team colors, club crest, "
       "soldier, police, weapon, gun, crime, graffiti, trash, ruins, poverty, slum misery, gradient, airbrush, "
       "photo, photorealistic, 3d render, blurry, low quality, deformed, child, nsfw, nudity, bikini, mockup, "
       "pennant, flagpole, printed caption, small print in the margin, artist signature, frame with text, "
       "border, poster title")
out = []


def job(name, w, h, seed, prompt, neg=NEG):
    out.append({"name": name, "w": w, "h": h, "seed": seed, "model": "qwen", "prompt": prompt, "neg": neg})


P = {
 "corcovado_summit": "the steep granite Corcovado mountain covered with dense dark green Atlantic forest rising high "
                     f"above the city and a calm lagoon, {STATUE}, white clouds around the peak",
 "sugarloaf": "the Sugarloaf Mountain, a huge rounded bare granite dome rising straight from the turquoise bay next "
              "to a smaller rounded forested hill, seen from a small sandy cove beach with a few small adult "
              "bathers, sailboats",
 "copacabana_beach": "the long curving Copacabana beach with white sand and rolling turquoise waves, a wide "
                     "seaside promenade paved with a black and white wavy stripe pattern, a row of white "
                     "apartment buildings, coconut palms, green mountains at the far end, a few small adult people",
 "ipanema_beach": "Ipanema beach at golden hour, white sand and surf, small adult surfers on the waves, and at the "
                  "far end of the beach the twin rounded peaks of the Two Brothers mountain",
 "copacabana_fort": "an old low pale stone coastal fortress with thick sloping walls and a round armoured dome at "
                    "the rocky tip of a peninsula, waves breaking on the rocks, the long curve of the beach behind",
 "lapa_arches": "the Lapa Arches, a long white two-tier colonial aqueduct with many round arches crossing a square, "
                "a small yellow open wooden tram crossing on top, palm trees, dusk sky",
 "santa_teresa": "a steep cobbled hillside street of Santa Teresa with colorful old two-storey colonial houses with "
                 "tall shuttered windows and small balconies, a small yellow open wooden tram climbing the hill, "
                 "flowering trees, the bay far below",
 "municipal_theatre": "the Municipal Theatre, an ornate white Beaux-Arts opera house with columns, arched windows "
                      "and green copper domes with golden tops, wide front steps, palm trees, plain blank frieze",
 "metropolitan_cathedral": "the Metropolitan Cathedral, a huge modernist concrete cone-shaped cathedral like a "
                           "truncated pyramid with a grid of square openings and four tall stained glass strips "
                           "running from the ground to the top, a wide paved forecourt",
 "candelaria_church": "the Candelária Church, a large white and grey stone baroque church with a tall dome and two "
                      "ornate bell towers at the end of a wide palm-lined avenue",
 "museum_of_tomorrow": "a futuristic white museum building on a pier with a long thin cantilevered roof of "
                       "spine-like fins stretching over the water, shallow reflecting pools, the blue bay behind",
 "praca_maua": "a wide open paved waterfront plaza with palm trees and benches, a futuristic white museum with a "
               "long finned roof at the end of the pier, an old grey stone building and a modern tower around, the "
               "bay with a small boat, a few small adult pedestrians",
 "national_library": "the National Library, a grand neoclassical stone building with tall Corinthian columns, a "
                     "central portico with a plain blank pediment and wide front steps, palm trees",
 "paco_imperial": "the Imperial Palace, a long low white colonial palace with grey stone window frames and a red "
                  "tiled roof on a wide square with royal palms and a small stone fountain",
 "flamengo_park": "a wide waterfront park with lawns, tropical gardens and tall slender palm trees along a calm "
                  "beach of the bay, the Sugarloaf Mountain across the water, a few small adult joggers",
 "gloria_church": "the small white octagonal baroque Glória church with a single bell tower on top of a green "
                  "hill, palm trees, the bay and the Sugarloaf Mountain behind",
 "catete_palace": "the Catete Palace, a neoclassical pink granite and white marble palace with arched windows, and "
                  "a lush tropical garden with a pond and tall palms beside it",
 "botafogo_cove": "the calm round Botafogo cove full of small anchored white sailboats, the huge granite Sugarloaf "
                  "Mountain behind it, a green waterfront park on the shore",
 "urca_wall": "a low seawall along the calm bay in Urca where small adult people sit with their legs over the "
              "water at sunset, small wooden fishing boats, the foot of a forested granite mountain",
 "lagoa": "the wide calm Rodrigo de Freitas lagoon ringed by green mountains and white apartment buildings, small "
          "pedal boats shaped like swans, a cycle path with palms on the shore",
 "botanical_garden": "the Botanical Garden, a long straight avenue lined with extremely tall slender royal palms, "
                     "a round stone fountain, lush green tropical plants and the forested mountain behind",
 "parque_lage": "an elegant old mansion with a courtyard swimming pool surrounded by arches in Parque Lage, the "
                "steep forested Corcovado mountain rising behind it",
 "dona_marta_lookout": "the view from a hilltop lookout high above the city: a hillside covered with small colorful "
                       "stacked houses in pastel yellow, pink and blue with plants on the rooftops and laundry "
                       "lines, the curving bay and the Sugarloaf Mountain below, everyday peaceful life",
 "arpoador": "the big rounded Arpoador rock at the end of a beach, small adult people sitting on top watching the "
             "sunset over the ocean, small surfers on the waves, the Two Brothers mountain on the horizon",
 "sambadrome": "the Sambadrome, a long straight empty parade avenue lined by tall white concrete grandstands on both "
               "sides, a large white concrete arch at its far end, colorful confetti and paper streamers in the air",
}
PHOTO = {
 "photo_sugarloaf_botafogo": "the huge granite Sugarloaf Mountain seen across the calm Botafogo cove full of small "
                             "anchored white sailboats",
 "photo_corcovado_lagoa": f"the steep forested Corcovado mountain seen across a wide calm lagoon, {STATUE}",
 "photo_copacabana_leme": "the long curve of Copacabana beach seen from its northern end, white sand, turquoise "
                          "waves, a promenade with a black and white wavy pattern, white apartment buildings",
 "photo_ipanema_arpoador": "Ipanema beach and the twin peaks of the Two Brothers mountain seen from the top of a big "
                           "rounded rock at sunset, small surfers on the waves",
 "photo_lapa_arches": "the long white two-tier arches of the Lapa aqueduct at dusk, palm trees, warm lights",
 "photo_santa_teresa_tram": "a small yellow open wooden tram on a steep cobbled street between colorful old "
                            "colonial houses in Santa Teresa, flowering trees",
 "photo_dona_marta_city": "a wide panorama from a hilltop lookout: the city, the curving bay and the Sugarloaf "
                          "Mountain, colorful small hillside houses in the foreground, forested mountains",
 "photo_flamengo_sugarloaf": "a calm beach of the bay lined with tall palm trees in a waterfront park, the "
                             "Sugarloaf Mountain across the water",
}
A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, "
     "clean geometric shapes, no gradients, crisp edges")
NEG_S = ("text, letters, words, inscription, lettering, typography, sign, label, sticker, logo, brand name, "
         "watermark, signature, price tag, photo, photorealistic, blurry, low quality, multiple objects, hands, "
         "people, table, shelf, cast shadow, background scenery, flag, emblem, political symbol, weapon, "
         "football, jersey")
SOUV = {
 "souvenir_santa_teresa": "a small painted wooden toy model of an old open yellow tram with wooden benches, "
                          "a small roof and a trolley pole",
 "souvenir_ipanema_fair": "a hand-carved and brightly hand-painted wooden toucan figurine with a big orange and "
                          "yellow beak, standing on a small wooden branch base",
 "souvenir_copacabana": "a small clear glass bottle with a cork, filled with neat colorful layers of sand that "
                        "form a simple picture of a beach with a palm tree and a mountain",
}
mode = sys.argv[1]
if mode == "style":
    for s in (11, 12):
        job(f"styleboard/rio/intersection_s{s}", 1088, 1920, s,
            "orthographic top-down view looking straight down at a Rio de Janeiro street intersection near the "
            "beach, warm grey asphalt, white centre lines and zebra crossings, sand coloured sidewalks, small cars "
            "seen from directly above driving on the right, tiny adult pedestrians from above, terracotta tiled "
            "rooftops and flat white rooftops, pastel yellow, pink and sky blue facades, palm trees from above, "
            "light from the top-left, hard shadows toward bottom-right. "
            f"Style: {G_TOP}, {PAL}. {NOSIGN}.")
    for s in (11, 12):
        job(f"styleboard/rio/postcard_s{s}", 1088, 1360, s,
            f"illustrated travel postcard of {P['sugarloaf']} in Rio de Janeiro, vertical composition, full bleed "
            f"illustration, the landmark is the main subject, a few stylized white clouds in the sky. "
            f"Style: {G}, {PAL}. {NOSIGN}.")
elif mode == "postcards":
    for k, v in P.items():
        for s in (1001, 1002):
            job(f"postcards/rio/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Rio de Janeiro, vertical composition, full bleed "
                f"illustration, the landmark is the main subject. Style: {G}, {PAL}. {NOSIGN}.")
elif mode == "fix1":  # oprava 1 (s1011–1012): v1 měla nápisy na průčelí, vlajky na střechách, znak a hřiště
    NOFLAG = "nothing on the roof, no flagpole, completely plain blank facade without lettering or emblems"
    FIX1 = {
     "municipal_theatre": P["municipal_theatre"] + ", " + NOFLAG,
     "national_library": P["national_library"] + ", " + NOFLAG,
     "paco_imperial": P["paco_imperial"] + ", " + NOFLAG,
     "catete_palace": P["catete_palace"] + ", " + NOFLAG,
     "sambadrome": "the Sambadrome, a long straight empty grey concrete paved parade avenue lined by tall white "
                   "concrete grandstands on both sides, a large white concrete arch at its far end, colorful "
                   "confetti and paper streamers in the air, no grass, no football pitch",
    }
    for k, v in FIX1.items():
        for s in (1011, 1012):
            job(f"postcards/rio/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Rio de Janeiro, vertical composition, full bleed "
                f"illustration, the landmark is the main subject. Style: {G}, {PAL}. {NOSIGN}.",
                NEG + ", lettering on building, name of the building, flagpole, flag on roof, coat of arms, "
                "crest, medallion, grass field, football pitch")
elif mode == "photos":
    for k, v in PHOTO.items():
        for s in (1031, 1032):
            job(f"photos/rio/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {v} in Rio de Janeiro, vertical composition, full bleed illustration, "
                f"calm and uncluttered. Style: {G}, {PAL}. {NOSIGN}, {NOCAR}.", NEG + ", car, taxi, bus, vehicle")
elif mode == "souvenirs":
    for k, v in SOUV.items():
        for s in (1041, 1042):
            job(f"souvenirs/{k}_s{s}", 1024, 1024, s,
                f"a single souvenir object: {v}, seen from the front, centered, filling most of the frame, isolated "
                f"on a plain flat white background. Style: {A}, warm cheerful colors. Absolutely no text, no "
                "letters, no logos.", NEG_S)
for j in out:
    print(json.dumps(j, ensure_ascii=False))
