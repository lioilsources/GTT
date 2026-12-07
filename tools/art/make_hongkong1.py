#!/usr/bin/env python3
"""GTT Hong Kong (style H, neon night over the harbour): style board, 25 postcards, 8 photo spots and 3 souvenirs.
Prints JSONL for run_board.py. Ids = content/cities/hongkong/landmarks.yaml and spots.yaml (kind: photo|souvenir).
Original artwork, not a copy of any photo or poster; no readable text (no Chinese characters, no Latin letters),
no logos, flags, political or state symbols and no brands (R10): towers named descriptively, ferries without
operator marks, neon signs as abstract glowing shapes only. Figures small, adult and featureless.
  python3 make_hongkong1.py style|postcards|photos|souvenirs|fix1|fix2|...
Batches: board s21-22, postcards s1501-1502, fixes s1511+, photos s1531-1532, souvenirs s1541-1542;
pick and flat repairs in hongkong_pick.json (post_hongkong.py)."""
import json, sys

H = ("flat vector illustration, travel poster style, flat solid color fills, no gradients, clean geometric "
     "shapes, crisp edges, gentle flattened perspective, glowing neon accent lines, original artwork")
H_TOP = ("flat solid color fills, clean flat vector game art seen from directly above, crisp clean shapes, "
         "no gradients, no outlines")
PAL = ("strictly limited palette: deep harbour blue-green night sky and water, dark teal shadows, jade green, "
       "vermilion red, tram green, bamboo yellow and warm window light, magenta neon used only for small accents")
NOSIGN = ("absolutely no text anywhere, no letters, no Chinese characters, no numbers, no inscriptions, no signs "
          "with writing, neon signs only as abstract glowing shapes (circles, stripes, waves), no billboards, no "
          "logos, no flags, no emblems, plain blank walls")
NOCAR = "no cars, no taxis, no buses, no vehicles"
NEG = ("text, letters, words, chinese characters, kanji, hanzi, latin letters, numbers, digits, inscription, "
       "typography, caption, headline, title, glyphs, writing, calligraphy, couplet scroll, plaque with writing, "
       "signboard, shop sign, neon sign with letters, billboard, banner, advertisement, logo, brand name, bank "
       "logo, company name, watermark, signature, license plate, flag, flagpole, national flag, emblem, coat of "
       "arms, star symbol, bauhinia flower emblem, political symbol, portrait of a leader, soldier, police, weapon, "
       "gradient, airbrush, photo, photorealistic, 3d render, blurry, low quality, deformed, child, nsfw, mockup, "
       "printed caption, small print in the margin, artist signature, frame with text, border")
out = []


def job(name, w, h, seed, prompt, neg=NEG):
    out.append({"name": name, "w": w, "h": h, "seed": seed, "model": "qwen", "prompt": prompt, "neg": neg})


