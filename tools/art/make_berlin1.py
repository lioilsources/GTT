#!/usr/bin/env python3
"""GTT Berlin (style L, Bauhaus and concrete): style board, 25 postcards, 8 photo spots and 3 souvenirs.
Prints JSONL for run_board.py. Ids = content/cities/berlin/landmarks.yaml and spots.yaml (kind: photo|souvenir).
Original artwork, not a copy of any photo, poster or mural; no readable text (no German words, no Latin letters,
no U-Bahn or S-Bahn logos, no street name plates), no logos, flags, eagles, political, state, Nazi, DDR or
military symbols and no brands (R10): buildings named descriptively, the Quadriga without its emblem staff,
the East Side Gallery only as abstract colour shapes (the real murals are copyrighted artworks), no readable
graffiti. Memorials (Holocaust memorial, Berlin Wall memorial, Bebelplatz) quiet and respectful, nobody posing.
Figures small, adult and featureless.
  python3 make_berlin1.py style|postcards|photos|souvenirs
Batches: board s2401-2402, postcards s2411-2412, fixes s2421+, photos s2431-2432, souvenirs s2441-2442."""
import json, sys

H = ("flat vector illustration, Bauhaus travel poster style, flat solid color fills, no gradients, clean "
     "geometric shapes, crisp edges, gentle flattened perspective, thin black lines and simple geometric accents "
     "(circles, squares, bars), original artwork")
H_TOP = ("flat solid color fills, clean flat vector game art seen from directly above, crisp clean shapes, "
         "no gradients, thin black roof edges")
PAL = ("strictly limited palette: pale concrete grey ground and sky, slate blue-grey river water, linden green "
       "trees, warm white render and exposed grey concrete facades, cobalt blue and ochre yellow accents, signal "
       "yellow lines, Bauhaus red used only for small accents on the landmark, black for thin lines")
NOSIGN = ("absolutely no text anywhere, no letters, no German words, no numbers, no inscriptions, no signs with "
          "writing, no street name plates, no U-Bahn or S-Bahn signs, no advertising columns with posters, no "
          "shop signs, no billboards, no graffiti, no logos, no flags, no flagpoles, no eagles, no emblems, no "
          "coats of arms, no uniforms, plain blank walls")
NOCAR = "no cars, no taxis, no buses, no vehicles"
NEG = ("text, letters, words, german words, latin letters, umlaut, numbers, digits, inscription, typography, "
       "caption, headline, title, glyphs, writing, plaque with writing, street name sign, U-Bahn logo, S-Bahn "
       "logo, metro logo, signboard, shop sign, neon sign with letters, billboard, advertising column, poster, "
       "banner, advertisement, logo, brand name, company name, watermark, signature, license plate, graffiti, "
       "graffiti tag, readable graffiti, copy of a famous mural, painted faces, kissing men mural, car through the "
       "wall mural, flag, flagpole, national flag, black red gold flag, emblem, coat of arms, eagle, imperial "
       "eagle, iron cross, swastika, nazi symbol, hammer and compass, hammer and sickle, soviet star, red star, "
       "political symbol, portrait of a leader, soldier, guard, military uniform, police, weapon, gun, cannon, "
       "tank, barbed wire, watchtower, sandbags, gradient, airbrush, photo, photorealistic, 3d render, blurry, "
       "low quality, deformed, child, nsfw, mockup, printed caption, small print in the margin, artist "
       "signature, frame with text, border")
out = []


def job(name, w, h, seed, prompt, neg=NEG):
    out.append({"name": name, "w": w, "h": h, "seed": seed, "model": "qwen", "prompt": prompt, "neg": neg})


