#!/usr/bin/env python3
"""GTT London (style K, London brick and the double-decker): style board, 25 postcards, 8 photo spots and 3
souvenirs. Prints JSONL for run_board.py. Ids = content/cities/london/landmarks.yaml and spots.yaml
(kind: photo|souvenir). Original artwork, not a copy of any photo or poster; no readable text (no Latin
letters, no street name plates, no shop fascias, no bus route numbers or destination blinds, no adverts), no
logos (not even the circle-and-bar metro symbol), no flags, no royal or state symbols (no crowns, no coats of
arms, no guards in uniform, no police) and no brands (R10): towers named descriptively, buses and cabs plain.
Traffic drives on the left in every street scene. Figures small, adult and featureless.
  python3 make_london1.py style|postcards|photos|souvenirs
Batches: board s2301-2302, postcards s2311-2312, photos s2331-2332, souvenirs s2341-2342."""
import json, sys

K = ("flat vector illustration, travel poster style, flat solid color fills, no gradients, clean geometric "
     "shapes, crisp edges, gentle flattened perspective, soft overcast light, original artwork")
K_TOP = ("flat solid color fills, clean flat vector game art seen from directly above, crisp clean shapes, "
         "no gradients, no outlines")
PAL = ("strictly limited palette: warm pale Portland stone, soot-darkened red brick and yellow-grey stock "
       "brick, cream stucco, dark slate grey roofs, deep racing green trees and lawns, muted brown-grey river "
       "water, soft pale grey overcast sky, pillar-box red used only for small accents")
NOSIGN = ("absolutely no text anywhere, no letters, no numbers, no inscriptions, no street name plates, no shop "
          "signs, blank shop fronts, no billboards, no advertising screens, no posters, no logos, no circular "
          "metro symbols, no flags, no crowns, no coats of arms, no emblems, plain blank walls")
NOCAR = "no cars, no taxis, no buses, no vehicles"
LEFT = "all traffic driving on the left-hand side of the road"
NEG = ("text, letters, words, latin letters, numbers, digits, inscription, typography, caption, headline, title, "
       "writing, plaque with writing, street name plate, signboard, shop sign, shop fascia lettering, pub sign, "
       "billboard, advertising screen, banner, advertisement, poster, logo, brand name, underground roundel, "
       "red circle with a blue bar, metro logo, bus route number, destination blind with writing, taxi roof "
       "sign with writing, license plate, watermark, signature, flag, flagpole, union flag, union jack, national "
       "flag, royal standard, crown, coat of arms, royal emblem, lion and unicorn crest, emblem, political "
       "symbol, portrait of a monarch, guardsman, bearskin hat, red tunic guard, soldier, police, weapon, cars "
       "driving on the right, gradient, airbrush, photo, photorealistic, 3d render, blurry, low quality, "
       "deformed, child, nsfw, mockup, printed caption, small print in the margin, artist signature, frame with "
       "text, border")
out = []


def job(name, w, h, seed, prompt, neg=NEG):
    out.append({"name": name, "w": w, "h": h, "seed": seed, "model": "qwen", "prompt": prompt, "neg": neg})


