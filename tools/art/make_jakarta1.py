#!/usr/bin/env python3
"""GTT Jakarta (style O, batik and tropical green): style board, 25 postcards, 8 photo spots and 3 souvenirs.
Prints JSONL for run_board.py. Ids = content/cities/jakarta/landmarks.yaml and spots.yaml (kind: photo|souvenir).
Original artwork, not a copy of any photo or poster; no readable text (no Indonesian words, no Latin letters,
no Chinese characters, no Arabic calligraphy), no logos, flags, the Garuda emblem, political, state or military
symbols and no brands (R10): towers named descriptively, Monas only as architecture, ojek riders in plain jackets
without app logos. Traffic drives on the left. Figures small, adult and featureless.
  python3 make_jakarta1.py style|postcards|photos|souvenirs
Batches: board s2701-2702, postcards s2711-2712, fixes s2721+, photos s2731-2732, souvenirs s2741-2742."""
import json, sys

O = ("flat vector illustration, travel poster style, flat solid color fills, no gradients, clean geometric "
     "shapes, crisp edges, gentle flattened perspective, subtle batik-inspired pattern accents, original artwork")
O_TOP = ("flat solid color fills, clean flat vector game art seen from directly above, crisp clean shapes, "
         "no gradients, no outlines")
PAL = ("strictly limited palette: warm cream like undyed cotton, batik indigo blue, soga brown, dark tropical "
       "green, terracotta roof red, monsoon grey, warm sand, golden yellow used only for small accents")
NOSIGN = ("absolutely no text anywhere, no letters, no Indonesian words, no Arabic calligraphy, no Chinese "
          "characters, no numbers, no inscriptions, no signs with writing, plain blank shop fronts and awnings, "
          "no street name plates, no billboards, no logos, no flags, no red and white banners, no emblems, "
          "plain blank walls")
NOCAR = "no cars, no taxis, no buses, no motorbikes, no vehicles"
NEG = ("text, letters, words, indonesian words, latin letters, arabic script, arabic calligraphy, chinese "
       "characters, hanzi, numbers, digits, inscription, typography, caption, headline, title, glyphs, writing, "
       "calligraphy, plaque with writing, signboard, shop sign, street name sign, warung sign, menu board, "
       "billboard, banner, advertisement, logo, app logo, ride hailing jacket logo, brand name, bank logo, company "
       "name, watermark, signature, license plate, flag, flagpole, national flag, red and white flag, red and "
       "white bunting, garuda, eagle emblem, emblem, coat of arms, political symbol, portrait of a leader, "
       "statue of a leader, soldier, police, military, weapon, gradient, airbrush, photo, photorealistic, 3d "
       "render, blurry, low quality, deformed, child, nsfw, mockup, printed caption, small print in the margin, "
       "artist signature, frame with text, border")
out = []


def job(name, w, h, seed, prompt, neg=NEG):
    out.append({"name": name, "w": w, "h": h, "seed": seed, "model": "qwen", "prompt": prompt, "neg": neg})