P = {
 "brandenburger_tor": "the Brandenburg Gate in Berlin, a broad neoclassical sandstone gateway with twelve Doric "
                      "columns forming five passages, topped by a green copper sculpture of a chariot drawn by "
                      "four horses with a winged goddess holding a plain laurel wreath, nothing on her staff, a "
                      "wide empty paved square in front, linden trees",
 "reichstag": "the Reichstag building in Berlin, a massive grey sandstone neoclassical parliament building with four "
              "corner towers, a columned portico with a completely blank pediment and frieze, crowned by a modern "
              "round glass and steel dome with a spiral ramp inside, a wide green lawn in front, bare roof",
 "siegessaeule": "the Victory Column in the Tiergarten park, a tall slender plain fluted sandstone column on a round "
                 "red granite base with a ring of columns, smooth gilded bands on the shaft, topped by a small "
                 "gilded winged goddess statue, in the middle of a large roundabout surrounded by dense green trees",
 "tiergarten": "the Tiergarten park in Berlin, a large green park with tall old linden and oak trees, a calm lake "
               "with small rowing boats, winding gravel footpaths, a small white footbridge, a few small adult "
               "walkers and cyclists",
 "haus_der_kulturen": "the Haus der Kulturen der Welt in Berlin, a modernist 1950s congress hall with a huge "
                      "sweeping curved concrete roof shaped like an open shell resting on two points, a wide "
                      "glass front, a long shallow reflecting pool in front, trees of the park around",
 "holocaust_mahnmal": "the Memorial to the Murdered Jews of Europe in Berlin, a quiet field of many plain dark grey "
                      "concrete stelae of varying heights arranged in a strict grid on gently undulating ground, "
                      "narrow paths between them, soft overcast light, a few small adult visitors walking slowly "
                      "and quietly in the distance, nobody posing, nobody sitting on the stelae, solemn, "
                      "respectful and calm, completely unadorned",
 "potsdamer_platz": "Potsdamer Platz in Berlin, a modern square of tall glass and brick-red terracotta office "
                    "towers with sharp corners, a large tent-like glass and fabric roof over a round plaza, wide "
                    "sidewalks, small adult pedestrians, all facades completely plain and unbranded",
 "philharmonie": "the Berlin Philharmonie concert hall, an asymmetric tent-like modernist building with a jagged "
                 "folded roofline and golden yellow metal facade panels, set on a green lawn, plain and unbranded",
 "checkpoint_charlie": "a former border crossing point in Berlin as a quiet historic place, a small plain white "
                       "wooden booth on a traffic island in the middle of Friedrichstrasse, modern office "
                       "buildings on both sides, a double row of cobblestones in the road marking the former line, "
                       "a few small adult pedestrians, no sandbags, no signs, no uniforms, no flags",
 "gendarmenmarkt": "the Gendarmenmarkt square in Berlin, two almost identical baroque churches with tall green "
                   "copper domes facing each other across the square, a neoclassical concert hall with a "
                   "columned portico and wide stairs between them, a plain stone fountain, linden trees",
 "bebelplatz": "the Bebelplatz square in Berlin, a large calm cobbled square framed by classical buildings, an "
               "opera house and a domed cathedral, in the middle a small square glass pane set into the cobbles "
               "showing rows of empty white bookshelves below, quiet and respectful, a few small adult visitors",
 "staatsoper": "the State Opera house on Unter den Linden in Berlin, a long pale pink and cream neoclassical "
               "building with a Corinthian portico and a plain blank triangular pediment, linden trees along "
               "the boulevard in front",
 "st_hedwig": "St. Hedwig's Cathedral in Berlin, a round neoclassical church modelled on the Pantheon with a large "
              "shallow green copper dome topped by a small lantern, a portico with Ionic columns and a blank "
              "pediment, on a cobbled square",
 "humboldt_forum": "the Humboldt Forum in Berlin, a large rebuilt baroque palace with ochre sandstone facades, rows "
                   "of tall windows, ornate portals and a green copper dome with a small lantern and no "
                   "inscription, one side a plain modern grid of stone, on the river Spree",
 "altes_museum": "the Altes Museum on Museum Island in Berlin, a long neoclassical museum with a colonnade of "
                 "eighteen tall Ionic columns across its whole front, a wide flight of steps, a large granite bowl "
                 "on the lawn of the Lustgarten in front, blank frieze",
 "berliner_dom": "the Berlin Cathedral, a huge neo-baroque cathedral with a big ribbed green copper central dome "
                 "and four smaller corner towers with domes, grey sandstone walls, standing on the river Spree "
                 "with a green lawn in front",
 "neue_synagoge": "the New Synagogue in Berlin, a Moorish revival building with a richly patterned facade of pale "
                  "yellow and terracotta brick and a large shining gilded ribbed dome flanked by two smaller "
                  "gilded domes, on a quiet street with trees, calm and dignified",
 "hackesche_hoefe": "the Hackesche Hoefe courtyards in Berlin, an inner courtyard with Art Nouveau facades covered "
                    "in glazed ceramic tiles in geometric patterns of cobalt blue, ochre yellow and white, tall "
                    "windows, a few small trees and cafe tables, small adult visitors, plain blank shopfronts",
 "rotes_rathaus": "the Red Town Hall in Berlin, a large neo-Renaissance town hall of red brick with arched windows "
                  "in long rows and a tall square clock tower with a plain clock face with simple marks and no "
                  "numerals, bare roof, a wide square with a fountain in front",
 "fernsehturm": "the Berlin TV tower, a very tall slender grey concrete shaft with a large shining silver steel "
                "sphere near the top and a thin red and white antenna mast above, rising over the rooftops of the "
                "city centre, completely plain",
 "alexanderplatz": "Alexanderplatz in Berlin, a huge open paved square with a round modernist fountain with "
                   "stepped copper bowls, a yellow tram gliding past, plain modern buildings around, the TV tower "
                   "with its silver sphere rising behind, small adult pedestrians",
 "weltzeituhr": "the World Time Clock on Alexanderplatz in Berlin, a large round drum on a single column, its side "
                "divided into many plain blank coloured panels, topped by a simple sculpture of a small sun with "
                "rings and orbiting balls like an atom model, small adult people meeting under it",
 "mauer_gedenkstaette": "the Berlin Wall Memorial on Bernauer Strasse, a long strip of green grass marking the "
                        "former border, a row of tall thin rusted steel rods standing in a line where the wall "
                        "once was, a short preserved stretch of plain grey concrete wall segments, trees and "
                        "apartment buildings behind, quiet and respectful, a few small adult visitors walking "
                        "calmly, no barbed wire, no watchtower",
 "east_side_gallery": "a very long section of the former Berlin Wall along the river Spree, its concrete segments "
                      "painted with large bright abstract colour shapes, bold circles, waves, stripes and "
                      "triangles in cobalt, red, yellow and green, no figures, no faces, no writing, the river and "
                      "trees behind",
 "oberbaumbruecke": "the Oberbaum Bridge in Berlin, a double-deck red brick bridge with many arches over the river "
                    "Spree, two slender brick towers with pointed tops in the middle, a small yellow elevated "
                    "train crossing on the upper deck, the river in front",
}
PHOTO = {
 "photo_fernsehturm_spree": "a very tall slender concrete TV tower with a shining silver sphere rising above the "
                            "river Spree, a stone embankment and linden trees in the foreground",
 "photo_tor_pariser_platz": "a broad neoclassical sandstone gate with columns and a chariot sculpture of four "
                            "horses on top, seen from a wide empty cobbled square, plain classical buildings on "
                            "both sides",
 "photo_dom_lustgarten": "a big ribbed green copper cathedral dome above grey sandstone walls, seen across a green "
                         "lawn with a fountain and gravel paths",
 "photo_oberbaum_bank": "a double-deck red brick bridge with arches and two pointed brick towers seen from a grassy "
                        "riverbank, the river Spree calm in front, a small yellow elevated train on the top deck",
 "photo_wall_murals": "a long concrete wall by a river painted with large bright abstract colour shapes, circles, "
                      "waves and stripes in cobalt, red, yellow and green, no figures, no faces, no writing",
 "photo_reichstag_dome": "a modern round glass and steel dome on top of a massive grey sandstone building with a "
                         "blank columned portico, seen across a wide green lawn",
 "photo_trams_hackescher": "two yellow city trams without any advertising or writing meeting on a curve in front "
                           "of a red brick elevated railway station with arched windows, overhead wires, cobbles",
 "photo_bode_spree": "the rounded tip of an island in the river with a neo-baroque museum with a green copper "
                     "dome rising straight out of the water, a small stone bridge, calm slate blue water",
}
A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, "
     "clean geometric shapes, no gradients, crisp edges")
