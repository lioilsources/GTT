#!/usr/bin/env python3
"""GTT Rome (style M, Roman terracotta and travertine): style board, 25 postcards, 8 photo spots and 3 souvenirs.
Prints JSONL for run_board.py. Ids = content/cities/rome/landmarks.yaml and spots.yaml (kind: photo|souvenir).
Original artwork, not a copy of any photo or poster; no readable text (no Latin inscriptions, no SPQR, friezes
and attics as blank bands, no street name plaques, no shop signs, no metro logos), no logos, flags, political,
state, papal or fascist-era symbols and no brands (R10, plans/M17_RIM.md): the Vittoriano without flags, guards
or the equestrian statue, Piazza San Pietro without flags or emblems. Figures small, adult and featureless.
  python3 make_rome1.py style|postcards|photos|souvenirs
Batches: board s2501-2502, postcards s2511-2512, fixes s2521+, photos s2531-2532, souvenirs s2541-2542."""
import json, sys

M = ("flat vector illustration, travel poster style, flat solid color fills, no gradients, clean geometric "
     "shapes, crisp edges, gentle flattened perspective, warm late afternoon light, original artwork")
M_TOP = ("flat solid color fills, clean flat vector game art seen from directly above, crisp clean shapes, "
         "no gradients, no outlines")
PAL = ("strictly limited palette: warm travertine cream, ochre and burnt sienna facades, Roman pink and umber "
       "accents, terracotta tile roofs, dark umbrella pine green, olive green river water, warm grey stone "
       "paving, Pompeian red used only for small accents, a pale warm sky")
NOSIGN = ("absolutely no text anywhere, no letters, no Latin inscriptions, no carved lettering, no Roman "
          "numerals, no numbers, friezes, attics and entablatures as plain blank smooth stone bands, no marble "
          "street name plaques, no shop signs, no cafe awnings with writing, no metro logo, no billboards, no "
          "logos, no flags, no emblems, no coats of arms, plain blank walls")
NOCAR = "no cars, no taxis, no buses, no scooters, no vehicles"
NEG = ("text, letters, words, latin inscription, SPQR, carved lettering, engraved letters, roman numerals, "
       "numbers, digits, inscription on frieze, inscription on arch, dedication plaque, marble plaque with writing, "
       "street name plaque, typography, caption, headline, title, glyphs, writing, signboard, shop sign, awning "
       "with letters, tobacconist sign, metro logo, letter M sign, billboard, banner, advertisement, logo, brand "
       "name, company name, watermark, signature, license plate, flag, flagpole, national flag, tricolour, papal "
       "flag, crossed keys emblem, papal tiara, coat of arms, emblem, eagle emblem, fasces, political symbol, "
       "portrait of a leader, guard, soldier, police, clergy, weapon, gradient, airbrush, photo, photorealistic, "
       "3d render, blurry, low quality, deformed, child, nsfw, mockup, printed caption, small print in the "
       "margin, artist signature, frame with text, border")
out = []


def job(name, w, h, seed, prompt, neg=NEG):
    out.append({"name": name, "w": w, "h": h, "seed": seed, "model": "qwen", "prompt": prompt, "neg": neg})