P = {
 "monas": "the National Monument in Jakarta, a tall slender white marble obelisk with tapering sides rising from a "
          "wide square cup-shaped platform, crowned by a golden flame sculpture, standing in a vast green park "
          "with tall trees and wide paths, completely plain stone without any relief or writing",
 "istiqlal": "the Istiqlal Mosque, a huge modern white marble mosque with a large plain smooth dome on a square "
             "hall, a single very tall slender white minaret with a thin steel spire, long open colonnades of "
             "square white columns, tropical trees and a river in front, no writing anywhere",
 "jakarta_cathedral": "the Jakarta Cathedral, a pale grey neo-Gothic church with two tall slender openwork spires "
                      "of dark grey cast iron in front and a smaller central spire, pointed arched windows and a "
                      "rose window, palm trees around it",
 "fatahillah_square": "Fatahillah Square in Old Batavia, a wide open cobbled square with a small domed bronze "
                      "fountain pavilion in the middle, surrounded by white Dutch colonial buildings with "
                      "terracotta roofs and green shutters, rows of colorful old bicycles for rent and small adult "
                      "walkers wearing wide straw hats",
 "jakarta_history_museum": "the old Batavia city hall, a long white two-storey Dutch colonial building with a "
                           "steep terracotta hipped roof, rows of tall green-shuttered windows, a central porch "
                           "and a small white octagonal cupola with a dome on top, a cobbled square in front",
 "wayang_museum": "a narrow Dutch colonial townhouse with a white stepped gable facade, tall green shutters and a "
                  "dark wooden door on a cobbled square, a few flat wayang shadow puppet silhouettes as decoration "
                  "in a plain window",
 "ceramics_museum_jakarta": "a white neoclassical colonial courthouse with a portico of eight tall white columns "
                            "and a plain triangular pediment, terracotta roof, wide steps, tropical trees beside it",
 "toko_merah": "the Red House by the old canal, a wide two-storey Dutch colonial merchant house with walls of deep "
               "oxblood red brick, tall white-framed windows with dark green shutters and a steep dark tile roof",
 "kota_intan_bridge": "the Kota Intan drawbridge, a small old Dutch wooden drawbridge painted deep red with two "
                      "tall timber towers and chains over a narrow green canal, old colonial warehouses behind",
 "sunda_kelapa": "the old harbour of Sunda Kelapa, a long quay lined with huge traditional wooden pinisi "
                 "schooners with high curved bows, tall masts and rigging, hulls painted in bold stripes of "
                 "blue, red, white and green without any letters, small adult dockworkers carrying sacks on a "
                 "wooden plank",
 "menara_syahbandar": "the old harbourmaster's lookout tower, a small slim square white tower with a pyramid "
                      "terracotta roof and tiny windows, leaning very slightly, next to a sea wall and old "
                      "warehouses, masts of wooden ships beyond",
 "museum_bahari": "the old maritime museum, long whitewashed Dutch East India warehouses with thick walls, tiny "
                  "barred windows and very steep dark terracotta roofs, a wooden boat on display in the courtyard",
 "jakarta_kota_station": "the old Jakarta Kota railway station, a white Art Deco station building with a tall "
                         "central hall under a wide arched roof, horizontal bands, long low wings and a plain "
                         "forecourt with palm trees, no clock numerals and no writing",
 "gereja_sion": "the Sion Church, a small old white Dutch colonial church with thick plain walls, a steep "
                "terracotta tiled hipped roof, tall dark wooden doors and arched windows, frangipani trees and "
                "old plain gravestones in the garden",
 "vihara_dharma_bhakti": "a traditional Chinese temple in Glodok, a low building with vermilion red pillars, "
                         "upswept curved dark tile roofs with dragon ridges, hanging round red lanterns without "
                         "writing, curls of incense smoke drifting from a large bronze incense burner in the yard",
 "national_museum_jakarta": "the National Museum, a white neoclassical building with a long portico of tall "
                            "white Doric columns and a plain triangular pediment, a small stone elephant statue "
                            "in front on a lawn, tropical trees",
 "national_gallery_jakarta": "the National Gallery, a white neoclassical colonial building with a portico of "
                             "white columns and a plain pediment, wide green lawn with modern sculptures and tall "
                             "trees around",
 "gedung_kesenian_jakarta": "the Jakarta Arts Building, an elegant white colonial theatre with a columned "
                            "portico, arched windows and a plain pediment, ornate lamp posts in front, at dusk "
                            "with warm windows",
 "pasar_baru": "the Pasar Baru market street, a long pedestrian shopping street of two-storey old shophouses with "
               "colourful facades, a large ornate white gateway arch with curved Chinese and Dutch style roofs "
               "over the entrance completely without writing, plain awnings, bolts of colourful batik cloth "
               "hanging in shop fronts, small adult shoppers",
 "lapangan_banteng": "Lapangan Banteng, a large city park with wide lawns, palm trees and a plaza with a long "
                     "musical fountain with jets of water arranged in a long pool, stepped stone seating "
                     "terraces, white colonial buildings at the edge, no monument and no statue",
 "gambir_station": "Gambir railway station, a long modern elevated station building painted pale green with a "
                   "row of round columns and a long flat canopy, a plain commuter train on the viaduct, palm trees",
 "taman_suropati": "Taman Suropati, an elegant small oval park in Menteng with huge shady old trees, a round "
                   "fountain, rows of modern abstract sculptures and stone benches, small adult people playing "
                   "violins under the trees",
 "taman_ismail_marzuki": "Taman Ismail Marzuki arts centre, a striking modern cultural building with a huge "
                         "curved white facade, a round planetarium dome beside it, a plaza with small adult "
                         "visitors and tropical trees",
 "selamat_datang": "the Welcome Monument at the Bundaran HI roundabout, a tall slim column with a bronze sculpture "
                   "of a man and a woman waving on top, in the middle of a large round blue fountain with water "
                   "jets, glass skyscrapers around the roundabout, completely plain and unbranded",
 "gelora_bung_karno": "the main stadium of Gelora Bung Karno in Senayan, a huge oval stadium with a giant ring "
                      "shaped steel roof seen from outside, tall slanted columns around it, green parkland and "
                      "palm trees, no writing and no logos",
}
PHOTO = {
 "photo_monas_lawn": "a vast green lawn with deer under tall trees and in the distance a tall white obelisk "
                     "crowned by a golden flame, clear blue tropical sky",
 "photo_istiqlal_cathedral": "a large white modern mosque with a smooth dome and a slender minaret facing a pale "
                             "grey neo-Gothic cathedral with dark openwork spires across a leafy street, palm trees",
 "photo_pinisi_harbour": "a row of huge wooden pinisi schooners with high curved bows and tall masts moored side "
                         "by side at an old harbour quay, hulls in bold blue, red and green stripes without letters",
 "photo_fatahillah_bikes": "a row of old bicycles painted in bright pastel colours with matching wide-brimmed "
                           "hats hanging on the handlebars on a cobbled colonial square, white colonial buildings",
 "photo_kota_intan": "an old red wooden drawbridge with two timber towers over a quiet green canal, old colonial "
                     "warehouses and palm trees reflecting in the water",
 "photo_thamrin_skyline": "a round fountain with water jets and a tall slender column with a waving bronze couple "
                          "on top, surrounded by glass skyscrapers at golden hour, no logos on any tower",
 "photo_petak_sembilan": "a narrow old lane with a red Chinese temple, round red lanterns without writing and "
                         "thick curls of incense smoke, small market stalls with plain awnings",
 "photo_sudirman_towers": "a wide tree-lined boulevard canyon of very tall modern glass skyscrapers at blue "
                          "hour, a pedestrian bridge with plain railings, no logos on any tower",
}
A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, "
     "clean geometric shapes, no gradients, crisp edges")