NEG_S = ("text, letters, words, german words, inscription, lettering, typography, sign, label, sticker, logo, "
         "brand name, watermark, signature, price tag, photo, photorealistic, blurry, low quality, multiple "
         "objects, hands, people, table, shelf, cast shadow, background scenery, flag, emblem, coat of arms, "
         "eagle, political symbol, military symbol, weapon, graffiti")
SOUV = {
 "souvenir_checkpoint": "a single small fragment of grey concrete with one side painted in bright abstract colour "
                        "patches of cobalt, red and yellow, mounted upright on a small clear square acrylic base",
 "souvenir_hackescher": "a single small model of a very tall slender grey TV tower with a shining silver sphere "
                        "near the top and a thin antenna, standing on a small round grey base",
 "souvenir_linden": "a single small brown plush teddy bear sitting upright, with a red knitted scarf, round ears "
                    "and black button eyes, plain and undecorated",
}
mode = sys.argv[1]
if mode == "style":
    for s in (2401, 2402):
        job(f"styleboard/berlin/intersection_s{s}", 1088, 1920, s,
            "orthographic top-down view looking straight down at a wide Berlin boulevard intersection in the "
            "afternoon, dark grey asphalt, signal yellow centre lines, white zebra crossings, pale grey concrete "
            "slab sidewalks, small cars seen from directly above driving on the right, a yellow tram on rails, "
            "tiny adult pedestrians from above, flat rooftops with thin black edges, white render, exposed "
            "concrete, cobalt blue and ochre facades, rows of linden trees, light from the top-left, short hard "
            f"shadows toward bottom-right. Style: {H_TOP}, {PAL}. {NOSIGN}.")
    for s in (2401, 2402):
        job(f"styleboard/berlin/postcard_s{s}", 1088, 1360, s,
            f"illustrated travel postcard of {P['fernsehturm']} in Berlin on a clear afternoon, the river "
            "Spree in front, vertical composition, full bleed illustration, the landmark is the main subject. "
            f"Style: {H}, {PAL}. {NOSIGN}.")
elif mode == "postcards":
    for k, v in P.items():
        for s in (2411, 2412):
            job(f"postcards/berlin/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Berlin on a clear afternoon, vertical composition, full "
                f"bleed illustration, the landmark is the main subject. Style: {H}, {PAL}. {NOSIGN}.")
elif mode == "photos":
    for k, v in PHOTO.items():
        for s in (2431, 2432):
            job(f"photos/berlin/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {v} in Berlin on a clear afternoon, vertical composition, full bleed "
                f"illustration, calm and uncluttered. Style: {H}, {PAL}. {NOSIGN}, {NOCAR}.",
                NEG + ", car, taxi, bus, vehicle")
elif mode == "souvenirs":
    for k, v in SOUV.items():
        for s in (2441, 2442):
            job(f"souvenirs/{k}_s{s}", 1024, 1024, s,
                f"a single souvenir object: {v}, seen from the front, centered, filling most of the frame, isolated "
                f"on a plain flat white background. Style: {A}, warm cheerful colors. Absolutely no text, no "
                "letters, no logos, no flags, no emblems.", NEG_S)
for j in out:
    print(json.dumps(j, ensure_ascii=False))