P = {
 "big_ben": "the tall Gothic Revival clock tower of Big Ben in honey-coloured stone with an ornate gilded belfry "
            "and a slender pointed spire, a large pale clock face with simple marks and no numerals on each side, "
            "plane trees and the Thames in front",
 "westminster_abbey": "Westminster Abbey, a great Gothic church of pale grey stone with two tall square west "
                      "towers, a big rose window and pointed arches, flying buttresses, a green lawn and old "
                      "trees in front, no statues in focus",
 "london_eye": "the London Eye, a giant white observation wheel with a thin spoked rim and small oval glass "
               "capsules, leaning over the river Thames on the South Bank, trees along the embankment",
 "buckingham_palace": "Buckingham Palace, a long pale Portland stone neoclassical facade with a central portico "
                      "of columns and a balustraded roofline, tall black iron railings with plain gilded tips "
                      "and blank gates, a round flower bed and a white marble fountain in front, a bare roof "
                      "with nothing flying from it, no guards",
 "st_jamess_park": "St James's Park, a long curving lake with willow trees and rush beds, white pelicans and "
                   "ducks on the water, a slim blue painted footbridge, striped deckchairs on the lawn, a "
                   "distant pale stone palace facade through the trees",
 "hyde_park": "Hyde Park, wide green lawns with huge old plane trees, the long Serpentine lake with small blue "
              "rowing boats and a stone bridge of five arches, small adult walkers on gravel paths",
 "marble_arch": "Marble Arch, a white marble triumphal arch with three arched openings and plain Corinthian "
                "columns, standing alone on a green lawn island with plane trees, city buildings behind",
 "trafalgar_square": "Trafalgar Square, a wide paved square with two large round stone fountains splashing, "
                     "stone balustrades and broad steps, the long colonnaded portico of a stone gallery with a "
                     "small dome on the north side, pigeons and small adult visitors",
 "national_gallery": "the National Gallery, a long low neoclassical stone building with a central portico of "
                     "tall Corinthian columns, a triangular blank pediment and a small dome, broad steps and a "
                     "terrace above a paved square with a fountain",
 "piccadilly_circus": "Piccadilly Circus, a busy junction where curved stone buildings meet, one curved corner "
                      "covered by big glowing panels showing only abstract colour fields, a small bronze fountain "
                      "on steps with a slender winged figure on top, small adult people sitting on the steps",
 "covent_garden_market": "Covent Garden Market, a long neoclassical market hall with a tall glass and iron "
                         "roof on stone columns, a cobbled piazza in front with a street performer's small "
                         "crowd of adults, the plain portico of a church with a big overhanging roof",
 "somerset_house": "Somerset House, a grand neoclassical palace of pale stone around a huge paved courtyard "
                   "with rows of small dancing water jets, arched windows and a central portico with a small "
                   "dome, nothing on the roof",
 "british_museum": "the British Museum, a huge Greek Revival front of pale stone with a long colonnade of Ionic "
                   "columns and a big blank triangular pediment, wide steps and a front lawn with trees",
 "st_pauls_cathedral": "St Paul's Cathedral, a great English Baroque church of white Portland stone with a "
                       "huge grey lead dome ringed by columns, a small golden lantern on top, two "
                       "ornate west towers and a two-storey columned portico, plane trees around",
 "the_monument": "the Monument to the Great Fire, a tall slender fluted stone Doric column topped by a gilded "
                 "flaming urn, standing in a narrow City street between office buildings",
 "leadenhall_market": "Leadenhall Market, an ornate Victorian covered market street with a glass roof on "
                      "painted maroon, cream and green iron arches, cobbled lane, plain blank shop fronts with "
                      "dark wooden frames, warm lanterns, small adult shoppers",
 "st_mary_axe": "30 St Mary Axe, a tall rounded bullet-shaped glass skyscraper with a spiralling diagonal grid of "
                "dark and light green-grey glass panels and a small glass dome at the top, completely plain and "
                "unbranded, rising among old stone buildings",
 "tower_of_london": "the Tower of London, a medieval fortress with a big square pale stone keep with four corner "
                    "turrets with lead cupolas, thick curtain walls with round towers and a grassy dry moat, the "
                    "Thames beside it, bare turrets with nothing flying from them, no guards",
 "tower_bridge": "Tower Bridge, a Victorian bascule bridge with two tall Gothic towers of grey stone, pointed "
                 "turrets, high walkways between them and pale blue painted suspension chains, over the brown-grey "
                 "Thames",
 "the_shard": "the Shard, a very tall slender glass pyramid skyscraper made of leaning shards of pale blue glass "
              "with an open jagged tip, completely plain and unbranded, rising above old brick railway arches and "
              "rooftops by the Thames",
 "southwark_cathedral": "Southwark Cathedral, a medieval Gothic church of grey flint and stone with a square "
                        "tower with four corner pinnacles, pointed windows, a small churchyard garden, brick "
                        "railway arches and a busy market roof nearby",
 "borough_market": "Borough Market, an old covered food market under green-painted iron and glass roofs "
                   "and brick railway arches, stalls heaped with bread, cheese wheels, apples and vegetables in "
                   "crates without labels, small adult shoppers",
 "shakespeares_globe": "Shakespeare's Globe, a round timber-framed Elizabethan playhouse with white lime plaster "
                       "walls, oak beams and a thick thatched roof, on the river bank of the Thames among modern "
                       "buildings",
 "millennium_bridge": "the Millennium Bridge, a very thin flat steel pedestrian suspension bridge with low "
                      "silver cables across the Thames, small adult walkers on it, a great domed white stone "
                      "cathedral at its far end",
 "tate_modern": "Tate Modern, a huge former power station of dark brown brick with long narrow vertical windows "
                "and one tall square central brick chimney, a lawn with birch trees in front by the Thames",
}
PHOTO = {
 "photo_big_ben_bridge": "a tall Gothic clock tower with a gilded belfry and a plain clock face with no numerals "
                         "seen across a bridge with pale green railings and old lamp posts over the river, small "
                         "adult walkers",
 "photo_tower_bridge_south": "a Victorian bridge with two tall Gothic stone towers and pale blue painted chains "
                             "seen from a riverside walk with trees and lamp posts, the brown-grey river in front",
 "photo_st_pauls_bridge": "a very thin flat silver pedestrian bridge leading straight across the river to a "
                          "great white stone cathedral with a huge grey dome, small adult walkers",
 "photo_eye_embankment": "a giant white observation wheel with small oval capsules across a wide river, seen "
                         "from a riverside walk with plane trees, old ornate lamp posts and a granite wall",
 "photo_city_from_london_bridge": "a cluster of tall modern glass skyscrapers of different shapes, one rounded "
                                  "like a bullet, one wedge-shaped, rising behind old stone buildings along a "
                                  "wide brown-grey river, all plain and unbranded",
 "photo_regent_street_curve": "a long gently curving grand street lined with uniform cream stone buildings with "
                              "columns and balconies, blank shop fronts with dark frames, a plain red "
                              "double-decker bus with blank windows and no writing driving on the left side of "
                              "the street, small adult pedestrians",
 "photo_mall_palace": "a long straight wide avenue of reddish pink tarmac lined with tall plane trees, leading "
                      "to a white marble fountain monument and a pale stone palace facade in the distance, bare "
                      "lamp posts with nothing hanging from them",
 "photo_leadenhall_roof": "looking up at the ornate roof of a Victorian covered market, a glass roof on painted "
                          "maroon, cream and green iron arches with decorative ironwork and hanging lanterns",
}
A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, "
     "clean geometric shapes, no gradients, crisp edges")