P = {
 "colosseo": "the Colosseum in Rome, a huge oval ancient amphitheatre of warm travertine with three tiers of "
             "round arches framed by half-columns and a plain upper wall, one side broken away showing the "
             "stepped inner ring, umbrella pines and a few small adult visitors at its foot",
 "foro_romano": "the Roman Forum seen from above, a valley of ancient ruins, tall standing marble columns with "
                "a broken blank entablature, a triumphal arch with a blank attic, brick walls, scattered column "
                "drums and cypress and umbrella pine trees, the Palatine hill behind",
 "pantheon": "the Pantheon, an ancient round temple with a deep portico of tall grey granite columns under a "
             "triangular pediment, the frieze and pediment completely blank and smooth, a low wide dome behind, "
             "a small square with a fountain and an obelisk with a plain pointed tip in front",
 "fontana_di_trevi": "the Trevi Fountain, a grand baroque palace facade with a central triumphal niche, a "
                     "marble sea god statue on a shell chariot pulled by sea horses over cascading rocks, a wide "
                     "turquoise pool, the attic above completely blank, small adult visitors on the steps",
 "piazza_navona": "Piazza Navona, a long oval baroque square lined with ochre and pink palazzi, a fountain with "
                  "large marble river figures around a rocky base supporting a tall obelisk with a plain pointed "
                  "tip, a church facade with a dome and two bell towers, small adult strollers",
 "scalinata_trinita_dei_monti": "the Spanish Steps, a wide sweeping baroque stairway in travertine climbing a "
                                "hillside in curved flights and terraces to a church with two bell towers and "
                                "a plain obelisk, pink azaleas in pots on the steps, a small boat-shaped "
                                "fountain at the foot",
 "castel_sant_angelo": "Castel Sant'Angelo, a massive round ancient mausoleum turned fortress, a huge "
                       "cylindrical drum of brown brick and stone with a square tower and battlements on top "
                       "crowned by a bronze angel with spread wings, the olive green Tiber in front",
 "piazza_san_pietro": "Saint Peter's Square in Rome, a vast oval piazza embraced by two curved colonnades of "
                      "four rows of tall travertine columns topped by rows of small statues, a tall plain "
                      "obelisk at the centre with a plain pointed tip, two fountains, a great pale dome at the "
                      "back, no flags, no emblems, completely blank facades",
 "vittoriano": "the Vittoriano, a vast gleaming white marble monument with a long curved colonnade of tall "
               "Corinthian columns on top, wide stairways and terraces, two bronze winged figures riding "
               "chariots on the roof corners, the central niche plain and empty without any statue, no flags, "
               "no guards, all friezes blank",
 "piazza_del_popolo": "Piazza del Popolo, a huge round open square with a tall plain obelisk on a fountain base "
                      "with stone lions at the centre, two twin domed churches facing the square at the start of "
                      "three streets, the green Pincio terrace with umbrella pines above",
 "campidoglio": "the Capitoline Hill square, a trapezoid piazza with an elegant oval star-patterned paving "
                "geometry, enclosed by three harmonious Renaissance palazzi in ochre and cream with giant "
                "pilasters, a wide gentle ramped stairway, plain pedestals and balustrades",
 "bocca_della_verita": "the small medieval church of Santa Maria in Cosmedin with a slender Romanesque brick bell "
                       "tower with rows of arched windows, and in its arched portico a large round marble mask "
                       "of a bearded face with an open mouth, a palm tree and a small square",
 "circo_massimo": "the Circus Maximus, a long grassy oval valley that was once a chariot racetrack, a worn path "
                  "along the bottom, the brick ruins of imperial palaces on the green Palatine hill above, "
                  "umbrella pines, small adult joggers",
 "arco_di_costantino": "the Arch of Constantine, a large triumphal arch of pale marble with three archways, "
                       "free-standing columns, round carved relief medallions and a tall attic left completely "
                       "blank, standing on a paved road with the Colosseum close behind",
 "terme_di_caracalla": "the Baths of Caracalla, enormous ancient ruins of tall red brick walls and huge "
                       "half-ruined arches and vaults on green lawns, fragments of mosaic floor, umbrella pines "
                       "and a warm sky",
 "isola_tiberina": "the Tiber Island, a small boat-shaped island in the olive green river, covered by old "
                   "ochre and pink buildings and a small church bell tower, linked to both banks by two short "
                   "ancient stone bridges with arches, plane trees on the embankment",
 "ponte_sant_angelo": "the Ponte Sant'Angelo, an ancient stone bridge with three big round arches over the "
                      "olive green Tiber, lined on both parapets with tall white marble angel statues, the round "
                      "fortress of Castel Sant'Angelo at its end",
 "santa_maria_in_trastevere": "the piazza of Santa Maria in Trastevere, an old church with a Romanesque brick "
                              "bell tower and a facade with a glittering golden mosaic band of plain abstract "
                              "patterns, an octagonal fountain in the middle of the square, ochre houses with "
                              "ivy, small adult people sitting on the fountain steps",
 "gianicolo": "the Janiculum hill terrace, a balustrade under umbrella pines overlooking the whole of Rome, a "
              "sea of terracotta roofs, bell towers and many domes stretching to distant hills, a large "
              "fountain with a basin and arched niches nearby",
 "campo_de_fiori": "Campo de' Fiori, a lively rectangular square of grey cobbles with a morning market of "
                   "stalls under plain white canvas umbrellas with fruit, vegetables and flowers, ochre, pink "
                   "and sienna houses with green shutters around, a dark hooded statue on a pedestal at the "
                   "centre, small adult shoppers",
 "teatro_di_marcello": "the Theatre of Marcellus, an ancient curved theatre facade of two tiers of travertine "
                       "arches framed by half-columns, with a Renaissance palazzo built on top of it, three tall "
                       "white columns of a temple ruin beside it, cypress trees",
 "piramide_cestia": "the Pyramid of Cestius, a tall steep white marble pyramid with completely smooth blank "
                    "faces, set into the old brown brick city walls with crenellations and a gate with two round "
                    "towers, umbrella pines and cypresses behind",
 "villa_borghese": "the park of Villa Borghese, wide green lawns and alleys of tall umbrella pines, a small "
                   "Ionic temple on an island in a little lake with rowing boats, a white villa with a loggia in "
                   "the distance, small adult strollers",
 "santa_maria_maggiore": "the basilica of Santa Maria Maggiore, a broad baroque facade with a two-storey loggia "
                         "of arches in cream travertine, two small domes and the tallest Romanesque brick bell "
                         "tower in Rome, a tall column on a pedestal in the square in front",
 "mercati_di_traiano": "Trajan's Markets, a great semicircular ancient market hall of warm red brick rising in "
                       "several curved tiers of arched shop doorways and windows against the hillside, a tall "
                       "carved spiral relief column standing in front, a medieval brick tower above",
}
PHOTO = {
 "photo_gianicolo_view": "the domes of Rome seen from a high terrace under umbrella pines, a sea of terracotta "
                         "roofs, bell towers and many pale domes stretching to the distant blue hills",
 "photo_pincio_terrace": "a huge round square seen from a high terrace with a balustrade, a tall plain obelisk "
                         "at its centre, twin domed churches, umbrella pines framing the view",
 "photo_aventine_keyhole": "the view through an old garden door keyhole, a long tunnel of clipped dark green "
                           "hedges framing a distant pale dome, everything outside the keyhole dark",
 "photo_colosseo_oppio": "a huge oval ancient amphitheatre of warm travertine seen from a green hill park "
                         "through umbrella pines and stone pine branches",
 "photo_ponte_angeli": "a stone bridge with white marble angel statues on its parapets leading to a massive "
                       "round brick fortress, the olive green river below",
 "photo_forum_terrace": "a valley of ancient ruins seen from a terrace on a hill, standing marble columns, a "
                        "triumphal arch with a blank attic, brick walls and cypresses",
 "photo_trastevere_lanes": "a narrow old cobbled lane with ochre, pink and sienna houses covered in hanging "
                           "ivy, green shutters, flower pots on small balconies, plain blank doorways",
 "photo_tiber_island": "a small boat-shaped island in an olive green river with old buildings and a bell "
                       "tower, a short arched stone bridge, plane trees along the embankment",
}
A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, "
     "clean geometric shapes, no gradients, crisp edges")