P = {
 "central_ferry_pier": "the Central ferry piers on the Hong Kong harbour front, a row of long low pier buildings "
                       "with pale cream walls and pitched green roofs, a small green and white double-ended "
                       "passenger ferry docking, the glittering skyscraper skyline behind",
 "tst_ferry_pier": "the Tsim Sha Tsui ferry pier at the tip of Kowloon, a low pier with a green roof, a small green "
                   "and white double-ended passenger ferry with plain hull and no markings leaving across the "
                   "harbour, the island skyline across the water",
 "clock_tower": "the old red brick and pale granite railway clock tower in Tsim Sha Tsui, a tall square tower with "
                "a plain clock face with simple marks and no numerals and a small cupola, standing on the harbour "
                "promenade with palm trees",
 "victoria_peak": "the view from Victoria Peak at blue hour, a modern lookout building with a wide upturned bowl "
                  "shaped roof on the summit, steep green hills dropping down to a dense forest of glowing "
                  "skyscrapers and the harbour",
 "man_mo_temple": "the small Man Mo Temple on Hollywood Road, a low traditional Chinese temple with grey brick "
                  "walls, green glazed tile roofs with curved ridges and small ceramic figurines, a plain blank red "
                  "lintel over the doorway, large spiral incense coils hanging inside, warm smoky light",
 "mid_levels_escalator": "the long covered outdoor escalator climbing a steep narrow hillside street in Hong Kong, "
                         "a glass roofed walkway on slender columns above the lane, old tenement buildings with "
                         "small balconies on both sides, a few small adult commuters",
 "old_supreme_court": "the old Supreme Court building in Central, a neoclassical granite building with a central "
                      "dome, colonnades of Ionic columns and a shallow pediment, palm trees and small skyscrapers "
                      "around it, no statue on the roof",
 "tai_kwun": "the Tai Kwun heritage compound, a former police station of red brick with long white colonnaded "
             "verandas around a large paved parade ground courtyard with a big old mango tree, small adult "
             "visitors",
 "st_johns_cathedral": "St John's Cathedral in Central, a small pale cream Victorian Gothic church with a square "
                       "tower and tall pointed windows among tropical trees, modern glass towers rising behind",
 "hong_kong_park": "Hong Kong Park, a lush tropical garden with a pond, a waterfall over rocks, a large domed "
                   "glass greenhouse and a mesh aviary, tall glass skyscrapers rising behind the trees",
 "flagstaff_house": "a white colonial Greek Revival house with deep two-storey verandas and green louvred "
                    "shutters set among tropical trees in a park, skyscrapers behind, no flagpole",
 "triangle_tower": "a very tall angular skyscraper whose glass facade is divided into big triangles by bold "
                   "white diagonal cross bracing, rising in staggered prism-shaped steps to a sloping top with two "
                   "thin masts, completely plain and unbranded, seen from below among palm trees",
 "central_plaza": "a very tall slender skyscraper with a triangular footprint, its glass facade striped in gold "
                  "and silver bands, topped by a glass pyramid with a thin mast, on the Wan Chai waterfront",
 "convention_centre": "a large low exhibition centre on a peninsula jutting into the harbour, a sweeping curved "
                      "roof like a seabird's wings over tall glass walls, the harbour water around it",
 "blue_house": "the Blue House in Wan Chai, a four-storey old tenement painted bright blue with wooden balconies, "
               "green railings and potted plants, on a narrow sloping street",
 "pak_tai_temple": "the Pak Tai Temple in Wan Chai, a traditional Chinese temple with grey stone walls, green "
                   "glazed tile roofs with ornate curving ridges and ceramic figures, a plain red doorway with "
                   "blank lintel, up a few steps from a small square, warm lanterns without writing",
 "noonday_gun": "a small polished antique ship's cannon behind a low railing in a tiny waterfront garden, a "
                "typhoon shelter with moored white yachts and sampans behind, the harbour and skyline in the "
                "distance",
 "victoria_park": "Victoria Park in Causeway Bay, wide green lawns, rows of palm and banyan trees, a pond and "
                  "footpaths, surrounded by dense tall residential towers with lit windows",
 "tin_hau_temple": "a small traditional Tin Hau temple, a low grey brick building with green glazed tile roofs "
                   "and curved ridges decorated with colorful ceramic figures, a plain red doorway, a banyan tree "
                   "and a small square in front",
 "cultural_centre": "the Hong Kong Cultural Centre, a long windowless building clad in pale pink tiles with a "
                    "dramatic sweeping curved sloping roof, next to an old red brick clock tower on the harbour "
                    "promenade",
 "space_museum": "the Hong Kong Space Museum, a large white egg-shaped dome building on the Tsim Sha Tsui "
                 "waterfront, palm trees and a plaza in front",
 "harbour_promenade": "the Tsim Sha Tsui harbour promenade at night, a wide waterfront walkway with railings and "
                      "lamps, small adult strollers, across the water the glittering island skyline with beams of "
                      "light and the dark green hills behind",
 "temple_street": "the Temple Street night market, a narrow street lined with stalls under red and green canvas "
                  "canopies, strings of warm light bulbs and hanging paper lanterns without writing, small adult "
                  "shoppers, plain stall fronts",
 "kowloon_park": "Kowloon Park, a tropical garden with a lake where pink flamingos wade, banyan trees, a curved "
                 "footbridge and tall towers of Nathan Road behind",
 "ladies_market": "a busy street market in Mong Kok, two rows of stalls under striped red, green and yellow "
                  "canvas awnings with colorful clothes, bags and toys hanging, dense tall tenements with air "
                  "conditioners above, small adult shoppers",
}
PHOTO = {
 "photo_peak_skyline": "the view from a high mountain lookout over a dense forest of glowing skyscrapers along a "
                       "harbour at blue hour, green slopes in the foreground",
 "photo_harbour_tst": "the Hong Kong harbour seen from the Kowloon promenade, the island skyline of tall towers "
                      "across the water, a small green and white ferry crossing, palm trees",
 "photo_tram_des_voeux": "a narrow double-decker tram painted plain green and cream, with no advertising and no "
                         "writing, running on a city street between tall buildings, overhead wires",
 "photo_escalator_lanes": "a steep narrow hillside lane with stone steps, a covered outdoor escalator above, old "
                          "tenements with small balconies and potted plants",
 "photo_neon_nathan": "a busy main road at night lined with tall buildings, many glowing neon signs hanging over "
                      "the street shown only as abstract colorful glowing shapes, circles, stripes and wavy lines, "
                      "nothing readable",
 "photo_wan_chai_market": "an open-air street market in an old district, stalls under striped canvas awnings "
                          "heaped with colorful fruit and vegetables in baskets, no labels, tenements above",
 "photo_flower_market": "a street of flower shops with buckets of orchids, roses and lilies spilling onto the "
                        "pavement and potted bamboo and small orange trees, no shop signs",
 "photo_bird_garden": "a small traditional Chinese garden with a moon gate, round bamboo bird cages hanging from "
                      "tree branches, potted plants and a winding path",
}
A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, "
     "clean geometric shapes, no gradients, crisp edges")
