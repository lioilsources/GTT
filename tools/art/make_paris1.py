#!/usr/bin/env python3
"""GTT Paris (style J, Parisian watercolour / Haussmann): style board, 25 postcards, 8 photo spots and 3 souvenirs.
Prints JSONL for run_board.py. Ids = content/cities/paris/landmarks.yaml and spots.yaml (kind: photo|souvenir).
Original artwork, not a copy of any photo or poster; no readable text (no French words, no Latin letters, no
inscriptions on monuments, no shop or café names, no street name plates, no metro signs), no logos, no flags
(no tricolour), no political, state or military symbols and no brands (R10); the Moulin Rouge only as a red
windmill without any sign, monuments without the statues of real people. Figures small, adult and featureless.
  python3 make_paris1.py style|postcards|photos|souvenirs
Batches: board s2201-2202, postcards s2211-2212, photos s2231-2232, souvenirs s2241-2242."""
import json, sys

J = ("flat vector illustration, travel poster style, flat solid color fills with a soft watercolour feel, "
     "muted chalky tones, no gradients, clean geometric shapes, crisp edges, gentle flattened perspective, "
     "light paper texture, original artwork")
J_TOP = ("flat solid color fills, clean flat vector game art seen from directly above, crisp clean shapes, "
         "soft muted watercolour tones, no gradients, no outlines")
PAL = ("strictly limited palette: creamy limestone and sand facades, blue-grey zinc and slate roofs with darker "
       "edges, chestnut green trees and lawns, grey-green river water, warm grey asphalt with pale markings, soft "
       "pale blue sky, gilded gold used only for small accents on monuments")
NOSIGN = ("absolutely no text anywhere, no letters, no French words, no numbers, no inscriptions on monuments or "
          "pediments, no shop signs, no café names on awnings, plain blank awnings, no street name plates, no "
          "metro signs, no posters, no billboards, no logos, no flags, no emblems, plain blank walls")
NOCAR = "no cars, no taxis, no buses, no scooters, no vehicles"
NEG = ("text, letters, words, french words, latin letters, numbers, digits, roman numerals, inscription, "
       "typography, caption, headline, title, glyphs, hieroglyphs, writing, engraved lettering, plaque with "
       "writing, signboard, shop sign, café sign, awning with lettering, menu board, chalkboard, street name "
       "plate, blue enamel sign, metro sign, metro logo, letter M sign, neon sign with letters, moulin rouge sign, "
       "poster, advertising column with posters, billboard, banner, advertisement, logo, brand name, company "
       "name, watermark, signature, license plate, flag, flagpole, french flag, tricolour, blue white red flag, "
       "european flag, emblem, coat of arms, political symbol, portrait of a leader, statue of a famous person, "
       "soldier, police, weapon, cannon, gradient, airbrush, photo, photorealistic, 3d render, blurry, low "
       "quality, deformed, child, nsfw, nudity, mockup, printed caption, small print in the margin, artist "
       "signature, frame with text, border, beret, striped shirt, baguette")
out = []


def job(name, w, h, seed, prompt, neg=NEG):
    out.append({"name": name, "w": w, "h": h, "seed": seed, "model": "qwen", "prompt": prompt, "neg": neg})