NEG_S = ("text, letters, words, latin letters, numbers, digits, inscription, lettering, typography, sign, label, "
         "sticker, logo, brand name, bus route number, destination sign, watermark, signature, price tag, photo, "
         "photorealistic, blurry, low quality, multiple objects, hands, people, table, shelf, cast shadow, "
         "background scenery, flag, union flag, union jack, crown, coat of arms, emblem, political symbol, "
         "weapon")
SOUV = {
 "souvenir_carnaby": "a single small die-cast toy model of a classic red double-decker bus seen from the front "
                     "three-quarter side, rounded front, two rows of blank windows, a blank black destination "
                     "window, black tyres, no numbers and no writing",
 "souvenir_charing_cross_books": "a single small stack of three old cloth-bound hardback books in dark green, "
                                 "burgundy and navy blue with blank spines without any titles, tied with a "
                                 "brown string bow, a thin red ribbon bookmark hanging out",
 "souvenir_tower_hill": "a single miniature classic red telephone kiosk with a domed top, small glass window "
                        "panes in a grid and a little door, completely plain with no crown, no writing and no "
                        "signs on it",
}
mode = sys.argv[1]
if mode == "style":
    for s in (2301, 2302):
        job(f"styleboard/london/intersection_s{s}", 1088, 1920, s,
            "orthographic top-down view looking straight down at a London street intersection in soft overcast "
            "daylight, dark grey asphalt, white centre lines, white zebra crossings, pale buff stone paving "
            "flagstones on the sidewalks, small cars seen from directly above driving on the left-hand side of "
            "the road, a few small black cabs and one red double-decker bus seen from above with a plain roof, "
            "tiny adult pedestrians from above, terraces of dark slate pitched roofs with chimney stacks and "
            "small back gardens, red brick, yellow-grey brick and cream stucco walls, a few deep green plane "
            "trees, light from the top-left, short hard shadows toward bottom-right. "
            f"Style: {K_TOP}, {PAL}. {NOSIGN}.")
    for s in (2301, 2302):
        job(f"styleboard/london/postcard_s{s}", 1088, 1360, s,
            f"illustrated travel postcard of {P['tower_bridge']} in London on a soft grey afternoon, a plain "
            "unmarked river boat passing below, vertical composition, full bleed illustration, the landmark is "
            f"the main subject. Style: {K}, {PAL}. {NOSIGN}.")
elif mode == "postcards":
    for k, v in P.items():
        for s in (2311, 2312):
            job(f"postcards/london/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in London on a soft grey afternoon, vertical composition, "
                f"full bleed illustration, the landmark is the main subject, any traffic in the scene "
                f"{LEFT.replace('all traffic ', '')}. Style: {K}, {PAL}. {NOSIGN}.")
elif mode == "photos":
    for k, v in PHOTO.items():
        car = k == "photo_regent_street_curve"
        for s in (2331, 2332):
            job(f"photos/london/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {v} in London on a soft grey afternoon, vertical composition, full "
                f"bleed illustration, calm and uncluttered. Style: {K}, {PAL}. {NOSIGN}, "
                f"{LEFT if car else NOCAR}.",
                NEG if car else NEG + ", car, taxi, bus, vehicle")
elif mode == "souvenirs":
    for k, v in SOUV.items():
        for s in (2341, 2342):
            job(f"souvenirs/{k}_s{s}", 1024, 1024, s,
                f"a single souvenir object: {v}, seen from the front, centered, filling most of the frame, isolated "
                f"on a plain flat white background. Style: {A}, warm cheerful colors. Absolutely no text, no "
                "letters, no numbers, no logos, no flags.", NEG_S)
for j in out:
    print(json.dumps(j, ensure_ascii=False))