NEG_S = ("text, letters, words, chinese characters, kanji, hanzi, inscription, lettering, typography, calligraphy, "
         "sign, label, sticker, logo, brand name, watermark, signature, price tag, photo, photorealistic, blurry, "
         "low quality, multiple objects, hands, people, table, shelf, cast shadow, background scenery, flag, "
         "emblem, political symbol, weapon")
SOUV = {
 "souvenir_jade_market": "a single round green jade bangle bracelet standing upright, smooth translucent jade "
                         "green stone with lighter swirls",
 "souvenir_tea_house": "a single small round brown clay teapot with a short curved spout, a loop handle and a "
                       "lid with a small knob, plain and undecorated",
 "souvenir_temple_street": "a single round red paper lantern with thin golden ribs, a golden cap at the top and "
                           "bottom and a short red tassel hanging below, completely plain with no writing",
}
mode = sys.argv[1]
if mode == "style":
    for s in (21, 22):
        job(f"styleboard/hongkong/intersection_s{s}", 1088, 1920, s,
            "orthographic top-down view looking straight down at a dense Hong Kong street intersection at dusk, "
            "dark blue-grey asphalt, bamboo yellow centre lines, white zebra crossings, grey-green paved "
            "sidewalks, small cars seen from directly above driving on the left, a few small red taxis, tiny "
            "adult pedestrians from above, flat rooftops of tall towers with water tanks and small gardens, "
            "jade, vermilion and pale facades, a few green trees, light from the top-left, short hard shadows "
            f"toward bottom-right. Style: {H_TOP}, {PAL}. {NOSIGN}.")
    for s in (21, 22):
        job(f"styleboard/hongkong/postcard_s{s}", 1088, 1360, s,
            f"illustrated travel postcard of {P['clock_tower']} in Hong Kong at blue hour, the island skyline "
            "across the harbour behind, vertical composition, full bleed illustration, the landmark is the main "
            f"subject. Style: {H}, {PAL}. {NOSIGN}.")
