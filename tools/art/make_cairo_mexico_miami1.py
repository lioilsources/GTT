#!/usr/bin/env python3
"""GTT M30 art 2: Cairo (style V, mashrabiya and Nile dust), Mexico City (style R, tezontle and papel picado) and
Miami (style S, MiMo and dusk): 25 postcards, 8 photo spots and 3 souvenirs per city (L40S, batch art7).
Prints JSONL for run_board.py. Ids = content/cities/<city>/landmarks.yaml (hero) and spots.yaml (photo, souvenir).
Original artwork, not a copy of any photo or poster; no readable text, logos, flags, brands, political, military or
religious propaganda symbols (R10, X5, X7). The positive prompt only describes what to draw, everything unwanted is
in the negative prompt only (lesson of make_jakarta1.py fix2: Qwen-Image draws what the prompt names, even negated); no "postcard", no "poster" and no proper names, they came back as printed titles and
paper margins in the first try.
Rendered at 896x1120 with the Qwen-Image-Lightning LoRA, 8 steps, cfg 2.5 (shared GPU window); post_cities8.py scales to 1080x1350.
  python3 make_cairo_mexico_miami1.py postcards|photos|souvenirs CITY [SEED_OFFSET [id ...]]
Seeds: cairo 3011 / 3031 / 3041, mexicocity 3111 / 3131 / 3141, miami 3211 / 3231 / 3241 + offset."""
import json, sys

O = ("modern flat vector landscape illustration, flat solid color fills, no gradients, clean geometric shapes, "
     "crisp edges, gentle flattened perspective, original artwork")
NEG = ("text, letters, words, arabic script, arabic calligraphy, hieroglyphs, inscription, numbers, lettering, "
       "typography, caption, title, headline, sign with writing, street name plate, signboard, shop sign, neon "
       "sign, billboard, plaque, name on the facade, license plate, logo, brand name, watermark, signature, artist "
       "signature, flag, national flag, flagpole, bunting, pennant, banner, streamer, coat of arms, emblem, "
       "political symbol, military, soldier, police, weapon, portrait of a politician, frame, border, margin, "
       "ornamental frame, poster title, paper margin, white border, pram, stroller, child, nsfw, nudity, photo, photorealistic, 3d render, blurry, low "
       "quality, deformed, mockup, printed caption, small print in the margin")
A = ("flat vector illustration, cel shading with two or three flat tones per surface, thin dark outline, clean "
     "geometric shapes, no gradients, crisp edges")
NEG_S = ("text, letters, words, arabic script, hieroglyphs, inscription, lettering, typography, calligraphy, sign, "
         "label, sticker, logo, brand name, watermark, signature, price tag, photo, photorealistic, blurry, low "
         "quality, multiple objects, hands, people, table, shelf, cast shadow, background scenery, flag, emblem, "
         "political symbol, weapon")