P = {
 "tour_eiffel": "the Eiffel Tower, a tall wrought iron lattice tower in warm bronze brown rising on four curved "
                "arched legs above the long green lawns of the Champ de Mars, rows of clipped chestnut trees, "
                "a few small adult strollers on gravel paths",
 "trocadero": "the Trocadéro gardens, two long curved pale stone wings of a 1930s palace framing a wide terrace, "
              "terraced fountains with water jets cascading toward the river, the iron lattice tower across the "
              "water",
 "arc_de_triomphe": "the Arc de Triomphe, a massive pale limestone triumphal arch with one tall vaulted opening, "
                    "carved relief groups on its piers and a blank smooth frieze, standing alone at the centre of a "
                    "huge round square with radiating tree-lined avenues, nothing under the arch",
 "grand_palais": "the Grand Palais, a long Beaux-Arts exhibition hall with a pale stone colonnade facade and an "
                 "enormous curved glass and pale green iron roof with a glass dome, bronze horse statues on the "
                 "corners, chestnut trees in front",
 "pont_alexandre_iii": "the Pont Alexandre III, a single low steel arch bridge over the grey-green Seine, ornate "
                       "art nouveau lamp posts with clusters of globes, tall stone pillars at each end crowned "
                       "with gilded winged horses, the golden dome of the Invalides in the distance",
 "invalides": "the Hôtel des Invalides, a long classical pale stone building with a tall church dome gilded with "
              "golden ribs and a slender lantern on top, a wide green lawn esplanade with clipped trees in front, "
              "no cannons",
 "place_concorde": "the Place de la Concorde, a vast square with a tall slender pink granite obelisk with smooth "
                   "blank sides and a small gilded pyramid tip, two ornate round fountains with bronze and gold "
                   "basins and water jets, ornate lamp posts",
 "madeleine": "La Madeleine, a large church built like a Greek temple, a long rectangular pale stone building "
              "surrounded on all sides by tall Corinthian columns, a wide flight of steps and a blank pediment",
 "opera_garnier": "the Opéra Garnier, an ornate nineteenth-century opera house with a richly carved pale stone "
                  "facade, a row of arched openings and paired columns, a pale green copper dome and gilded "
                  "statues on the roof corners, a small square in front",
 "tuileries": "the Jardin des Tuileries, a formal French garden with a large round water basin, scattered green "
              "metal garden chairs around it, gravel paths, clipped rows of chestnut trees and stone vases, the "
              "long palace wings in the distance",
 "musee_orsay": "the Musée d'Orsay, a former Beaux-Arts railway station on the bank of the Seine, a long pale "
                "stone facade with tall arched windows and two large round clock faces with plain marks and no "
                "numerals, glass and iron roof behind",
 "louvre": "the Louvre courtyard, a tall clear glass pyramid of diamond panes standing in a wide paved courtyard "
           "with flat fountain pools, surrounded by the long ornate pale stone palace wings with slate mansard "
           "roofs",
 "palais_royal": "the Palais-Royal courtyard, a field of short black and white striped stone columns of different "
                 "heights on a paved square, arcades of a pale stone palace around it, a garden with rows of "
                 "clipped lime trees behind",
 "pont_neuf": "the Pont Neuf, an old stone bridge with many short round arches and half-round bays crossing the "
              "Seine at the tip of an island, a small green garden with a weeping willow at the water level, "
              "old pale facades along the quays",
 "sainte_chapelle": "the Sainte-Chapelle, a tall slender Gothic chapel with a very steep blue-grey slate roof, a "
                    "thin gilded spire and huge pointed stained glass windows glowing with deep blue and red "
                    "abstract patterns, tucked behind a courtyard",
 "notre_dame": "Notre-Dame de Paris on its island, a great Gothic cathedral with two square towers, a large round "
               "rose window, flying buttresses along the nave and a slender spire above the crossing, the "
               "grey-green Seine and plane trees in front",
 "hotel_de_ville": "the Hôtel de Ville, a large Renaissance-revival palace of pale stone with tall steep slate "
                   "roofs, many small statues in niches and a central clock tower with a plain clock face, a "
                   "wide paved square with fountains in front, nothing flying from the roof",
 "centre_pompidou": "the Centre Pompidou, a large modern building turned inside out, its facade covered with "
                    "exposed pipes and ducts painted bright blue, green, red and yellow and a glass-covered "
                    "escalator tube zigzagging up the front, a sloping paved square in front",
 "place_des_vosges": "the Place des Vosges, a perfect square of matching red brick and pale stone town houses "
                     "with steep blue-grey slate roofs above stone arcades, a green garden in the middle with "
                     "lime trees and small fountains, no statue",
 "colonne_juillet": "the July Column in the middle of a large round square, a tall slender green bronze column on "
                    "a round stone base topped by a small gilded figure, pale Haussmann buildings around",
 "pantheon_paris": "the Panthéon, a large neoclassical monument with a tall pale stone dome on a ring of columns "
                   "and a wide portico of Corinthian columns with a blank pediment, at the top of a sloping "
                   "street",
 "jardin_luxembourg": "the Jardin du Luxembourg, a large octagonal basin with small colourful toy sailboats, green "
                      "metal chairs around it, flower beds, clipped chestnut trees and the pale stone palace "
                      "with a slate roof behind",
 "saint_germain_des_pres": "the old church of Saint-Germain-des-Prés, a sturdy Romanesque stone bell tower with "
                           "small round-arched windows and a dark slate pointed roof, a small square with "
                           "chestnut trees and café terraces with blank plain awnings",
 "moulin_rouge": "a historic Montmartre cabaret, a low building with a bright red wooden windmill with four sails "
                 "on its roof, warm glowing round light bulbs along the edges, absolutely no sign and no "
                 "lettering, a tree-lined boulevard in front",
 "sacre_coeur": "the Sacré-Cœur basilica on top of the Montmartre hill, a gleaming white stone church with "
                "several rounded domes and a tall bell tower, long flights of steps and green terraced lawns "
                "below",
}
PHOTO = {
 "photo_eiffel_trocadero": "the iron lattice tower seen from a wide terrace across the river, terraced fountains "
                           "and gardens in the foreground",
 "photo_notre_dame_tournelle": "the back of a great Gothic cathedral with flying buttresses seen from a stone "
                               "bridge, the grey-green river and an island quay with trees in front",
 "photo_champs_elysees": "a very wide avenue lined with double rows of clipped chestnut trees and pale stone "
                         "buildings, rising gently to a massive stone triumphal arch in the distance",
 "photo_sacre_coeur_steps": "a white domed basilica on a hilltop seen from below, long flights of stone steps "
                            "and terraced lawns with old ornate lamp posts",
 "photo_louvre_courtyard": "a tall glass pyramid reflected in flat fountain pools, surrounded by long ornate "
                           "palace wings with slate mansard roofs",
 "photo_alexandre_invalides": "a golden church dome seen along an ornate bridge with art nouveau lamp posts and "
                              "gilded winged horses on stone pillars",
 "photo_vosges_arcades": "a long stone arcade with vaulted bays under red brick town houses, light falling "
                         "through the arches onto the paving, a green garden glimpsed beyond",
 "photo_bouquinistes": "a riverside stone quay with a row of closed and open dark green wooden booksellers' "
                       "boxes on the parapet, old books with plain blank covers, plane trees and the river below",
}
A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, "
     "clean geometric shapes, no gradients, crisp edges")