elif mode == "postcards":
    for k, v in P.items():
        for s in (1501, 1502):
            job(f"postcards/hongkong/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Hong Kong at dusk, vertical composition, full bleed "
                f"illustration, the landmark is the main subject. Style: {H}, {PAL}. {NOSIGN}.")
elif mode == "photos":
    for k, v in PHOTO.items():
        for s in (1531, 1532):
            job(f"photos/hongkong/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {v} in Hong Kong at dusk, vertical composition, full bleed "
                f"illustration, calm and uncluttered. Style: {H}, {PAL}. {NOSIGN}, {NOCAR}.",
                NEG + ", car, taxi, bus, vehicle")
elif mode == "souvenirs":
    for k, v in SOUV.items():
        for s in (1541, 1542):
            job(f"souvenirs/{k}_s{s}", 1024, 1024, s,
                f"a single souvenir object: {v}, seen from the front, centered, filling most of the frame, isolated "
                f"on a plain flat white background. Style: {A}, warm cheerful colors. Absolutely no text, no "
                "letters, no Chinese characters, no logos.", NEG_S)
elif mode == "fix1":  # fix 1 (s1511-1512): v1 had red flags on roofs and masts, baby strollers ("strollers"),
    # a statue and lettering on the court, lettering on the museum, Chinese characters in the market, white frames
    PEOPLE = "a few small adult pedestrians walking"
    NOFLAG = ("bare rooftops and bare masts, nothing flying from any pole, no flagpoles, full bleed edge to edge "
              "without any white border")
    FIX1 = {
     "flagstaff_house": P["flagstaff_house"] + ", a plain bare hipped roof",
     "mid_levels_escalator": P["mid_levels_escalator"] + ", no trains, no trams",
     "old_supreme_court": ("the old Supreme Court building in Central, a neoclassical granite building with a "
                           "central dome with a plain rounded top, colonnades of Ionic columns and a blank "
                           "pediment, palm trees and skyscrapers around it"),
     "harbour_promenade": P["harbour_promenade"].replace("small adult strollers", PEOPLE),
     "space_museum": P["space_museum"] + ", the dome and walls completely blank and smooth",
     "temple_street": ("the Temple Street night market, a narrow street lined with stalls under red and green "
                       "canvas canopies, strings of warm round light bulbs and plain round red paper lanterns, "
                       f"{PEOPLE}, plain blank stall fronts, neon only as plain circles and wavy lines"),
     "tst_ferry_pier": P["tst_ferry_pier"],
     "noonday_gun": P["noonday_gun"],
    }
    for k, v in FIX1.items():
        for s in (1511, 1512):
            job(f"postcards/hongkong/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Hong Kong at dusk, vertical composition, full bleed "
                f"illustration, the landmark is the main subject. Style: {H}, {PAL}. {NOSIGN}, {NOFLAG}.",
                NEG + ", red flag, pennant, banner on a pole, flag on a roof, flag on a mast, stroller, pram, "
                "baby carriage, statue, sculpture, white border, picture frame, poster margin, letters on the "
                "building, museum name")
elif mode == "photofix1":  # photo fix 1 (s1533-1534): red flags on roofs and masts, small cars on a hill road
    NOFLAG = "bare rooftops and bare masts, nothing flying from any pole, no flagpoles, no roads with traffic"
    for k in ("photo_harbour_tst", "photo_peak_skyline", "photo_wan_chai_market"):
        for s in (1533, 1534):
            job(f"photos/hongkong/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {PHOTO[k]} in Hong Kong at dusk, vertical composition, full bleed "
                f"illustration, calm and uncluttered. Style: {H}, {PAL}. {NOSIGN}, {NOCAR}, {NOFLAG}.",
                NEG + ", car, taxi, bus, vehicle, red flag, pennant, banner on a pole, flag on a roof, flag on a "
                "mast")
for j in out:
    print(json.dumps(j, ensure_ascii=False))