CITY = {
 "cairo": {
  "seed": 3011, "light": "hazy warm low afternoon sun, dusty golden sky", "neg": ", turquoise tiles, blue tiles, camel rider, car, taxi",
  "pal": ("strictly limited palette: grey-beige limestone, sandstone, dusty ochre, dark brown lattice wood, Nile "
          "blue-green, papyrus green, gold only for small accents"),
  "postcards": {
   "egyptian_museum": "the old Egyptian Museum in Cairo, a wide neoclassical building of salmon pink plaster with a "
                      "tall round-arched central portal in pale stone, a low glass dome and long symmetrical "
                      "wings, a garden with palms and a small lily pond in front",
   "cairo_tower": "the Cairo Tower, one very tall slender round concrete tower wrapped in an open diamond lattice "
                  "that flares out like a lotus blossom at the top, rising above dense green trees beside the Nile",
   "cairo_opera_house": "the Cairo Opera House, a modern white building with rows of tall pointed arches, plain "
                        "cubic wings and low ribbed domes, a plaza with palms and a round fountain",
   "qasr_al_nil_bridge": "the Qasr al-Nil Bridge, a long low bridge over the wide Nile with two big bronze lion "
                         "statues on tall stone plinths at its entrance, old lamp posts along the railing, feluccas "
                         "with white triangular sails on the water",
   "talaat_harb_square": "a round city square in downtown Cairo surrounded by curved belle epoque apartment "
                         "buildings in dusty cream and ochre with wrought iron balconies and corner domes, a small "
                         "round garden in the middle, adult people walking",
   "khan_el_khalili": "the Khan el-Khalili bazaar, a narrow covered lane under a tall carved pointed stone arch, "
                      "stalls with many hanging pierced brass lanterns glowing warm, copper trays and colourful "
                      "glass, wooden lattice windows above, adult shoppers",
   "al_azhar_mosque": "the Al-Azhar Mosque, a wide white marble courtyard with arcades of slender keel-shaped "
                      "arches, and behind it several ornate carved Mamluk stone minarets, one with a double top, "
                      "and a pale plain dome",
   "al_muizz_street": "Al-Muizz Street in old Cairo, a long paved pedestrian street between tall striped stone "
                      "Mamluk facades with carved domes and a row of tall tiered minarets, wooden lattice bay "
                      "windows, adult people walking, warm lanterns",
   "bab_zuweila": "Bab Zuweila, a massive medieval stone city gate with two rounded towers on each side of a round "
                  "arched passage and two identical slender tiered minarets standing on top of the towers",
   "bab_al_futuh": "Bab al-Futuh, a massive medieval stone city gate with two big round-fronted smooth towers and a "
                   "wide round arch between them, part of a long crenellated city wall, a paved open space in front",
   "al_hakim_mosque": "the Mosque of al-Hakim, a large shining white marble courtyard with plain arcades of pointed "
                      "arches, a projecting monumental stone gateway and two unusual stout square-based minarets at "
                      "the corners of the facade",
   "islamic_art_museum": "the Museum of Islamic Art, a two-storey neo-Mamluk building with horizontal bands of ochre "
                         "and pale stone, tall pointed arch windows, a carved portal and a row of stepped crenels",
   "al_azhar_park": "Al-Azhar Park, a terraced green hill garden with a long straight water channel, rows of royal "
                    "palms and a striped stone pavilion with arches, the old city of domes and minarets in the hazy "
                    "distance",
   "sultan_hasan_mosque": "the Mosque of Sultan Hasan, a gigantic fortress-like Mamluk building of plain beige stone "
                          "with very tall vertical recesses, an immense carved portal, a big dome and a very tall "
                          "tiered stone minaret",
   "al_rifai_mosque": "the Al-Rifai Mosque, a monumental tall Mamluk revival building of pale stone with huge "
                      "columned recesses, a carved cornice of crenels, two tiered minarets and a ribbed dome",
   "muhammad_ali_mosque": "the Mosque of Muhammad Ali on the Cairo citadel hill, a large central silver-grey dome "
                          "surrounded by half domes and two very tall thin pencil minarets, above long medieval stone "
                          "fortress walls with round towers",
   "ibn_tulun_mosque": "the Mosque of Ibn Tulun, a vast empty square courtyard with long arcades of pointed brick "
                       "arches, a small domed fountain house in the middle and a stone minaret with an outside "
                       "spiral staircase",
   "manial_palace": "the Manial Palace, a romantic palace pavilion with a square stone clockless tower, striped "
                    "stone walls, wooden lattice windows and horseshoe arches in a lush garden of old banyan trees "
                    "and palms",
   "nilometer": "the Nilometer on Roda Island, a small round stone building with a tall steep conical pointed roof "
                "and arched windows at the tip of a green island, the wide Nile around it with a felucca",
   "hanging_church": "the Hanging Church in Coptic Cairo, a pale facade with two small square bell towers above a "
                     "wide flight of steps, three pointed arches with carved lattice, a narrow courtyard with palms "
                     "and plain plaster walls",
   "coptic_museum": "the Coptic Museum, an elegant old stone building with carved wooden lattice windows, a central "
                    "pointed portal with geometric stone carving and a quiet garden courtyard with a fountain and "
                    "palms",
   "ben_ezra_synagogue": "the Ben Ezra Synagogue in old Cairo, a modest two-storey rectangular building of pale "
                         "limestone blocks with simple arched windows and a small arched doorway in a narrow quiet "
                         "stone lane with a tree",
   "amr_ibn_al_as_mosque": "the Mosque of Amr ibn al-As, a long low plain beige facade with a row of arched blind "
                           "niches and crenels, a slender simple minaret, an open courtyard with a small domed "
                           "fountain pavilion",
   "great_pyramid": "the Great Pyramid of Giza, one immense limestone block pyramid filling the sky, a tiny group "
                    "of adult walkers at its base, smooth desert sand",
   "great_sphinx": "the Great Sphinx of Giza, the weathered limestone lion body with a human head in a striped "
                   "headdress seen from the front at an angle, long paws on the sand, one large pyramid behind it",
  },
  "photos": {
   "photo_cairo_tower": "a very tall slender round lattice tower with a lotus-shaped top above green trees across the "
                        "wide Nile, seen from a bridge railing with an old lamp post",
   "photo_sultan_hasan": "two gigantic stone mosques side by side with tall tiered minarets and domes, a paved "
                         "street between them, seen from an open square",
   "photo_citadel_domes": "a hilltop mosque with a big silver dome and two pencil-thin minarets above medieval walls, "
                          "seen over a green park with palms",
   "photo_bab_zuweila": "a medieval stone gate with twin tiered minarets at the end of a narrow market street with "
                        "colourful geometric patchwork textiles hanging at stalls",
   "photo_muizz_minarets": "a row of carved stone minarets and domes along a narrow old street at golden hour",
   "photo_nile_feluccas": "three feluccas with tall white triangular sails on the wide calm Nile, palms and hazy city "
                          "towers on the far bank",
   "photo_ibn_tulun_minaret": "a stone minaret with an outside spiral staircase above a crenellated wall and long "
                              "brick arcades",
   "photo_giza_sphinx": "the Great Sphinx in profile with the Great Pyramid behind it, empty desert sand, golden sky",
  },
  "souvenirs": {
   "souvenir_lantern_khan": "one pierced brass lantern with a dome top, a ring handle and small panels of amber and "
                            "green glass",
   "souvenir_papyrus_downtown": "one papyrus sheet partly rolled at the ends with a simple painted picture of green "
                                "papyrus reeds and a white ibis bird",
   "souvenir_tentmakers": "one square cushion with geometric applique patchwork of interlaced stars in ochre, dark "
                          "red and Nile green",
  }},
 "mexicocity": {
  "seed": 3111, "light": "bright clear high-altitude afternoon sun, blue sky", "neg": ", sombrero caricature, cactus, skull, car, taxi, pigeon swarm, red white and green stripes, lava, volcano, canal, gondola, greek helmet, roman armour",
  "pal": ("strictly limited palette: dark red-brown stone, pale grey stone, ochre and cream walls, "
          "marigold orange, vivid pink only for small accents, lake green, dark green"),
  "postcards": {
   "zocalo_mx": "the Zocalo in Mexico City, a vast open paved stone square, empty and wide, with a long arcaded "
                "red-brown stone building on one side and the towers of a baroque cathedral at the back, small adult "
                "people walking",
   "catedral_metropolitana_mx": "the Metropolitan Cathedral of Mexico City, a huge grey stone baroque cathedral with "
                                "two bell towers topped by bell-shaped caps, a central clockless lantern, a dome and "
                                "beside it a richly carved red-brown stone chapel facade",
   "templo_mayor": "the Templo Mayor ruins, excavated low stepped Aztec stone platforms and walls with carved stone "
                   "serpent heads, a wooden visitor walkway, old colonial buildings and a cathedral tower behind",
   "bellas_artes_mx": "the Palacio de Bellas Artes, a white marble art nouveau palace with a big central dome and two "
                      "smaller domes of orange, yellow and amber ribbed tiles, columns and round arches, a garden "
                      "plaza in front",
   "torre_latinoamericana": "the Torre Latinoamericana, a tall slender 1950s glass and aluminium skyscraper with "
                            "stepped setbacks in blue-grey panels and a tall antenna spire, towering over low "
                            "colonial buildings",
   "palacio_postal": "the Palacio Postal, an ornate palace of creamy pale stone on a paved city street corner with a "
                     "chamfered entrance, rows of pointed arch windows with carved stone tracery, a low top gallery "
                     "and iron lamps",
   "casa_azulejos": "the Casa de los Azulejos, an eighteenth century palace whose whole facade is covered with blue "
                    "and white geometric tiles, carved stone window frames, black iron balconies and a wavy parapet",
   "alameda_central": "Alameda Central park, straight paths of pale stone between tall shady trees and blooming "
                      "violet jacarandas, a round stone fountain with a classical statue, white marble benches, "
                      "adult walkers",
   "angel_independencia": "a very tall slender stone column on a round stepped base in the middle of a broad avenue, "
                          "crowned by a golden winged figure in a long draped robe holding a laurel wreath, "
                          "glass towers in the distance",
   "monumento_revolucion": "the Monumento a la Revolucion, a colossal square art deco triumphal arch of dark grey and "
                           "brown stone open on four sides under a huge ribbed copper dome, a wide plaza with "
                           "low water jets",
   "castillo_chapultepec": "Chapultepec Castle, a pale neoclassical castle with terraces, arcades and a round tower "
                           "on top of a steep hill covered by dense green forest",
   "museo_antropologia": "the courtyard of the National Museum of Anthropology, an immense flat rectangular roof "
                         "carried by one single carved bronze column with a ring of falling water around it, long "
                         "low modern stone wings and a reed pond",
   "lago_chapultepec": "the lake in Chapultepec park, calm green water with small colourful rowing boats and pedal "
                       "boats, adult couples rowing, dense green trees around and a pale castle on a green forested hill behind",
   "plaza_garibaldi": "Plaza Garibaldi at dusk, a paved square with arcades and colourful low buildings with warm "
                      "windows, a group of adult mariachi musicians in elegant dark charro suits playing violins, "
                      "guitar and trumpet",
   "san_ildefonso": "the San Ildefonso college, a large colonial courtyard with three storeys of grey stone arches, "
                    "red-brown tezontle walls, and orange trees around a small fountain",
   "palacio_iturbide": "the Palacio de Iturbide, a tall baroque town palace with a facade of red-brown tezontle and "
                       "richly carved grey stone, a monumental portal, iron balconies and an open arcaded loggia "
                       "between two corner turrets",
   "museo_franz_mayer": "a quiet colonial museum building with a low red-brown and grey stone facade on a small sunken "
                        "garden plaza, a carved stone portal, a fountain and a leaning church tower beside it",
   "la_profesa": "La Profesa church, a baroque church of dark red tezontle with a richly carved grey stone portal set "
                 "on a street corner, a short bell tower and a tiled dome",
   "mercado_san_juan": "the inside of a covered market hall with a steel truss roof and skylights, aisles of stalls with pyramids of mangoes, "
                       "papayas, dragon fruit, avocados, chillies and flowers, plain coloured awnings, adult vendors "
                       "in aprons",
   "parque_mexico": "Parque Mexico in the Condesa, an art deco open-air theatre with a pergola and tall pillars, a "
                    "round pond, palms, dense trees and winding paths, art deco apartment houses behind",
   "plaza_rio_de_janeiro": "Plaza Rio de Janeiro in the Roma district, a leafy square with a round fountain and a "
                           "large bronze statue of a standing classical youth wrapped in a cloth, and a red brick "
                           "apartment house with pointed turret roofs",
   "fuente_cibeles": "the Cibeles fountain, a large round stone fountain with a statue of a goddess in a robe sitting "
                     "in a chariot drawn by two lions, arching water jets, a leafy roundabout",
   "diana_cazadora": "a big round fountain on a broad tree-lined avenue with many water jets and in the centre a "
                     "bronze statue of a huntress in a short tunic aiming a bow at the sky, glass towers behind",
   "monumento_cuauhtemoc": "a monument on a broad tree-lined avenue, a tall grey stone pedestal with Mesoamerican "
                           "geometric step-fret reliefs and small columns, on top a bronze statue of an Aztec ruler "
                           "with a fan-shaped crown of long quetzal feathers and a long cloak, holding a raised spear, "
                           "blooming violet jacaranda trees",
   "glorieta_insurgentes": "a large sunken round paved pedestrian plaza with a low round stone metro pavilion with "
                           "geometric relief in the middle, trees in planters, adult people walking, a ring of "
                           "city apartment blocks around it",
  },
  "photos": {
   "photo_zocalo_catedral": "a big grey baroque cathedral with two bell towers across a vast empty paved square",
   "photo_bellas_artes_dome": "a white marble palace with orange and yellow ribbed tile domes seen between blooming "
                              "violet jacaranda trees",
   "photo_torre_madero": "a narrow pedestrian street of old colonial facades leading to a tall slender 1950s "
                         "skyscraper with an antenna spire, adult people walking",
   "photo_angel_reforma": "a tall slender stone column with a golden winged figure on top at the end of a broad "
                          "tree-lined avenue at golden hour",
   "photo_revolucion_dome": "a colossal square stone arch under a ribbed copper dome above an open plaza with water "
                            "jets",
   "photo_castillo_hill": "a pale castle on top of a steep forested hill reflected in a calm green lake with rowing "
                          "boats",
   "photo_condesa_jacarandas": "a shaded park walk under arching trees with fallen violet jacaranda petals, benches "
                               "and art deco houses",
   "photo_garibaldi": "a square at dusk with arcades and warm string lights, adult mariachi musicians in dark elegant "
                      "suits with guitars",
  },
  "souvenirs": {
   "souvenir_artesanias_ciudadela": "one round hand-painted talavera pottery plate with a blue and yellow floral "
                                    "pattern",
   "souvenir_alebrijes_centro": "one small carved wooden fantasy animal, a fox with wings, painted with bright dots "
                                "and stripes",
   "souvenir_papel_picado_roma": "one rectangular sheet of pink papel picado cut paper with a pattern of flowers and "
                                 "two birds, scalloped lower edge",
  }},
 "miami": {
  "seed": 3211, "light": "soft early dusk light, pale orange and pink sky", "neg": ", neon letters, hotel name, cruise ship name, swimwear, bikini, car, boat name, graffiti letters, portrait mural",
  "pal": ("strictly limited palette: bright white concrete, lagoon turquoise, flamingo pink, mint, lemon yellow, "
          "aquamarine, dusk orange, palm green, pale sand, violet shadows"),
  "postcards": {
   "ocean_drive_deco": "a row of low 1930s art deco buildings on a palm-lined seaside street in Miami Beach, pastel "
                       "pink, mint and yellow facades with rounded corners, horizontal eyebrows over the windows, "
                       "stepped central fins, empty blank parapets, cafe umbrellas",
   "lummus_lifeguard_towers": "a whimsical wooden lifeguard tower on stilts painted in pink, yellow and turquoise "
                              "stripes with a round sun-like roof on a wide white sand beach, turquoise ocean",
   "south_pointe_pier": "South Pointe pier, a long modern fishing pier with slim light posts reaching into the "
                        "turquoise ocean beside a rocky jetty and a green park with a curving pale stone path and "
                        "palms",
   "lincoln_road": "Lincoln Road, a broad pedestrian promenade with black and white striped paving, concrete zigzag "
                   "canopy shelters of tropical modernism, pools with water plants, palms and adult people at cafe "
                   "tables",
   "espanola_way": "Espanola Way, a narrow pedestrian street of 1920s Mediterranean revival buildings in peach and "
                   "pink with arches, striped awnings, tiled roofs, wrought iron balconies and strings of warm "
                   "lights, cafe tables",
   "bass_museum": "the Bass art museum, a symmetrical low 1930s art deco building of pale coral stone with a stepped "
                  "central block and plain geometric relief, a green lawn with palms and a colourful abstract stack "
                  "of stones sculpture",
   "collins_park": "Collins Park in Miami Beach, an open lawn between rows of tall royal palms, a round white modern "
                   "pavilion with curved walls and the turquoise ocean at the end",
   "flamingo_park": "a leafy neighbourhood park with clay tennis courts, big banyan trees and coconut palms, adult "
                    "people jogging, small pastel art deco apartment houses around",
   "macarthur_causeway": "a long low white concrete causeway over a turquoise bay leading to a skyline of "
                         "glass towers, green palm islands on the side, sailing boats",
   "venetian_causeway": "the Venetian Causeway, a chain of low historic white bridges with many small arches and "
                        "octagonal lamp posts linking green islands with villas and palms over a turquoise bay",
   "watson_island": "Watson Island in Biscayne Bay, a green island with palms and a marina of white sailing boats and "
                    "yachts, a small white seaplane on the water, skyline behind",
   "freedom_tower": "a tall seventeen-storey 1920s office tower of pale yellow stucco with many rows of small windows, a "
                    "wide three-storey base building with arched windows, and on top of the square shaft a slender "
                    "ornate three-tiered Spanish baroque lantern with a small round dome, palms in front",
   "bayfront_park": "Bayfront Park, a waterfront park with curved paths, a white spiral sculpture tower, palms, a "
                    "round fountain and an open lawn by the turquoise bay with downtown glass towers",
   "perez_art_museum": "the Perez Art Museum, a modern low concrete and glass museum on a raised platform under a wide "
                       "slatted wooden canopy roof with long hanging vertical gardens like green columns, by the bay",
   "frost_science": "a modern science museum with a big white sphere planetarium between white angular concrete "
                    "buildings, an open round aquarium tank on top, terraces with plants, palms",
   "olympia_theater": "the ornate interior auditorium of a 1920s Mediterranean atmospheric theatre, balconies shaped "
                      "like Moorish villas with towers and arches, a deep blue night sky ceiling with small stars, "
                      "warm stage light, empty red seats",
   "gesu_church": "the Gesu Church in downtown Miami, a 1920s Mediterranean revival church of pale pink stucco with a "
                  "tall central bell tower over the entrance, round arches, a red tile roof and palms",
   "miami_tower": "a tall 1980s office skyscraper of three stacked quarter-round glass tiers with bands of soft "
                  "turquoise and pink light at dusk, an elevated people mover track passing in front of its base",
   "arsht_center": "a modern performing arts centre with two stepped pale granite halls with glass curtain walls, "
                   "sharp geometric setbacks and an old slim octagonal art deco tower in front, a plaza with palms",
   "brickell_key": "a small round green island with a cluster of tall white residential towers, a palm-lined "
                   "waterfront walk and a short bridge, surrounded by the turquoise bay",
   "miami_river": "the Miami River between tall glass towers, an open drawbridge with two raised white road decks, a small "
                  "tugboat and sailing boats, a palm-lined river walk",
   "domino_park": "a small open-air park pavilion with a red tile roof, elderly adult men and women "
                  "in light shirts and straw hats playing dominoes at small tables, colourful plain mosaic paving, "
                  "palms",
   "tower_theater_miami": "a small 1930s art deco cinema on a street corner, white and aquamarine "
                          "streamlined facade, a slender stepped steel spire on top and an empty blank rounded "
                          "marquee canopy, palms",
   "wynwood_murals": "a street of low warehouses covered with huge colourful murals of tropical leaves, flamingos, "
                     "waves and abstract geometric shapes, adult visitors looking at the walls",
   "design_district": "a chic modern pedestrian plaza with sculptural facades of white folded and perforated panels, "
                      "a geodesic glass dome sculpture, palms and hanging plants, adult visitors",
  },
  "photos": {
   "photo_ocean_drive_deco": "pastel art deco facades with rounded corners and stepped fins behind a row of tall palms",
   "photo_lifeguard_tower": "a colourful wooden lifeguard tower on stilts on an empty white beach, turquoise ocean",
   "photo_south_pointe": "a long pier with slim lamp posts at the mouth of a ship channel, rocks, palms and sea birds",
   "photo_freedom_tower": "a pale yellow 1920s tower with an ornate tiered cupola above a palm-lined boulevard",
   "photo_skyline_watson": "a skyline of glass towers across a wide turquoise bay at dusk, palms in the foreground",
   "photo_brickell_river": "tall white and glass towers over a narrow city river with a small bridge and boats",
   "photo_domino_tables": "domino tables with white tiles laid out under a shady pergola with a red tile roof, palms",
   "photo_wynwood_walls": "a long wall with a huge mural of pink flamingos, tropical leaves and geometric shapes",
  },
  "souvenirs": {
   "souvenir_guayabera_ocho": "one neatly folded pale blue guayabera shirt with vertical pleats and four pockets",
   "souvenir_deco_postcards": "one small art print on card with a pastel pink art deco building and a palm tree",
   "souvenir_wynwood_prints": "one rolled poster partly opened with a bright abstract pattern of tropical leaves and "
                              "a flamingo",
  }},
}