NEG_S = ("text, letters, words, indonesian words, arabic script, chinese characters, inscription, lettering, "
         "typography, calligraphy, sign, label, sticker, logo, brand name, watermark, signature, price tag, photo, "
         "photorealistic, blurry, low quality, multiple objects, hands, people, table, shelf, cast shadow, "
         "background scenery, flag, garuda, emblem, political symbol, weapon, keris dagger")
SOUV = {
 "souvenir_batik_pasar_baru": "a single neatly folded square of batik cotton cloth with an indigo and soga brown "
                              "parang pattern of diagonal wavy bands on a cream ground, tied with a thin brown "
                              "ribbon",
 "souvenir_wayang_kota": "a single flat wayang kulit shadow puppet figure of an elegant abstract hero in profile, "
                         "intricately perforated painted leather in gold, red and black, mounted on a slim "
                         "brown horn stick, standing upright",
 "souvenir_kites_glodok": "a single traditional diamond-shaped paper kite with a bamboo frame, bright red and "
                          "golden yellow geometric panels and a long tail of small paper bows, completely plain "
                          "with no writing",
}
mode = sys.argv[1]
if mode == "style":
    for s in (2701, 2702):
        job(f"styleboard/jakarta/intersection_s{s}", 1088, 1920, s,
            "orthographic top-down view looking straight down at a busy Jakarta street intersection in the "
            "afternoon, monsoon grey asphalt, golden yellow centre lines, white zebra crossings, warm sand "
            "paved sidewalks, small cars seen from directly above driving on the left side of the road, a few "
            "small light blue taxis and many tiny motorbikes with riders in plain jackets, tiny adult "
            "pedestrians from above, terracotta tile roofs of low houses mixed with flat roofs of tall towers, "
            "cream, indigo and soga brown facades, dark green tropical trees, light from the top-left, short "
            f"hard shadows toward bottom-right. Style: {O_TOP}, {PAL}. {NOSIGN}.")
    for s in (2701, 2702):
        job(f"styleboard/jakarta/postcard_s{s}", 1088, 1360, s,
            f"illustrated travel postcard of {P['monas']} in Jakarta in the golden afternoon light, vertical "
            "composition, full bleed illustration, the landmark is the main subject. "
            f"Style: {O}, {PAL}. {NOSIGN}.")
elif mode == "postcards":
    for k, v in P.items():
        for s in (2711, 2712):
            job(f"postcards/jakarta/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Jakarta in the golden afternoon light, vertical "
                f"composition, full bleed illustration, the landmark is the main subject. Style: {O}, {PAL}. "
                f"{NOSIGN}.")