NEG_S = ("text, letters, words, latin inscription, SPQR, inscription, lettering, typography, roman numerals, sign, "
         "label, sticker, logo, brand name, watermark, signature, price tag, photo, photorealistic, blurry, low "
         "quality, multiple objects, hands, people, table, shelf, cast shadow, background scenery, flag, emblem, "
         "coat of arms, political symbol, weapon")
SOUV = {
 "souvenir_coronari": "a single small antique-style brass key with an ornate looped bow and a simple bit, warm "
                      "golden brass with a soft patina",
 "souvenir_porta_portese": "a single small vintage octagonal aluminium stovetop coffee pot with a black handle "
                           "and a small black knob on the lid, plain and unbranded",
 "souvenir_margutta": "a single small loose watercolour painting of terracotta rooftops, a pale dome and an "
                      "umbrella pine, in a plain thin wooden frame, no signature",
}
mode = sys.argv[1]
if mode == "style":
    for s in (2501, 2502):
        job(f"styleboard/rome/intersection_s{s}", 1088, 1920, s,
            "orthographic top-down view looking straight down at an old Rome street intersection in the "
            "afternoon, warm grey asphalt and grey cobbled patches, golden yellow centre lines, white zebra "
            "crossings, cream travertine sidewalks, small cars and scooters seen from directly above, tiny adult "
            "pedestrians from above, terracotta tile roofs with small roof terraces and potted plants, ochre, "
            "sienna and Roman pink facades, a few round umbrella pine crowns, light from the top-left, short "
            f"hard shadows toward bottom-right. Style: {M_TOP}, {PAL}. {NOSIGN}.")
    for s in (2501, 2502):
        job(f"styleboard/rome/postcard_s{s}", 1088, 1360, s,
            f"illustrated travel postcard of {P['colosseo']} in Rome in warm golden afternoon light, vertical "
            "composition, full bleed illustration, the landmark is the main subject. "
            f"Style: {M}, {PAL}. {NOSIGN}.")
elif mode == "postcards":
    for k, v in P.items():
        for s in (2511, 2512):
            job(f"postcards/rome/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Rome in warm golden afternoon light, vertical "
                f"composition, full bleed illustration, the landmark is the main subject. Style: {M}, {PAL}. "
                f"{NOSIGN}.")
elif mode == "photos":
    for k, v in PHOTO.items():
        for s in (2531, 2532):
            job(f"photos/rome/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {v} in Rome in warm golden afternoon light, vertical composition, "
                f"full bleed illustration, calm and uncluttered. Style: {M}, {PAL}. {NOSIGN}, {NOCAR}.",
                NEG + ", car, taxi, bus, scooter, vehicle")
elif mode == "souvenirs":
    for k, v in SOUV.items():
        for s in (2541, 2542):
            job(f"souvenirs/{k}_s{s}", 1024, 1024, s,
                f"a single souvenir object: {v}, seen from the front, centered, filling most of the frame, isolated "
                f"on a plain flat white background. Style: {A}, warm cheerful colors. Absolutely no text, no "
                "letters, no inscriptions, no logos.", NEG_S)
for j in out:
    print(json.dumps(j, ensure_ascii=False))