NEG_S = ("text, letters, words, french words, inscription, lettering, typography, title on a book spine, "
         "sign, label, sticker, logo, brand name, watermark, signature, price tag, photo, photorealistic, blurry, "
         "low quality, multiple objects, hands, people, table, shelf, cast shadow, background scenery, flag, "
         "tricolour, emblem, political symbol, weapon")
SOUV = {
 "souvenir_bouquiniste": "a single old closed hardcover book bound in worn dark red leather with a faded green "
                         "ribbon bookmark hanging out, plain blank cover and spine with only simple gilded border "
                         "lines",
 "souvenir_tertre_painter": "a single small square watercolour painting of grey-blue Paris rooftops with chimney "
                            "pots and a white dome, in a thin plain wooden frame resting on a tiny wooden easel",
 "souvenir_champ_de_mars": "a single small golden metal miniature of a lattice iron tower on four curved legs, "
                           "standing upright on a plain square base",
}
mode = sys.argv[1]
if mode == "style":
    for s in (2201, 2202):
        job(f"styleboard/paris/intersection_s{s}", 1088, 1920, s,
            "orthographic top-down view looking straight down at a Paris boulevard intersection on a soft spring "
            "afternoon, warm grey asphalt, pale white lane markings, white zebra crossings, pale sand sidewalks, "
            "small cars seen from directly above driving on the right, tiny adult pedestrians from above, "
            "triangular and wedge-shaped city blocks of cream limestone Haussmann buildings with blue-grey zinc "
            "and slate roofs, darker roof edges and rows of small chimney pots, inner courtyards, rows of round "
            "chestnut tree crowns along the boulevard, light from the top-left, short hard blue-grey shadows "
            f"toward bottom-right. Style: {J_TOP}, {PAL}. {NOSIGN}.")
    for s in (2201, 2202):
        job(f"styleboard/paris/postcard_s{s}", 1088, 1360, s,
            f"illustrated travel postcard of {P['tour_eiffel']} in Paris in soft late afternoon light, zinc "
            "rooftops in the distance, vertical composition, full bleed illustration, the landmark is the main "
            f"subject. Style: {J}, {PAL}. {NOSIGN}.")
elif mode == "postcards":
    for k, v in P.items():
        for s in (2211, 2212):
            job(f"postcards/paris/{k}_s{s}", 1088, 1360, s,
                f"illustrated travel postcard of {v} in Paris in soft late afternoon light, vertical composition, "
                f"full bleed illustration, the landmark is the main subject. Style: {J}, {PAL}. {NOSIGN}.")
elif mode == "photos":
    for k, v in PHOTO.items():
        for s in (2231, 2232):
            job(f"photos/paris/{k}_s{s}", 1088, 1360, s,
                f"illustrated scenic view of {v} in Paris in soft late afternoon light, vertical composition, full "
                f"bleed illustration, calm and uncluttered. Style: {J}, {PAL}. {NOSIGN}, {NOCAR}.",
                NEG + ", car, taxi, bus, scooter, vehicle")
elif mode == "souvenirs":
    for k, v in SOUV.items():
        for s in (2241, 2242):
            job(f"souvenirs/{k}_s{s}", 1024, 1024, s,
                f"a single souvenir object: {v}, seen from the front, centered, filling most of the frame, isolated "
                f"on a plain flat white background. Style: {A}, warm cheerful colors. Absolutely no text, no "
                "letters, no logos.", NEG_S)
for j in out:
    print(json.dumps(j, ensure_ascii=False))