def unnamed(v):
    """Drops a leading proper name ("the Cairo Tower, one very tall ..."): the Lightning LoRA prints it as a title."""
    head, _, rest = v.partition(", ")
    return rest if not v.startswith(("a ", "an ", "one ", "two ", "three ")) and rest.split(" ")[0] in ("a", "an", "one", "the", "straight", "long", "calm", "excavated") else v


def main():
    kind, city = sys.argv[1], sys.argv[2]
    off = int(sys.argv[3]) if len(sys.argv) > 3 else 0
    only = sys.argv[4:]
    c = CITY[city]
    for k, v in c[kind].items():
        if only and k not in only:
            continue
        if kind == "souvenirs":
            j = {"name": f"souvenirs/{k}_s{c['seed'] + 30 + off}", "w": 768, "h": 768, "seed": c["seed"] + 30 + off,
                 "prompt": f"a single souvenir object: {v}, seen from the front, centered, filling most of the frame, "
                           f"isolated on a plain flat white background. Style: {A}, warm cheerful colors.",
                 "neg": NEG_S}
        else:
            s = c["seed"] + off + (20 if kind == "photos" else 0)
            v = unnamed(v)
            what = "wordless illustrated scene showing"
            tail = ("the landmark is the main subject" if kind == "postcards" else "calm and uncluttered")
            j = {"name": f"{kind}/{city}/{k}_s{s}", "w": 896, "h": 1120, "seed": s,
                 "prompt": f"{what} {v}, {c['light']}, vertical composition, full bleed illustration, {tail}, plain "
                           f"blank walls. Style: {O}, {c['pal']}.",
                 "neg": NEG + c["neg"]}
        j.update(model="qwen", steps=8, cfg=2.5, lora="Qwen-Image-Lightning-8steps-V2.0-bf16.safetensors")
        print(json.dumps(j, ensure_ascii=False))


main()