elif mode == "photos":
    for k, v in PHOTO.items():
        for s in (2731, 2732):
            job(f"photos/jakarta/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {v} in Jakarta in the golden afternoon light, vertical composition, "
                f"full bleed illustration, calm and uncluttered. Style: {O}, {PAL}. {NOSIGN}, {NOCAR}.",
                NEG + ", car, taxi, bus, motorbike, scooter, vehicle")
elif mode == "fix1":
    # Review of b4 (2026-12-11): small red-and-white flags, bunting and banners on nearly every building,
    # names on facades, prams in Fatahillah Square. Re-render without them (seeds 2721-2722, 2733-2734).
    CLEAN = ("full bleed illustration edge to edge with no border, no flags anywhere, no flagpoles, no bunting, no "
             "pennants, no red-and-white banners or streamers, blank facades without names or plaques, no shop "
             "signs, plain blank shopfronts, no prams or walkers")
    NEGF = (NEG + ", flag, national flag, flagpole, bunting, pennant, banner, streamer, red and white stripes "
            "hanging, plaque, name on the facade, signboard, lettering, frame, border, pram, stroller")
    for k in ("ceramics_museum_jakarta", "fatahillah_square", "istiqlal", "jakarta_cathedral", "jakarta_history_museum",
              "jakarta_kota_station", "kota_intan_bridge", "lapangan_banteng", "menara_syahbandar", "museum_bahari",
              "national_gallery_jakarta", "national_museum_jakarta", "pasar_baru", "selamat_datang",
              "taman_ismail_marzuki", "toko_merah"):
        for s in (2721, 2722):
            job(f"postcards/jakarta/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {P[k]} in Jakarta in warm late afternoon sun, vertical composition, "
                f"the landmark is the main subject. Style: {O}, {PAL}. {CLEAN}. {NOSIGN}.", NEGF)
    for k in ("photo_istiqlal_cathedral", "photo_kota_intan", "photo_pinisi_harbour", "photo_thamrin_skyline"):
        for s in (2733, 2734):
            job(f"photos/jakarta/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {PHOTO[k]} in Jakarta in warm late afternoon sun, vertical composition, "
                f"calm and uncluttered. Style: {O}, {PAL}. {CLEAN}. {NOSIGN}.", NEGF)
elif mode == "fix2":
    # fix1 named the unwanted things in the positive prompt and Qwen-Image drew them (frames, prams, more flags).
    # fix2: a positive prompt that only describes what to draw; everything unwanted in the negative prompt only
    # (seeds 2723-2724, 2735-2736).
    NEGF = (NEG + ", flag, national flag, flagpole, bunting, pennant, banner, streamer, red and white stripes "
            "hanging, plaque, name on the facade, signboard, shop sign, lettering, frame, border, margin, ornamental "
            "frame, pram, stroller, baby carriage, car, motorbike, vehicle")
    for k in ("ceramics_museum_jakarta", "fatahillah_square", "istiqlal", "jakarta_cathedral", "jakarta_history_museum",
              "jakarta_kota_station", "kota_intan_bridge", "lapangan_banteng", "menara_syahbandar", "museum_bahari",
              "national_gallery_jakarta", "national_museum_jakarta", "pasar_baru", "selamat_datang",
              "taman_ismail_marzuki", "toko_merah"):
        for s in (2723, 2724):
            job(f"postcards/jakarta/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {P[k]}, warm late afternoon sun, clear sky, vertical composition, "
                f"full bleed illustration, the landmark is the main subject, a few small adult people walking. "
                f"Style: {O}, {PAL}.", NEGF)
    for k in ("photo_istiqlal_cathedral", "photo_kota_intan", "photo_pinisi_harbour", "photo_thamrin_skyline"):
        for s in (2735, 2736):
            job(f"photos/jakarta/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {PHOTO[k]}, warm late afternoon sun, clear sky, vertical composition, "
                f"full bleed illustration, calm and uncluttered. Style: {O}, {PAL}.", NEGF)
elif mode == "souvenirs":
    for k, v in SOUV.items():
        for s in (2741, 2742):
            job(f"souvenirs/{k}_s{s}", 1024, 1024, s,
                f"a single souvenir object: {v}, seen from the front, centered, filling most of the frame, isolated "
                f"on a plain flat white background. Style: {A}, warm cheerful colors. Absolutely no text, no "
                "letters, no logos.", NEG_S)
for j in out:
    print(json.dumps(j, ensure_ascii=False))
