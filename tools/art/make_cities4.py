#!/usr/bin/env python3
"""GTT Seoul, Bangkok, Sydney, Mumbai (styles U, W, T, Q; specs/style.md): 25 postcards per city, photo spots
(no Opera House ones).
Prints JSONL for run_board.py. Ids = content/cities/<city>/landmarks.yaml (the Sydney Opera House has no postcard,
plans/M24_SYDNEY.md X7) and spots.yaml (kind: photo). Original artwork, not a copy of any photo or poster; no readable
text in any script, no logos, flags, political or religious propaganda symbols and no brands (R10), no royal or
political portraits, temples only from outside and without Buddha images, no imitation of Aboriginal art. Figures small,
adult and featureless. Lesson of Jakarta fix2: the positive prompt only describes what to draw, everything
unwanted is in the negative prompt.
  python3 make_cities4.py postcards|photos CITY... [--seed-add N] [--only id,id]
The first Bangkok pictures (up to yaowarat_road) still had "muddy brown river" in the palette, which drew water everywhere.
Seeds: seoul 4111, bangkok 4211, sydney 4311, mumbai 4411 (postcards), +20 photos, --seed-add for re-renders."""
import argparse, json

O = ("flat vector illustration, travel poster style, flat solid color fills, no gradients, clean geometric "
     "shapes, crisp edges, gentle flattened perspective, original artwork")
NEG = ("text, letters, words, latin letters, hangul, korean characters, chinese characters, hanzi, thai script, devanagari, "
       "hindi script, arabic script, arabic calligraphy, numbers, digits, inscription, typography, caption, "
       "headline, title, glyphs, writing, calligraphy, plaque with writing, name board, signboard, shop sign, neon sign "
       "with letters, street name sign, menu board, billboard, banner, advertisement, logo, brand name, company name, "
       "watermark, signature, license plate, flag, national flag, flagpole, bunting, pennant, streamer, emblem, "
       "coat of arms, political symbol, portrait of a leader, portrait of a king, royal portrait, soldier, police, "
       "military, weapon, protest, name on the facade, lettering, clock numerals, frame, border, margin, ornamental "
       "frame, gradient, airbrush, photo, photorealistic, 3d render, blurry, low quality, deformed, child, pram, "
       "stroller, nsfw, mockup, printed caption, artist signature")
CITIES = {
 "seoul": {
  "seed": 4111, "name": "Seoul", "neg": ", hangul sign, name tablet, rising sun, girl statue",
  "light": "crisp clear autumn morning light",
  "pal": ("strictly limited palette: clean off-white, warm light wood, dark slate grey roof tiles, cool grey-blue glass, "
          "pine green, stream blue, vermilion red and jade green dancheong accents, ginkgo golden yellow only for "
          "small accents"),
  "P": {
   "gyeongbokgung": "the throne hall of Gyeongbokgung palace, a grand two-tiered Korean wooden hall with vermilion columns, "
        "jade green painted eaves and dark slate curved tile roofs on a two-level stone terrace with balustrades, a "
        "wide stone courtyard, green mountain behind",
   "gwanghwamun_gate": "the Gwanghwamun palace gate, a massive pale granite base with three arched passages and a "
        "two-tiered wooden pavilion with dark slate curved roofs and green painted eaves on top, a stone haetae lion "
        "statue at the side, a mountain behind",
   "changdeokgung": "the secret garden of Changdeokgung palace, a square lotus pond with a small round island with a pine "
        "tree, an elegant two-storey wooden pavilion on a terraced slope and a small open pavilion standing with its "
        "pillars in the water, autumn maples",
   "changgyeonggung": "a white Victorian glass greenhouse with a wrought iron frame and a small fountain in "
        "front of it, in a palace garden with pine trees and an old curved tiled palace roof at the side",
   "jongmyo": "the Jongmyo royal shrine, an extremely long low single-storey wooden hall with a row of many plain dark red "
        "columns under one very long straight dark slate roof, on a vast empty rough stone terrace, quiet trees behind",
   "deoksugung": "a stately grey stone neoclassical palace building with a long colonnade of Ionic columns and a "
        "plain triangular pediment, a formal garden with a round fountain in front, ginkgo trees, modern glass towers "
        "behind",
   "sungnyemun": "the Sungnyemun gate, a wide old granite gate base with one arched passage and a two-tiered wooden "
        "pavilion with dark slate curved hipped roofs and colourful green and red painted eaves, green lawn around, "
        "glass office towers behind",
   "heunginjimun": "the Heunginjimun east gate, a stone gate with a two-tiered wooden pavilion with dark curved roofs, "
        "protected by a semicircular crenellated stone outer wall in front, green lawn, city buildings behind",
   "ddp": "a huge low modern design museum with a smooth flowing silver facade of thousands of curved aluminium panels, "
        "rounded like a long dune, a deep overhang above a sunken plaza with concrete ramps, grass on the roof, small adult "
        "visitors",
   "gwangjang_market": "the inside of a covered Korean market hall with a high arched steel and glass roof, long rows of food "
        "stalls with steaming pans, stacks of golden mung bean pancakes and bowls, adult cooks in aprons and "
        "guests on benches, hanging warm round lamps",
   "namdaemun_market": "a narrow busy Korean market street between low buildings, open stalls with plain striped awnings "
        "full of fruit, baskets, ceramics and folded fabric, small adult shoppers, steam from a dumpling stall",
   "bukchon": "a steep narrow lane in Bukchon hanok village between traditional Korean houses with dark slate curved tile "
        "roofs, pale plaster and stone walls and wooden gates, the city and a slim tower on a green hill in the "
        "distance",
   "insadong": "a pedestrian arts street with low brick and wooden houses, windows with plain celadon vases, "
        "plain coloured paper fans and tea bowls, potted plants, ginkgo trees with golden leaves, small adult walkers",
   "ikseondong": "a very narrow alley of small renovated hanok houses turned into cafes, dark tile roofs almost "
        "touching, glass fronts with warm light, many potted plants and flowers, round paper lamps",
   "cheonggyecheon_source": "the start of Cheonggyecheon stream, a low waterfall flowing into a clear blue stream sunk below "
        "street level between stone walls and stepping stones, a tall twisted red and blue spiral shell sculpture on "
        "the plaza above, glass office towers",
   "namsan_tower": "the Namsan observation tower, a tall slim white concrete tower with a round multi-level viewing pod and a "
        "red and white lattice antenna on top of a green wooded hill, a small cable car on its cable, the city below",
   "myeongdong_cathedral": "a red and grey brick Gothic cathedral with one tall pointed bell tower with a green copper "
        "spire, arched windows, standing on a small hill with wide steps and trees",
   "jogyesa": "a large Korean Buddhist temple hall seen from outside with colourful dancheong painted eaves and carved flower "
        "doors, hundreds of round plain paper lotus lanterns in many colours hanging above the courtyard, one huge old "
        "pine tree",
   "bosingak": "a two-tiered open Korean bell pavilion with vermilion columns, green painted eaves and dark curved roofs on a "
        "stone base, a very large bronze bell hanging inside, modern city crossing around",
   "old_seoul_station": "an old red brick railway station from the 1920s with pale granite bands, a big central green copper "
        "dome with a round window, arched main window and small corner turrets, a wide plaza",
   "seoullo_7017": "an elevated pedestrian garden walkway on an old concrete overpass, large round concrete planters with trees "
        "and flowers, small adult walkers, glass railings, city towers and train tracks below",
   "gwanghwamun_square": "a wide tree-lined city plaza with lawns and a low fountain, a large golden bronze statue of a seated "
        "historical scholar-king in robes on a plain stone pedestal, the palace gate and a pointed green mountain at "
        "the end of the axis",
   "unhyeongung": "a quiet traditional Korean noble residence, low wooden hanok buildings with white paper lattice doors, a "
        "wooden veranda, stone steps and a neat sandy courtyard with one pine tree",
   "folk_museum_seoul": "a tall five-storey Korean pagoda-like museum tower with stacked dark slate curved roofs and red "
        "columns, standing on a broad stone base with wide stairs and balustrades, park trees around",
   "naksan_wall": "the old Seoul city wall of large pale stone blocks with small crenellations climbing over a green "
        "hill, a path with small adult walkers beside it, dense city roofs and hazy towers below at sunset"},
  "PHOTO": {
   "photo_gwanghwamun_bugaksan": "a wide plaza leading to an old palace gate with a granite base and a two-tiered dark curved roof under a pointed green mountain",
   "photo_bukchon_roofs": "a view down a steep lane over many dark slate curved hanok roofs to distant glass towers",
   "photo_cheonggyecheon": "large square stepping stones across a clear shallow city stream between stone walls, willows and glass towers above",
   "photo_namsan_tower": "a slim white observation tower on a green wooded hill seen at the end of a city shopping street",
   "photo_sungnyemun": "a wide old granite gate base with one arched passage and a large two-tiered wooden pavilion with two stacked dark "
        "slate curved hipped roofs on top, green lawn around, among tall modern glass towers",
   "photo_heunginjimun": "an old stone city gate with a curved outer wall and a two-tiered pavilion glowing warmly at dusk",
   "photo_ddp_curves": "flowing silver curved metal walls of a futuristic building with a deep smooth overhang and a concrete ramp",
   "photo_naksan_wall": "an old city wall of large grey stone blocks climbing along a green ridge with a path beside it, above dense city roofs, orange sunset sky"}},
 "bangkok": {
  "seed": 4211, "name": "Bangkok", "neg": (", buddha, buddha statue, buddha image, buddha face, garuda, royal emblem, monk, "
        "elephant logo"),
  "light": "warm golden tropical evening light",
  "pal": ("strictly limited palette: temple gold, vermilion, glazed green and orange roof tiles, white stucco, warm earthy brown, "
          "lush tropical green, concrete grey, pink and lime yellow only for small accents"),
  "P": {
   "wat_pho": "the courtyard of Wat Pho temple seen from outside, four tall slender pointed chedis covered with coloured "
        "ceramic mosaic flowers in green, orange, yellow and blue, white walls and steep tiered green and orange glazed "
        "roofs with golden finials",
   "wat_arun": "Wat Arun, a very tall steep Khmer-style tower covered in pale porcelain mosaic with four smaller towers around "
        "it, seen across a wide brown river at sunset, a small long-tail boat on the water",
   "golden_mount": "the Golden Mount, a steep round artificial hill covered in green trees with a white spiral staircase and "
        "a white building with a large golden bell-shaped chedi on top, low city roofs below",
   "giant_swing": "the Giant Swing, two extremely tall slim red teak pillars joined by an ornate carved crossbeam on a "
        "round white stone base in the middle of a city square, a temple with steep tiered orange roofs behind",
   "loha_prasat": "the Loha Prasat metal castle, a white square multi-tiered temple building with dozens of dark and golden "
        "pointed metal spires rising in steps to a tall central spire, neat garden in front",
   "pak_khlong_talat": "a lively flower market with large bamboo baskets full of yellow marigold garlands, purple orchids, white "
        "jasmine and pink lotus buds, adult sellers under plain colourful umbrellas",
   "phra_sumen_fort": "an old white octagonal brick fort with low crenellated battlements on two levels and a small wooden "
        "tower on top, in a green riverside park, a modern cable-stayed bridge over the brown river behind",
   "yaowarat_road": "a busy Chinatown street at dusk, old narrow shophouses, glowing plain abstract coloured light panels and round "
        "red lanterns, street food carts with steaming woks, small adult diners at little tables, a tuk-tuk",
   "wat_mangkon": "a Chinese Buddhist temple seen from outside, low sweeping tiled roofs with ceramic dragons on the ridges, "
        "red columns, round red plain lanterns, bronze incense burner with curls of smoke in the courtyard",
   "wat_traimit": "a tall white marble temple building of several storeys with wide stairs, golden trimmed windows, steep "
        "tiered roofs with golden finials and a slender golden spire on top, seen from outside",
   "hua_lamphong": "an old Italian-style railway station with a huge semicircular arched iron and stained glass hall "
        "window, a long low portico with columns in front, palm trees and a tuk-tuk on a wide paved forecourt",
   "talat_noi": "a narrow dry paved old lane with weathered shophouses, stacks of old metal machine parts, a rusty little vintage "
        "car overgrown by plants, a wall with a colourful abstract mural, hanging plants",
   "sampeng_lane": "a very narrow crowded covered market lane between old shophouses, rolls of bright fabric, ribbons, beads and "
        "baskets, plain awnings above, small adult shoppers, a porter with a hand cart",
   "lumphini_park": "a green city park with a large lake, swan-shaped pedal boats, tall palms and rain trees, a monitor lizard "
        "on the lawn, a skyline of modern glass towers behind",
   "mahanakhon": "a very tall modern square glass skyscraper with a pixelated spiral of missing cubes cut into its "
        "facade, towering over the city and an elevated train track, sunset sky",
   "erawan_shrine": "a small ornate open golden shrine pavilion with four gabled sides and a pointed spire decorated with mirror "
        "mosaic, heaped with yellow marigold garlands and incense, seen from a distance on a busy city corner with an "
        "elevated concrete railway above",
   "assumption_cathedral": "a red brick Romanesque Catholic cathedral with cream stone bands, two tall square bell towers with "
        "low pyramid tops, a round rose window, a quiet square with tropical trees",
   "haroon_mosque": "a small old neighbourhood mosque with a cream and green facade, a modest green dome, a slender "
        "minaret and arched windows, among wooden houses and palm trees in a quiet lane",
   "sri_mariamman": "a colourful South Indian Hindu temple with a tall stepped pyramid gate tower densely decorated with "
        "small painted abstract figures in blue, pink, yellow and green, on a street corner with flower garland stalls",
   "wat_kalayanamit": "a large riverside temple with a very tall white main hall, steep tiered roofs of orange and green "
        "glazed tiles with golden finials, a small Chinese stone gate and stone pagodas on the river pier",
   "santa_cruz_church": "a small pastel pink and cream Italianate church with an octagonal red dome on a tower above the "
        "entrance, next to a brown river with a wooden pier and a long-tail boat",
   "old_customs_house": "a weathered grand old European-style customs building by the river, faded yellow plaster, rows of "
        "arched windows with shutters and a central pediment with a balustrade, plants growing from the walls",
   "museum_siam": "an elegant cream yellow three-storey neoclassical building with white columns, green shutters and a "
        "wide front lawn with tropical trees",
   "khlong_ong_ang": "a clean narrow city canal with wide walkways on both sides, low arched footbridges, old shophouses with "
        "colourful abstract murals, kayaks on the water, string lights, small adult walkers",
   "tha_tien": "a riverside pier with a row of old cream-coloured two-storey shophouses with arched windows, a wooden pier "
        "pavilion, a white river ferry on the wide brown river, a tall temple tower across the water"},
  "PHOTO": {
   "photo_wat_arun_river": "a very tall pale porcelain-covered temple tower with four smaller towers across a wide brown river with a long-tail boat",
   "photo_golden_mount": "a round green hill with a white spiral stair and a golden bell-shaped chedi above old city rooftops",
   "photo_giant_swing": "two extremely tall slim red teak pillars joined by an ornate crossbeam on a city square",
   "photo_yaowarat_signs": "a canyon of old Chinatown shophouses at night with glowing plain abstract coloured light panels and round red lanterns",
   "photo_ong_ang_canal": "a narrow clean canal with abstract colourful murals on the walls, arched footbridges and kayaks",
   "photo_lumphini_lake": "a calm park lake with swan-shaped pedal boats, palms and glass towers reflecting in the water",
   "photo_silom_bts": "an elevated concrete railway with a plain white train curving above a busy street between towers",
   "photo_taksin_river": "river ferries and long-tail boats passing under a wide concrete bridge on a brown river, towers on the banks"}},
 "sydney": {
  "seed": 4311, "name": "Sydney", "neg": (", aboriginal art, dot painting, boomerang, didgeridoo, union jack, sydney opera "
        "house, opera house sails, war memorial figure"),
  "light": "sharp clear southern sunlight",
  "pal": ("strictly limited palette: honey yellow sandstone, deep navy blue, terracotta roof red, soft grey-green, steel "
          "grey, cream white, ferry green and gold only for small accents"),
  "P": {
   "sydney_harbour_bridge": "the Sydney Harbour Bridge, a huge dark steel arch truss bridge with two pairs of massive pale "
        "granite pylons over a deep blue harbour, a small green and cream ferry passing underneath",
   "circular_quay": "a harbour ferry terminal with several wharves and green and cream double-ended ferries, an elevated railway "
        "station behind, tall city towers, deep blue water, seagulls",
   "the_rocks": "a narrow cobbled lane with old honey sandstone warehouses and terrace houses, iron balconies, a stone staircase, "
        "a weekend market with plain white canvas stalls, a steel arch bridge in the background",
   "observatory_hill": "a sandstone Victorian observatory with two green copper domes and a square tower with a yellow ball on "
        "a mast, on a grassy hill with huge fig trees and a white bandstand rotunda, a steel arch bridge behind",
   "royal_botanic_garden": "a waterside botanic garden with curved paths, palm trees, a giant fig tree, flower beds and "
        "ponds with white ibis birds, a low sandstone sea wall, city towers behind",
   "mrs_macquaries_chair": "a wide low seat-shaped ledge carved into one solid natural honey sandstone rock outcrop on a green "
        "harbour headland under big fig trees, blue harbour with sailing boats and a distant steel arch bridge",
   "art_gallery_nsw": "a classical honey sandstone art museum with a portico of Ionic columns and long plain windowless "
        "wings, wide steps, green lawn and fig trees",
   "st_marys_cathedral": "a large honey sandstone Gothic Revival cathedral with two tall pointed spires at the front, a rose window "
        "and flying buttresses, a wide paved forecourt with steps",
   "archibald_fountain": "a round park fountain with bronze classical mythological figures, clothed and heroic, arcs of water "
        "jets in a fan shape, an avenue of huge fig trees, a sandstone cathedral in the distance",
   "queen_victoria_building": "a long ornate Romanesque sandstone arcade building filling a whole city block, rows of arches and "
        "columns, a great central green copper dome with many small domes around it, a light rail tram on the street",
   "sydney_town_hall": "an ornate honey sandstone Victorian town hall with a tall tiered clock tower with a small dome, columns and "
        "mansard roofs, wide front steps with small adult people",
   "st_andrews_cathedral": "a small honey sandstone Gothic cathedral with two slim square towers with pinnacles at the west end, a "
        "large pointed window, a paved square with trees",
   "sydney_tower": "a very tall slim golden observation tower, a thin shaft held by a net of cables with a golden round "
        "turret and a spire on top, rising above glass office towers, seen from a green park",
   "central_station": "a grand sandstone railway station with a long arcade colonnade, a tall square clock tower, a sloping "
        "ramp with a light rail tram and palm trees in front",
   "darling_harbour": "a wide waterfront promenade around a blue harbour basin with white boats, modern curved white buildings, a "
        "Ferris wheel, palm trees and glass towers",
   "pyrmont_bridge": "an old wooden and steel pedestrian swing bridge with a round central sandstone pier and a small "
        "control cabin on top, over blue harbour water, sailing boats, city towers",
   "chinese_garden_of_friendship": "a traditional Chinese garden with a pond with koi, a two-storey octagonal pavilion with "
        "golden curved roof tiles on a rocky hill, a zigzag bridge, willows and bamboo, city towers behind",
   "maritime_museum": "a modern white museum building with sweeping curved wave-like roofs on a harbour wharf, a tall old sailing "
        "ship with many masts and a small white lighthouse beside it",
   "barangaroo_reserve": "a green headland park on the harbour made of terraced big honey sandstone blocks stepping down to the "
        "water, eucalyptus trees, a path with small adult cyclists, slender glass towers behind",
   "customs_house_sydney": "a six-storey sandstone Victorian customs building with granite columns, arched colonnade and "
        "balustrade on top, a paved square with palm trees in front",
   "museum_contemporary_art": "a wide heavy sandstone Art Deco building on a harbour quay with a modern wing of stacked white, grey "
        "and black cubes beside it, green lawn in front, ferries at the side",
   "sydney_fish_market": "a modern waterside market hall with a large floating wavy timber and glass roof, fishing boats at "
        "the wharf, crates of fish, prawns and oysters on ice, pelicans on the quay",
   "anzac_bridge": "a large modern cable-stayed bridge with two tall concrete A-shaped pylons and fans of white cables over a "
        "blue bay, rowing boats on the water, city skyline behind",
   "finger_wharf": "a very long timber wharf building on piles stretching into the harbour, pale green and white wooden gabled "
        "facade, motor yachts moored along it, a row of palm trees",
   "state_library_nsw": "a neoclassical sandstone library with a portico of tall columns and wide steps, a light reading "
        "room with a glass ceiling glowing behind, trees of a garden opposite"},
  "PHOTO": {
   "photo_bridge_from_quay": "a huge dark steel arch bridge with pale granite pylons seen across a harbour quay with a green and cream ferry",
   "photo_tower_hyde_park": "a very tall slim golden observation tower rising above an avenue of huge fig trees",
   "photo_st_marys_hyde_park": "a honey sandstone Gothic cathedral with two tall spires across a green park lawn",
   "photo_darling_skyline": "a skyline of glass towers above a blue harbour basin with white boats seen from an old wooden bridge",
   "photo_anzac_from_pyrmont": "a large cable-stayed bridge with two tall A-shaped pylons and fans of white cables over a blue bay",
   "photo_central_clock": "a tall square sandstone clock tower above a station colonnade and palm trees"}},
 "mumbai": {
  "seed": 4411, "name": "Mumbai", "neg": (", ashoka chakra, lion capital, gandhi, portrait, deity image, idol, om symbol, "
        "swastika, saffron flag, taj mahal palace hotel, slum, beggar, taxi roof sign"),
  "light": "soft monsoon light after rain with wet reflecting pavement",
  "pal": ("strictly limited palette: buff sandstone and blue-grey basalt, dark teak brown, faded cream and mint art deco "
          "plaster, muted grey-green, deep leaf green, bright yellow and warm orange only for small accents"),
  "P": {
   "gateway_of_india": "the Gateway of India, a monumental yellow basalt arch with one large central pointed arch, two side arches and "
        "four small turrets with pierced stone screens, on a waterfront plaza with pigeons, small wooden ferry boats on a "
        "grey-green sea",
   "csmt_mumbai": "a magnificent Victorian Gothic railway terminus with a high central stone dome, pointed arches, turrets, "
        "carved gables and arcaded wings, palm trees and a black and yellow taxi in front",
   "rajabai_clock_tower": "a very tall slender Gothic buff stone clock tower with an octagonal lantern and pinnacles, a university "
        "library with arcades at its foot, tall palm trees and a green cricket ground in front",
   "flora_fountain": "an ornate white stone Victorian fountain with a classical draped goddess statue on top, tiers of basins "
        "with water, on a round plaza surrounded by arcaded stone Victorian buildings",
   "marine_drive_mumbai": "a long curved seaside boulevard following a bay, a low sea wall with concrete tetrapods, a row of palm "
        "trees and pale art deco apartment houses, strings of lamps at dusk, grey-green sea",
   "girgaum_chowpatty": "a wide sandy city beach at sunset with small adult walkers, food stalls with plain awnings, "
        "a few wooden boats on the sand, a curved bay with apartment towers in the haze",
   "hanging_gardens_mumbai": "a terraced hilltop garden with topiary, dense dark green clipped leafy bushes in the outline of an "
        "elephant and a giraffe made only of leaves, flower beds, winding paths, a view over the bay",
   "kamala_nehru_park": "a green hilltop park with a big whimsical house shaped like a tall laced boot, painted stone with windows, a red "
        "roof and a small empty balcony, lawns and flowers, a view down to a curved bay with a seaside boulevard",
   "banganga_tank": "an ancient rectangular sacred water tank with long stone steps on all sides, surrounded by small stone "
        "temples with pointed spires and old houses, tall lamp pillars, ducks on the still green water",
   "haji_ali_dargah": "a white mosque and tomb with a white dome and a tall slender minaret on a small rocky islet in the sea, a "
        "long narrow causeway with small adult walkers leading to it, high waves, grey-green sea",
   "mahalakshmi_temple": "a Hindu temple seen from outside on a rocky seaside hill, a tall carved pale stone curved spire with a golden "
        "finial, steps with flower stalls full of marigold garlands and lotus flowers",
   "mumba_devi_temple": "a small old Hindu temple seen from outside in a busy bazaar lane, a stepped cream and orange carved "
        "spire above a wooden balcony facade, stalls with marigold garlands and brass pots",
   "crawford_market": "a Victorian market hall with a tall clock tower with a pointed roof, steep gables and walls of buff "
        "and red stone, heaps of mangoes, bananas and flowers on carts in front",
   "csmvs_museum": "a grand Indo-Saracenic museum of grey basalt and buff stone with a large white dome, small domed turrets and "
        "arcaded balconies, a green garden with tall palm trees in front",
   "jehangir_art_gallery": "a low modernist art gallery building from the 1950s with a wavy concrete canopy over the entrance, an "
        "open forecourt where adult artists show abstract paintings on the pavement, leafy trees",
   "david_sassoon_library": "a Victorian Gothic yellow stone library with pointed arches, a steep gable with a round clock and a balcony "
        "arcade, leafy trees and a garden behind",
   "afghan_church": "a Gothic Revival church of buff basalt with one very tall slim pointed spire, lancet windows, in a quiet green "
        "compound with large rain trees and palms",
   "st_thomas_cathedral_mumbai": "a white and cream colonial cathedral with a square crenellated tower with pinnacles, pointed "
        "windows, a small ornate Gothic fountain in front, palm trees",
   "keneseth_eliyahoo": "a pale sky blue and white Victorian synagogue building of three storeys with arched windows, columns "
        "and white stucco trim on a narrow street corner with trees",
   "oval_maidan_art_deco": "a row of 1930s art deco apartment buildings in cream, mint and pale yellow with curved balconies, "
        "streamlined horizontal bands and stepped towers, seen across a wide green field where adults play cricket, palm trees",
   "churchgate_station": "a modern flat-fronted railway station building from the 1950s with horizontal concrete bands and a wide "
        "canopy, commuter trains behind, black and yellow taxis and adult commuters with umbrellas",
   "wankhede_stadium": "a large modern cricket stadium seen from above at an angle, a ring of stands with white tensile fabric "
        "roof petals around an oval green field, the sea and apartment houses behind",
   "sassoon_docks": "an old fishing harbour with many colourful wooden fishing boats moored side by side, nets and baskets of "
        "fish on a stone quay, adult fish sellers in bright saris, old stone warehouses",
   "wellington_fountain": "a Victorian Gothic stone fountain on a traffic circle with a tiered carved stone centre and a slim spire, "
        "surrounded by grand old stone buildings with domes and arcades, trees",
   "mani_bhavan": "a modest two-storey old house with brown carved wooden balconies and shutters and a tiled roof on a quiet "
        "leafy street, flowering tree in front"},
  "PHOTO": {
   "photo_gateway_harbour": "a monumental yellow basalt arch with four turrets on a harbour waterfront with small wooden ferry boats and pigeons",
   "photo_queens_necklace": "a long curved bay with a seaside boulevard as a necklace of glowing lamps at dusk seen from a green hill",
   "photo_csmt_facade": "the Gothic front of a grand Victorian railway terminus with a stone dome, turrets and pointed arches",
   "photo_rajabai_oval": "a very tall slender Gothic clock tower behind a row of palm trees and a wide green field with adult cricket players",
   "photo_banganga_steps": "long stone steps around an old rectangular green water tank with small stone temples and tall lamp pillars",
   "photo_haji_ali_causeway": "a narrow causeway across a grey-green sea to a small islet with a white domed shrine and a slender minaret",
   "photo_flora_fountain": "an ornate white stone fountain with a classical draped statue on a crossing of arcaded Victorian buildings",
   "photo_chowpatty_sunset": "a wide sandy city beach at sunset with small adult walkers and a few wooden boats, towers in the haze"}},
}
L8 = "Qwen-Image-Lightning-8steps-V2.0-bf16.safetensors"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["postcards", "photos"])
    ap.add_argument("city", nargs="+")
    ap.add_argument("--seed-add", type=int, default=0)
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    only = set(filter(None, a.only.split(",")))
    for c in a.city:
        d = CITIES[c]
        src, seed = (d["P"], d["seed"]) if a.mode == "postcards" else (d["PHOTO"], d["seed"] + 20)
        for k, v in src.items():
            if only and k not in only:
                continue
            s = seed + a.seed_add
            lead = "illustrated travel postcard of" if a.mode == "postcards" else "illustrated scenic view of"
            print(json.dumps({
                "name": f"{a.mode}/{c}/{k}_s{s}", "w": 1088, "h": 1360, "seed": s, "model": "qwen",
                "steps": 8, "cfg": 2.5, "lora": L8,
                "prompt": f"{lead} {v}, in {d['name']}, {d['light']}, vertical composition, full bleed illustration, the "
                          f"landmark is the main subject. Style: {O}, {d['pal']}.",
                "neg": NEG + d["neg"]}))


if __name__ == "__main__":
    main()
