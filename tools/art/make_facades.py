#!/usr/bin/env python3
"""GTT facades, roof materials and roof items (plan 11 ch. 4.9, specs/citylook.md): JSONL for run_board.py.
Three pieces per archetype: body (upper storeys), ground and crown; roof materials and items seen from
straight above. Style strings and palettes follow specs/style.md; no text, numbers, logos, flags or people (R10).
  python3 make_facades.py havana_sample | pilot | roofs | items | rest | fix
Seeds: Havana sample 2401-2403, pilot 2411-2412, roofs 2421-2422, items 2431-2432,
the other 17 cities 2511-2512 and their roofs 2521-2522, repairs 2531-2532 and 2541-2542. Picked pictures and cuts: content/looks.yaml."""
import json, sys

FLAT = ("flat even neutral lighting, no cast shadows, straight-on orthographic elevation, perfectly vertical and "
        "horizontal lines, no perspective, the wall fills the whole picture edge to edge")
NOSIGN = ("absolutely no text anywhere, no letters, no numbers, no signs, no shop signs, no house numbers, no murals, "
          "no logos, no flags, plain blank walls")
NEG = ("text, letters, words, numbers, digits, inscription, typography, glyphs, writing, signboard, shop sign, street "
       "name plate, house number, neon sign, billboard, banner, logo, brand name, watermark, signature, flag, emblem, "
       "coat of arms, mural, portrait, graffiti, statue, people, person, face, child, car, vehicle, tree, plant in the "
       "foreground, sky, clouds, street, pavement, horizon, perspective, vanishing point, side view, corner of a "
       "building, tilted, vignette, picture frame, border, margin, photo, photorealistic, 3d render, blurry, low "
       "quality, deformed, nsfw")
TOP_NEG = ("text, letters, numbers, logo, watermark, signature, perspective, isometric, horizon, sky, house, building, "
           "roof edge, parapet, wall, facade, window, door, chimney, people, car, tree, vignette, border, frame, "
           "directional shadows, rain, photo, photorealistic, 3d render, blurry, low quality, nsfw")
PAINTED = "crisp edges, a little hand-painted wear, original artwork"
STYLE = {
 "havana": f"painted flat vector illustration, travel poster style, flat colour fills, sun-bleached colonial colours, {PAINTED}",
 "sydney": f"painted flat vector illustration, sunny harbour travel poster, flat colour fills, bright hard southern light colours, {PAINTED}",
 "mumbai": f"painted flat vector illustration, monsoon-weathered travel poster, flat colour fills, muted humid colours, {PAINTED}",
 "jakarta": f"painted flat vector illustration, tropical batik-coloured travel poster, flat colour fills, {PAINTED}",
 "miami": f"painted flat vector illustration, 1950s pastel travel poster, flat colour fills, clean bright white and pastel, {PAINTED}",
}
# tint wall: neutral light grey plaster, coloured from the city palette by tools/art/facade_atlas.py.
WALL = "the plaster wall is a plain neutral very light grey (#E6E6E6), only the listed details have colour"
GRID = "a regular grid of exactly four equal bays across and three storeys down, evenly spaced, every storey identical in height"
B = "seamless repeating texture of the upper storeys only of"
G = "seamless horizontally repeating strip of the ground floor of"
C = "seamless horizontally repeating strip of the top of"

# city/archetype: (tint, subject, body details, ground details, crown details)
PILOT = {
 "havana/deco": ("wall", "a worn Havana art deco apartment house",
    "ribbon windows with dark green frames under thin projecting concrete eyebrow ledges, vertical fluted fins between the bays, horizontal grooves, soft grey rain stains",
    "a plain terrace base with four wide openings closed by dark green folding wooden doors under one thin concrete canopy, a row of small round porthole windows above",
    "a stepped art deco parapet with vertical fluting and horizontal speed lines, plain wall below"),
 "havana/stucco": ("wall", "a faded neoclassical Havana town house",
    "tall rectangular windows with white moulded frames and small pediments, brown louvred shutters, white wrought-iron window grilles, flaking plaster with bare brick patches",
    "four tall windows with white iron grilles down to the floor and one wide brown wooden panelled door between plain pilasters",
    "a heavy moulded cornice with dentils and a solid parapet with plain rectangular panels"),
 "sydney/terrace": ("wall", "a row of Victorian terrace houses in inner Sydney",
    "deep verandas with ornate white cast-iron lacework railings, friezes and slender white posts, dark green French doors behind, a dividing wall between the houses",
    "a ground floor veranda with white cast-iron lace frieze and posts, dark green panelled doors with fanlights and tall sash windows, a low iron palisade fence along the bottom",
    "a parapet with small urns, a moulded cornice and round arched pediments, one per house"),
 "sydney/stone": ("none", "a colonial Sydney commercial building of honey-yellow sandstone",
    "large rough honey sandstone blocks (#D9B56A, #C9A057), round-arched sash windows with dark frames and carved keystones, a string course between storeys",
    "a rusticated honey sandstone base with four round arches, dark green timber doors and tall windows inside the arches",
    "a carved honey sandstone cornice with brackets and a plain parapet"),
 "sydney/glass": ("none", "a modern harbour office tower",
    "a clean curtain wall of steel-blue glass panes with thin silver mullions and a white spandrel band at each floor, a few panes lighter or darker, some with half-drawn blinds",
    "a tall transparent lobby of large clear glass panes between slender white columns, dark interior",
    "two rows of horizontal silver louvres in front of a plant room and a thin white edge"),
 "sydney/shed": ("none", "a wharf warehouse of painted corrugated iron",
    "vertical corrugated iron sheets in faded slate grey-blue and white with small square windows and riveted timber beams",
    "wide timber sliding doors in oxide red on iron rails between corrugated iron sheets, a heavy timber beam above",
    "corrugated iron under a simple timber gutter board"),
 "mumbai/deco": ("wall", "a Mumbai Marine Drive art deco apartment block",
    "wide balconies with rounded parapets and thin concrete eyebrow ledges over ribbon windows, some balconies closed with glass shutters, thin window air conditioners, dark monsoon streaks running down under every ledge",
    "a plain base with rounded columns, dark brown wooden doors and porthole windows, damp stains along the bottom",
    "a stepped parapet with three vertical fins above each second bay and horizontal bands, monsoon streaks"),
 "mumbai/stone": ("none", "a Victorian Gothic public building in Mumbai",
    "blue-grey basalt blocks (#7D8A93) with buff limestone trim (#D9C19A), pointed arches over paired windows, slender columns, dark teak shutters",
    "an arcade of four pointed arches in buff limestone on short round columns, deep dark shade behind, basalt walls",
    "a buff limestone cornice with carved brackets, small pointed gablets and pierced quatrefoil parapet"),
 "mumbai/chawl": ("wall", "an old Mumbai chawl tenement",
    "continuous open galleries on every storey with turned wooden railings and slim wooden posts painted green, rows of simple doors and barred windows in the shade behind, laundry in plain colours hanging on the railings",
    "small shops with grey roller shutters half open, dark interiors with stacked goods without labels, a sagging blue tarpaulin awning",
    "deep wooden eaves on brackets with a row of old clay tiles above the last gallery"),
 "mumbai/glass": ("none", "a tall Mumbai residential tower",
    "stacked balconies with greenish glass railings, off-white concrete frames, brown-tinted windows, air conditioner boxes on ledges, faint monsoon stains",
    "a two-storey podium with vertical off-white concrete fins and dark ventilation openings",
    "a concrete crown with deep horizontal slots and a water tank screen"),
 "jakarta/shophouse": ("wall", "a row of narrow Jakarta ruko shophouses",
    "narrow bays separated by pilasters, wide sliding windows with metal burglar bars, air conditioner units, faded striped awnings in green and orange, plastic water pipes",
    "four open shop fronts with metal roller shutters, two closed and two open on dark interiors with crates, striped canvas awnings above, blank sign boards in plain colours",
    "a plain parapet with vertical concrete louvres and a thin tiled ledge of red-orange clay tiles"),
 "jakarta/colonial": ("wall", "a Dutch colonial building in Kota Tua",
    "tall windows with many small panes and dark green panelled wooden shutters, thin white pilasters, a white string course between storeys, a little mould and flaking",
    "a base with four tall round-arched openings with dark green double doors and white surrounds, a grey stone plinth",
    "a wide white moulded cornice under a low overhanging edge of red-orange clay tiles with small dormers"),
 "jakarta/glass": ("none", "a Jakarta business district tower",
    "a curtain wall of sea-green and teal reflective glass in tall panes, thin dark mullions, a pale horizontal sunshade at each floor",
    "a high lobby with pale stone columns and dark green glass, a wide flat canopy",
    "a glass crown with vertical pale fins"),
 "jakarta/house": ("wall", "low Jakarta neighbourhood houses",
    "plain plastered walls with small louvred windows, decorative concrete ventilation blocks in geometric patterns, painted window frames in turquoise and yellow",
    "simple houses side by side with painted wooden double doors, low barred windows, tiled doorsteps in patterned tiles, a corrugated awning",
    "the overhanging edge of a red-orange clay tile roof with a wooden fascia board"),
 "miami/deco": ("wall", "a Miami Beach art deco hotel",
    "symmetrical ribbon windows with white frames under bright white concrete eyebrow ledges, vertical fluted fins, round porthole windows in the middle bays, horizontal racing stripes in white",
    "a white terrace porch with slim columns, a wide glass door with a porthole in the middle, a low white balustrade, a terrazzo step",
    "a stepped white and pastel parapet rising to a central vertical fin, with three thin horizontal bands"),
 "miami/condo": ("none", "a white Miami bayfront condominium",
    "continuous curved white balconies with aqua glass railings on every storey, dark blue floor-to-ceiling windows behind",
    "a white podium with vertical white fins and aqua glass, a row of slim round columns",
    "a white flat crown with a wide opening and an aqua glass railing"),
 "miami/glass": ("none", "a Brickell office tower",
    "a clean curtain wall of deep ocean-blue and turquoise glass with thin white mullions and a white band at each floor",
    "a double-height lobby of clear blue glass between white square columns",
    "tall blue glass panes ending in a thin white frame"),
 "miami/stucco": ("wall", "small Little Havana stucco houses and shops",
    "smooth stucco with white window surrounds, jalousie windows with horizontal glass slats, small decorative iron grilles, white shutters",
    "low shop fronts with wide windows under striped canvas awnings in coral and white, painted wooden doors, a decorative tiled base",
    "a plain white parapet with a row of barrel tiles in terracotta along the edge"),
}
ROOFS = {
 "havana/concrete": "worn cream and terracotta square paving tiles, sun-bleached, whitewashed patches, hairline cracks, thin joints, colours #D9CFBC, #C9BFA8, #C98F6B",
 "havana/tile": "overlapping rows of old terracotta barrel roof tiles running straight from top to bottom, faded orange and brown tones, colours #B8573C, #C96F4A, #A24A34",
 "sydney/corrugated": "corrugated galvanised iron sheets, straight vertical ridges, silver grey with a few lighter sheets and small rust spots, colours #C4CBD0, #AEB7BE, #D9DEE1",
 "sydney/tile": "overlapping rows of flat terracotta roof tiles, warm orange-red, straight horizontal rows, colours #B5583A, #C66A48, #9E4A30",
 "mumbai/corrugated": "patched rusty corrugated iron sheets of different ages with straight vertical ridges, two sheets of plain blue tarpaulin, colours #8A8378, #A0745A, #6F7F86, #3F6FA8",
 "mumbai/concrete": "weathered grey waterproofed concrete with dark monsoon stains and faint square joints, a little green moss, colours #8A8378, #9C958A, #6E6A60",
 "jakarta/tile": "overlapping rows of small red-orange Indonesian clay roof tiles, straight horizontal rows, a few darker mossy tiles, colours #B5583A, #C96A42, #8F452E",
 "jakarta/corrugated": "corrugated metal sheets with straight vertical ridges in faded grey, green and rust, colours #9AA3A0, #6F8F7C, #A8664A",
 "miami/paint": "smooth bright white painted flat roofing membrane with faint square seams and pale grey patches, colours #F2EFE8, #E9E4D8, #D8D6CE",
 "miami/tile": "overlapping rows of pale orange barrel tiles running straight from top to bottom, colours #E0A07A, #D98C64, #F0C2A0",
}
ITEMS = {
 "tank_black": "one round black plastic water tank with a round lid", "tank_blue": "one round blue plastic water tank with a round lid",
 "tank_orange": "one round orange plastic water tank with a round lid", "ac": "one square light grey rooftop air conditioning unit with a round fan grille",
 "solar": "one rectangular array of six dark blue solar panels with thin silver frames", "pool": "one rectangular turquoise swimming pool with a white rim and two plain sun loungers",
 "laundry": "two parallel clothes lines with plain coloured laundry hanging flat", "plants": "a group of six terracotta flower pots with green leafy plants",
 "tarp": "one wrinkled rectangular blue tarpaulin held down by bricks", "dish": "one round white satellite dish on a short mast",
}

# The approved sample (24. 12. 2026): body s2403, ground and crown s2401.
HAVANA = ("painted flat vector illustration, travel poster style, flat colour fills with a little hand-painted wear, "
          "crisp edges, original artwork")
WEAR = "weathered plaster with a few flaked patches showing bare brick and soft grey stains"
SAMPLE_TOP_NEG = NEG + ", facade, window, door, wall elevation, chimney, objects, directional shadows"
SAMPLE = {
 "havana/arcade/body": (1024, 1024, NEG,
    "seamless repeating texture of an old Havana colonial apartment house facade, upper storeys only: a regular grid "
    "of exactly four windows across and exactly four storeys down, evenly spaced, each a tall French door with "
    "turquoise louvred wooden shutters, a half-round fanlight of coloured glass in amber, blue and red above it, and "
    f"a narrow balcony with a black wrought-iron railing; thin plaster mouldings between storeys; {WEAR}; {WALL}"),
 "havana/arcade/ground": (1024, 512, NEG,
    "seamless horizontally repeating strip of the ground floor of an old Havana colonial street arcade: exactly four "
    "equal bays, each a tall round arch between plain stone columns, a deep dark shaded portico behind with a tall "
    f"louvred turquoise door, a plain stone base along the bottom edge and a moulding along the top edge; {WEAR}; {WALL}"),
 "havana/arcade/crown": (1024, 512, NEG,
    "seamless horizontally repeating strip of the top of an old Havana colonial house: a heavy plaster cornice with "
    "small brackets, above it a parapet of stone balusters between exactly four equal plain square piers, plain wall "
    f"below the cornice; {WEAR}; {WALL}; the picture ends exactly at the top of the parapet"),
 "havana/roof/concrete": (1024, 1024, SAMPLE_TOP_NEG,
    "seamless tileable texture, orthographic view looking straight down, of a flat Havana roof terrace: sun-bleached "
    "cream concrete and worn clay tiles in large square panels, thin joints, whitewashed patches, a few hairline "
    "cracks and grey rain stains, colours #D9CFBC, #C9BFA8, #C98F6B, uniform pattern filling the whole square"),
}


# The other 17 cities (plan 11 K7). Colours in words: the generator paints hex codes as text.
REST_STYLE = {
 "nyc": "crisp American city poster, flat colour fills, warm brick reds and cool blue shadows",
 "prague": "central European screen print poster, flat colour fills, soft pastel plaster colours",
 "tokyo": "clean Japanese city poster, flat colour fills, pale tile and concrete colours with small bright accents",
 "moscow": "bold Eastern European city poster, flat colour fills, ochre, cream and grey",
 "istanbul": "Ottoman miniature inspired city poster, flat colour fills, warm wood and stone colours",
 "rio": "Brazilian tropical travel poster, flat colour fills, sunny pastel colours",
 "hongkong": "dense Asian harbour city poster, flat colour fills, faded pinks, greens and concrete greys",
 "paris": "elegant French city poster, flat colour fills, cream limestone and zinc blue-grey",
 "london": "British city poster, flat colour fills, yellow-grey and red brick with white trim",
 "berlin": "modernist German city poster, flat colour fills, clean plaster and strong plain accents",
 "rome": "Italian city poster, flat colour fills, ochre, burnt sienna and travertine",
 "tehran": "Persian city poster, flat colour fills, sand-yellow brick with turquoise accents",
 "buenosaires": "Argentine city poster, flat colour fills, cream stone with bright awnings",
 "mexicocity": "Mexican city poster, flat colour fills, hot pink, yellow, dark red stone",
 "bangkok": "Thai city poster, flat colour fills, warm teak, cream concrete and golden light",
 "cairo": "Egyptian city poster, flat colour fills, dusty beige, raw brick and pale stone",
 "seoul": "Korean city poster, flat colour fills, clean white, brick red and cool grey",
}
GLASS_G = "a tall plain lobby of large glass panes between square columns, dark interior"
REST = {
 "nyc/brick": ("none", "a New York red brick tenement", "sash windows with pale stone lintels, black iron fire escapes with zigzag stairs in front of the two middle bays, a few window air conditioners",
    "a brownstone stoop with steps and iron railings, two arched dark doors and tall windows, a pale stone base", "a heavy dark green pressed-metal cornice with brackets over red brick"),
 "nyc/limestone": ("none", "a 1920s New York art deco office tower of pale limestone", "strong vertical stone piers between narrow columns of dark windows, dark metal spandrel panels with simple geometric relief",
    "tall shop windows in bronze frames between pale stone piers, a wide plain bronze canopy", "vertical limestone piers ending in small stepped tops"),
 "nyc/glass": ("none", "a modern Manhattan office tower", "a curtain wall of blue-grey glass with thin dark steel mullions and a dark band at each floor, a few lighter panes", GLASS_G, "a band of dark horizontal louvres"),
 "prague/baroque": ("wall", "a Prague baroque town house", "tall double windows with white moulded surrounds and small curved pediments, thin white string courses, white quoins between the bays",
    "rusticated plaster with two arched wooden gates and two shop windows with plain wooden frames", "a wide white moulded cornice under the lowest row of red clay tiles"),
 "prague/artnouveau": ("wall", "a Prague Art Nouveau apartment house", "tall windows with floral plaster ornament and rounded tops, small wrought-iron balconies, two shallow bay windows",
    "tall shop windows with rounded wooden frames and a carved green wooden door", "a wavy moulded cornice with plaster garlands"),
 "prague/arcade": ("wall", "an old Prague town house with an arcade", "simple small windows with plain white frames, slightly uneven plaster",
    "four low round arches on thick pillars with a deep dark arcade behind", "a simple white cornice under the lowest row of red clay tiles"),
 "tokyo/tile": ("none", "a small Tokyo office building clad in pale beige ceramic tiles", "a fine grid of small square tiles, wide sliding windows, a grey steel outside staircase in one bay, slim vertical blank panels in plain red, blue and yellow",
    "a glass shop front with a plain white fascia, vending machines without labels in plain red and blue, a grey roller shutter", "a plain tiled parapet with a thin metal rail"),
 "tokyo/mansion": ("wall", "a Tokyo apartment block", "continuous balconies with frosted glass and concrete fronts, laundry poles with plain futons hanging, air conditioner units, sliding doors behind",
    "a tidy entrance with a glass door, plain concrete wall, a row of closed grey garage shutters and small round shrubs", "a plain concrete parapet with a thin rail"),
 "tokyo/house": ("none", "small traditional wooden houses in an old Tokyo street", "dark brown wooden slat screens, white plaster panels, paper windows with thin wooden grids, narrow tiled ledges between storeys",
    "wooden sliding lattice doors with plain indigo cloth curtains above, a low stone base", "the edge of a blue-grey glazed tile roof with round end tiles and white plaster below"),
 "tokyo/glass": ("none", "a modern Tokyo tower", "a pale silver curtain wall with light blue glass and slim vertical white fins", GLASS_G, "slim vertical white fins ending in a thin frame"),
 "moscow/stalinist": ("none", "a monumental 1950s Moscow apartment house", "ochre-yellow plaster with cream pilasters, tall windows with heavy cream surrounds, balconies with cream balusters",
    "two storeys of dark red granite rustication with tall arched openings and heavy wooden doors", "a very deep cream cornice with large brackets and rosettes"),
 "moscow/panel": ("none", "a Soviet concrete panel apartment block", "square light grey concrete panels with dark joints, small windows, loggias each glazed differently in white, brown and green frames, a few air conditioners",
    "a plain concrete base with small dark cellar windows and two simple entrances under flat concrete canopies", "a plain concrete parapet with dark joints"),
 "moscow/classical": ("wall", "a neoclassical Moscow mansion", "tall windows with white triangular pediments, white half columns between the bays",
    "white rusticated plaster with arched windows and a wide double door", "a white cornice with dentils and a low balustrade"),
 "moscow/glass": ("none", "a modern Moscow business tower", "copper-tinted and dark blue glass in tall panes with thin silver mullions", GLASS_G, "a plain band of dark glass in a silver frame"),
 "istanbul/timber": ("none", "Ottoman wooden houses in Istanbul", "horizontal painted wooden boards in rust red, ochre and faded blue, one colour per bay, projecting upper bay windows on carved brackets, tall narrow sash windows",
    "a stone base with wooden double doors and windows with iron grilles", "a wide projecting wooden eave with slim brackets"),
 "istanbul/han": ("none", "an old Istanbul stone han", "alternating stripes of pale cut stone and thin red brick courses, pointed-arch windows with iron grilles",
    "four pointed arches with wooden shop shutters, striped stone and brick", "a saw-tooth brick cornice under a flat stone edge"),
 "istanbul/pera": ("wall", "a 19th century apartment house in the Pera quarter of Istanbul", "tall windows with moulded frames, closed cast-iron and glass bay windows on brackets, plaster garlands",
    "tall marble-framed shop windows and an iron and glass double door", "a deep moulded cornice with small brackets"),
 "istanbul/concrete": ("wall", "a modern Istanbul apartment building", "wide balconies with simple metal railings and striped awnings in orange and green, large windows, satellite dishes and flower pots",
    "small shops with plain awnings and grey shutters", "a plain concrete edge with a low railing"),
 "rio/modern": ("wall", "a modernist Copacabana apartment block", "rows of movable vertical sun shades in white and pale wood, long horizontal balconies with thin railings, deep shadows",
    "round concrete columns with a dark glass lobby behind and a wall of small blue and white tiles in a plain geometric pattern", "a thin flat white concrete slab edge"),
 "rio/colonial": ("wall", "a colonial town house in old Rio", "tall French doors with white stone frames and wrought-iron balconies, coloured wooden shutters",
    "three tall arched wooden doors and one window with stone frames", "a white moulded cornice under the lowest row of clay tiles"),
 "rio/hillside": ("none", "small self-built houses on a Rio hillside", "raw orange hollow brick with grey concrete columns and slabs, a few bays plastered and painted in turquoise, yellow or pink, small aluminium windows, blue water pipes",
    "simple metal doors and barred windows in raw brick and painted plaster, concrete steps", "an unfinished concrete slab edge with short steel rods and a brick course"),
 "rio/glass": ("none", "a Rio office tower", "a grid of white concrete frames with deep-set green-blue glass", GLASS_G, "a plain white concrete frame"),
 "hongkong/tower": ("none", "a slim Hong Kong residential tower", "faded pink and mint mosaic tiles, small projecting bay windows, an air conditioner box under every window, vertical drain pipes, drying racks with plain clothes",
    "a podium with concrete columns, a plain metal gate and dark ventilation grilles", "a plain tiled parapet with a horizontal concrete rail"),
 "hongkong/tonglau": ("wall", "an old Hong Kong tong lau shophouse", "enclosed balconies with green metal window frames and barred cages, laundry poles, peeling paint, rounded corners",
    "columns of a covered walkway with small shops behind, half closed metal shutters, crates and plain boxes", "a plain parapet with simple stepped panels"),
 "hongkong/net": ("none", "a building wrapped for repair in Hong Kong", "bright green mesh netting over a regular grid of bamboo scaffolding poles, faint windows behind, small tears in the net",
    "bamboo scaffolding poles over a plain covered walkway of corrugated sheets, dark passage behind", "the upper edge of green netting tied to bamboo poles"),
 "hongkong/glass": ("none", "a Hong Kong bank tower", "silver-grey and jade-tinted mirror glass in a square grid with thin steel lines", GLASS_G, "a plain silver steel band"),
 "paris/haussmann": ("none", "a Haussmann apartment building in Paris", "cream cut limestone, tall French windows with pale grey shutters, black wrought-iron railings, one continuous iron balcony along the whole storey",
    "a limestone base with tall shop fronts in dark green and dark red painted wood under plain canvas awnings, and one tall carved double door", "a slate-blue zinc mansard roof with small arched dormer windows above a limestone cornice"),
 "paris/faubourg": ("wall", "a plain old Paris faubourg house", "simple tall windows with louvred grey shutters, thin window rails, slightly uneven plaster",
    "a cafe front in painted wood with large panes and a plain dark red awning, a narrow door", "a zinc roof edge with two small dormers"),
 "paris/modern": ("none", "a 1970s Paris apartment tower", "white concrete frames with rounded window openings, orange and brown blinds", GLASS_G, "a plain white concrete band"),
 "london/terrace": ("none", "a London brick terrace", "yellow-grey stock brick, white sash windows with thin glazing bars, white stone sills and flat brick arches",
    "white stucco ground floor with black panelled doors, fanlights and black iron railings in front", "a white moulded parapet cornice over yellow-grey brick"),
 "london/victorian": ("none", "a red brick Victorian mansion block in London", "red brick with white stone bands, projecting bay windows, small white balustrades, decorated gables omitted",
    "red brick with wide white stone arches, dark green shop fronts with plain fascias", "a white stone balustrade over red brick"),
 "london/portland": ("none", "a grand London office building of Portland stone", "smooth pale stone with tall windows between flat pilasters, carved panels under the windows",
    "large round-arched windows in rusticated pale stone and a bronze double door", "a deep pale stone cornice with a plain attic storey"),
 "london/glass": ("none", "a modern City of London tower", "cool green-grey glass with slim silver fins and white blinds", GLASS_G, "a plain silver band with thin fins"),
 "berlin/altbau": ("wall", "a Berlin Altbau apartment house", "tall double windows with triangular and round white plaster pediments, small iron balconies, thin string courses",
    "rusticated plaster with a wide arched carriage gate and tall shop windows in plain frames", "a wide plaster cornice with brackets"),
 "berlin/plattenbau": ("none", "a renovated East Berlin panel block", "white and light grey concrete panels, balconies with solid fronts in plain blue, yellow and red, square windows",
    "a plain grey base with glass entrance doors under small flat canopies", "a plain white concrete edge"),
 "berlin/bauhaus": ("none", "a white Bauhaus building", "smooth white plaster with long horizontal ribbon windows in black steel frames, slim black railings",
    "a long black steel shop window band and one plain red door in white plaster", "a flat white plaster edge with a thin black rail"),
 "berlin/mural": ("none", "a plain fire wall of a Berlin house", "one huge abstract geometric painting of circles, triangles and wide curved bands in blue, orange, pink and black covering the whole wall, no windows",
    "the lower part of an abstract geometric wall painting in blue, orange and pink", "the upper edge of an abstract geometric wall painting under a thin metal strip"),
 "rome/palazzo": ("wall", "a Roman palazzo", "tall windows with travertine frames and small pediments, dark green louvred shutters, faded sun-worn plaster",
    "rough travertine rustication with a tall arched portal and barred square windows", "a deep travertine cornice under the lowest row of clay tiles"),
 "rome/house": ("wall", "an old house in Trastevere", "simple windows with brown and green louvred shutters, flaking plaster, small iron balconies with flower pots, a little ivy",
    "arched wooden doors, a small trattoria front with a plain cream awning, worn stone base", "wooden eaves under the lowest row of clay tiles"),
 "rome/travertine": ("none", "a monumental travertine building in Rome", "pale travertine with a regular grid of deep round arches, dark shade inside",
    "tall round travertine arches with deep dark shade inside", "a plain flat travertine attic band"),
 "tehran/brick": ("none", "a Tehran brick house", "sand-yellow brick laid in raised geometric patterns, tall windows with white frames, small balconies with simple iron railings, thin rows of turquoise tiles",
    "a sand-yellow brick base with metal double doors in blue and shop shutters", "a saw-tooth brick cornice with a row of turquoise tiles"),
 "tehran/stone": ("none", "a modern Tehran apartment block clad in travertine", "beige stone slabs, wide windows with dark frames, balconies with glass and evaporative cooler boxes",
    "polished stone columns, a glass lobby and a wide dark garage door", "a plain beige stone parapet"),
 "tehran/iwan": ("none", "an old Persian brick building", "tall pointed-arch niches with turquoise and deep blue geometric tile panels, brick lattice screens",
    "a row of deep pointed arches with turquoise tile edges and dark shade inside", "a wide frieze of turquoise and deep blue geometric tiles between brick bands"),
 "tehran/glass": ("none", "a Tehran office tower", "bronze and smoky grey glass in a concrete grid", GLASS_G, "a plain concrete band"),
 "buenosaires/french": ("none", "a French style apartment palace in Buenos Aires", "cream stone plaster, tall French windows, curved wrought-iron balconies with green plants",
    "a cream stone base with an iron and glass double door and tall shop windows", "a grey slate mansard roof with round windows above a cream cornice"),
 "buenosaires/propiedad": ("wall", "a mid-century Buenos Aires apartment block", "wide balconies on every storey, each with a green or white striped canvas awning, glass doors, plants, metal railings",
    "a marble and glass entrance, shops with plain awnings", "a plain edge with a brick terrace wall and climbing plants"),
 "buenosaires/caminito": ("none", "corrugated metal houses in La Boca", "corrugated iron sheets painted in strong cobalt blue, red, yellow and green, one colour per bay, windows with contrasting painted shutters, narrow iron balconies",
    "corrugated iron walls in red, blue and yellow with painted wooden doors, stone base", "a painted wooden edge board over corrugated iron in strong colours"),
 "buenosaires/glass": ("none", "a Puerto Madero tower", "pale blue glass with white slab edges and long balconies", GLASS_G, "a plain white slab edge"),
 "mexicocity/tezontle": ("none", "a colonial palace in the centre of Mexico City", "dark red volcanic stone walls with pale grey carved stone window frames, iron balconies",
    "dark red volcanic stone with three tall grey stone portals and heavy wooden doors", "a grey stone cornice with small plain finials over dark red stone"),
 "mexicocity/barragan": ("wall", "a modern Mexican house with thick plain walls", "large smooth areas of coloured plaster with very few small deep square windows, one long narrow slot window",
    "a smooth plaster wall with one large plain wooden gate and one deep square opening", "a thick plain plaster wall top"),
 "mexicocity/deco": ("wall", "an art deco apartment building in the Condesa district", "curved balconies, porthole windows, vertical fluted panels, steel windows with thin bars",
    "a black granite entrance with a steel and glass door, shop windows and climbing plants", "a stepped parapet with vertical fluting"),
 "mexicocity/glass": ("none", "a tower on Paseo de la Reforma", "greenish glass with diagonal white steel braces across the bays", GLASS_G, "a plain white steel band"),
 "bangkok/shophouse": ("wall", "a Bangkok shophouse row", "four narrow bays with metal window cages, plants, air conditioners, faded shutters in green and blue, tangled plain black cables across one storey",
    "open shops with folding metal gates, plastic stools and plain boxes, striped umbrellas", "a plain parapet with rows of ornamental concrete blocks"),
 "bangkok/teak": ("none", "old teak houses by a Bangkok canal", "dark teak boards with carved fretwork over the windows, louvred shutters, slim balconies",
    "teak folding doors on a raised wooden terrace over wooden posts", "carved wooden eaves boards"),
 "bangkok/condo": ("none", "a Bangkok condominium tower", "cream concrete with stacked balconies, dark glass doors, air conditioners behind louvres, small touches of gold",
    "a podium of vertical cream fins with dark parking decks behind", "a plain cream concrete band with a thin gold line"),
 "cairo/redbrick": ("none", "an unplastered Cairo apartment block", "grey concrete frame filled with raw red brick, plain windows with wooden shutters, small balconies with laundry, satellite dishes",
    "small workshops with metal roller doors in a concrete frame with red brick", "bare concrete columns with short steel rods above a brick parapet"),
 "cairo/khedival": ("wall", "a European style apartment house in Downtown Cairo", "tall windows with moulded frames and wooden shutters, wrought-iron balconies, plaster garlands, dusty stains",
    "tall shop fronts with plain stone frames and one grand iron double door", "a heavy moulded cornice with balustrade"),
 "cairo/mashrabiya": ("none", "a medieval house in Islamic Cairo", "alternating stripes of cream and rust-coloured stone, projecting dark wooden lattice bay windows on brackets, small pointed windows",
    "striped cream and rust stone with a tall pointed portal, stone benches and wooden shop shutters", "a row of simple leaf-shaped stone crenellations over striped stone"),
 "cairo/concrete": ("wall", "a modern Cairo residential block", "deep square balconies with curtains in plain colours, air conditioners, dusty windows",
    "shops with plain awnings and grey shutters", "a plain concrete edge with a low wall"),
 "seoul/apartment": ("none", "a Seoul apartment slab", "white concrete with continuous glazed balconies across the whole width, slim grey frames, one wide vertical stripe in plain blue-green",
    "a neat grey stone base with glass entrance doors and low shrubs", "a plain white concrete edge"),
 "seoul/villa": ("none", "a Seoul red brick villa house", "dark red brick with pale mortar, wide sliding windows in white frames, metal railings, outside pipes, pale stone bands",
    "a parking bay between concrete posts and a glass entrance door in red brick", "a red brick parapet with a thin pale stone edge"),
 "seoul/hanok": ("none", "a row of traditional Korean hanok houses", "white plaster panels between light brown wooden posts and beams, paper lattice windows",
    "a low wall of grey stone and white mortar, wooden double gates with plain iron rings, paper lattice doors", "the curved edge of a dark grey tile roof with round end tiles above wooden rafter ends"),
 "seoul/commercial": ("none", "a small Seoul commercial building", "wide windows covered by plain bright rectangular blank panels in yellow, red, blue and white on every storey, some vertical blank panels",
    "bright glass shop fronts with blank plain coloured fascia panels", "a plain parapet with a metal frame"),
 "seoul/glass": ("none", "a Seoul office tower", "deep blue glass with fine white horizontal lines", GLASS_G, "a plain white band"),
}
REST_ROOFS = {
 "nyc/tar": "flat dark grey tar roofing in wide overlapping strips with silver patched seams", "nyc/gravel": "fine pale grey roof gravel with faint square seams",
 "prague/tile": "red clay beaver-tail roof tiles in straight overlapping rows, slightly varied orange and red tones", "tokyo/concrete": "pale grey painted concrete roof with thin square expansion joints",
 "tokyo/tile": "blue-grey glazed Japanese wave roof tiles in straight rows", "moscow/metal": "grey painted standing-seam sheet metal roof with straight vertical seams, a few rusty spots",
 "istanbul/tile": "weathered terracotta barrel tiles running straight from top to bottom, brown and orange tones", "rio/tile": "sunny orange clay roof tiles running straight from top to bottom",
 "rio/fibre": "pale grey corrugated fibre cement sheets with straight vertical waves, a few darker sheets", "hongkong/red": "flat roof painted dull red-brown with worn patches and faint square joints",
 "paris/zinc": "blue-grey zinc roof sheets with straight vertical standing seams, slightly varied tones", "london/slate": "dark blue-grey slate tiles in straight overlapping rows",
 "berlin/bitumen": "mid grey bitumen roofing felt in wide straight strips", "rome/tile": "old Roman terracotta tiles running straight from top to bottom, ochre, pink and brown tones with a little lichen",
 "tehran/plaster": "pale sand-coloured mud plaster roof, smooth with fine cracks", "buenosaires/terracotta": "square dark red quarry tiles in a straight grid with thin pale joints",
 "mexicocity/painted": "flat roof painted brick red with worn pale patches", "bangkok/metal": "corrugated metal roof sheets in faded green, blue and rust with straight vertical ridges",
 "bangkok/glazed": "small glazed roof tiles in orange with a green border row, straight overlapping rows", "cairo/dust": "dusty beige concrete roof with fine sand and faint square joints",
 "seoul/green": "flat roof painted bright green waterproof coating with worn paler patches", "seoul/giwa": "dark grey Korean roof tiles running straight from top to bottom in rounded rows",
}


FIX_CROWNS = ["nyc/limestone", "tokyo/tile", "tokyo/mansion", "tokyo/house", "moscow/stalinist", "moscow/panel", "istanbul/timber",
              "istanbul/concrete", "rio/modern", "rio/hillside", "hongkong/tower", "london/victorian", "berlin/altbau", "berlin/plattenbau",
              "rome/house", "rome/travertine", "tehran/stone", "buenosaires/propiedad", "buenosaires/caminito", "mexicocity/deco",
              "bangkok/teak", "cairo/redbrick", "cairo/concrete", "seoul/villa", "seoul/hanok"]
FIX_WALLS = {
 "nyc/limestone": "only pale cream limestone and dark blue-grey windows, no brick, no red",
 "nyc/glass": "only blue-grey glass and dark steel, no brick, no red",
 "london/portland": "only pale grey-white stone and dark windows, no brick, no yellow, no red",
 "london/glass": "only cool green-grey glass and silver metal, no brick, no yellow, no red",
 "hongkong/glass": "only silver-grey metal and jade green glass, no pink",
 "moscow/glass": "only dark blue glass, copper-tinted glass and silver metal, no orange wall",
}
FIX_ROOFS = {
 "nyc/tar": "dark grey tar roofing felt in wide straight strips with thin silver seams and a few square patches",
 "nyc/gravel": "fine pale grey gravel, even, with a few darker stones",
 "prague/tile": "overlapping rows of flat red-orange clay roof tiles with rounded lower ends, straight horizontal rows",
 "tokyo/concrete": "smooth pale grey painted concrete with thin straight square joints",
 "tokyo/tile": "overlapping rows of blue-grey glazed curved roof tiles, straight horizontal rows",
 "moscow/metal": "grey painted sheet metal with straight vertical standing seams and a few small rust spots",
 "istanbul/tile": "overlapping rows of weathered brown and orange curved clay roof tiles running straight from top to bottom",
 "rio/fibre": "pale grey corrugated sheets with straight vertical waves, a few darker sheets",
 "hongkong/red": "dull red-brown painted concrete with worn paler patches and thin square joints",
 "paris/zinc": "blue-grey zinc sheets with straight vertical standing seams, slightly varied tones",
 "london/slate": "dark blue-grey slate tiles in straight overlapping horizontal rows",
 "berlin/bitumen": "mid grey bitumen felt in wide straight vertical strips with thin dark seams",
 "rome/tile": "overlapping rows of old curved clay roof tiles running straight from top to bottom, ochre, pink and brown tones",
 "tehran/plaster": "smooth pale sand-coloured mud plaster with fine cracks",
 "mexicocity/painted": "brick-red painted concrete with worn pale patches and thin square joints",
 "bangkok/metal": "corrugated metal sheets with straight vertical ridges in faded green and grey with rust spots",
 "cairo/dust": "dusty beige concrete with fine sand and thin square joints",
 "seoul/green": "bright green painted waterproof coating on flat concrete with worn paler patches and thin straight joints",
 "seoul/giwa": "overlapping rows of dark grey curved clay roof tiles running straight from top to bottom",
}
WALL_WORDS = "the plaster wall is a plain neutral very light grey, only the listed details have colour"
NEG_REST = NEG + ", pennant, flagpole, tower, spire, water, boat, sidewalk, kerb, hex code, colour code"
CROWN = ("wide flat frontal strip of the uppermost edge of a wall only, one long straight band of the same height across the "
         "whole picture, running past both side edges, no towers, no corners, no sky")


def emit(name, w, h, seeds, prompt, neg):
    for s in seeds:
        print(json.dumps({"name": f"{name}_s{s}", "w": w, "h": h, "seed": s, "model": "qwen", "prompt": prompt, "neg": neg}))


def main():
    what = sys.argv[1] if len(sys.argv) == 2 else ""
    if what == "havana_sample":
        for name, (w, h, neg, text) in SAMPLE.items():
            look = f"{NOSIGN}. {FLAT}" if neg is NEG else "flat even neutral lighting, no shadows, no text"
            emit(name, w, h, (2401, 2402, 2403), f"{text}. Style: {HAVANA}. {look}.", neg)
    elif what == "pilot":
        for key, (tint, subject, body, ground, crown) in PILOT.items():
            st, wall = STYLE[key.split("/")[0]], f"; {WALL}" if tint == "wall" else ""
            tail = f"Style: {st}. {NOSIGN}. {FLAT}."
            emit(f"{key}/body", 1024, 1024, (2411, 2412), f"{B} {subject}: {GRID}; {body}{wall}. {tail}", NEG)
            emit(f"{key}/ground", 1024, 512, (2411, 2412), f"{G} {subject}: exactly four equal bays; {ground}{wall}. {tail}", NEG)
            emit(f"{key}/crown", 1024, 512, (2411, 2412), f"{C} {subject}: {crown}{wall}; the picture ends exactly at the top edge of the building. {tail}", NEG)
    elif what == "roofs":
        for key, text in ROOFS.items():
            emit(f"{key.split('/')[0]}/roof/{key.split('/')[1]}", 1024, 1024, (2421, 2422),
                 f"seamless tileable flat surface pattern, a plain material swatch filling the whole square edge to edge: {text}. "
                 f"Orthographic flat texture seen exactly from the front, even neutral lighting, no shadows, no depth. Style: {STYLE[key.split('/')[0]]}.", TOP_NEG)
    elif what == "rest":
        for key, (tint, subject, body, ground, crown) in REST.items():
            st, wall = f"painted flat vector illustration, {REST_STYLE[key.split('/')[0]]}, {PAINTED}", f"; {WALL_WORDS}" if tint == "wall" else ""
            tail = f"Style: {st}. {NOSIGN}. {FLAT}."
            emit(f"{key}/body", 1024, 1024, (2511, 2512), f"{B} {subject}: {GRID}; {body}{wall}. {tail}", NEG_REST)
            emit(f"{key}/ground", 1024, 512, (2511, 2512), f"{G} {subject}: exactly four equal bays; {ground}{wall}. {tail}", NEG_REST)
            emit(f"{key}/crown", 1024, 512, (2511, 2512), f"{CROWN} of {subject}: {crown}{wall}. {tail}", NEG_REST)
        for key, text in REST_ROOFS.items():
            city, mat = key.split("/")
            emit(f"{city}/roof/{mat}", 1024, 1024, (2521, 2522),
                 f"flat repeating wallpaper pattern filling the whole square and continuing past every edge: {text}. Seen exactly "
                 f"from the front, even neutral lighting, no shadows, no depth, no border. Style: painted flat vector illustration, {REST_STYLE[city]}.", TOP_NEG)
    elif what == "fix":
        plain = f"painted flat vector illustration, flat colour fills, {PAINTED}"
        # A row of windows under the edge keeps the picture frontal; only the top part is used.
        for key in FIX_CROWNS:
            tint, subject, body, ground, crown = REST[key]
            wall = f"; {WALL_WORDS}" if tint == "wall" else ""
            emit(f"{key}/crown", 1024, 512, (2531, 2532),
                 f"straight frontal elevation of the top storey and the roof edge of {subject}, repeating to the left and right: at the "
                 f"bottom one row of four equal windows ({body}), above them {crown}{wall}. Style: {plain}. {NOSIGN}. {FLAT}.", NEG_REST)
        for key, colours in FIX_WALLS.items():
            tint, subject, body, ground, crown = REST[key]
            emit(f"{key}/body", 1024, 1024, (2531, 2532), f"{B} {subject}: {GRID}; {body}; {colours}. Style: {plain}. {NOSIGN}. {FLAT}.", NEG_REST)
            emit(f"{key}/ground", 1024, 512, (2531, 2532), f"{G} {subject}: exactly four equal bays; {ground}; {colours}. Style: {plain}. {NOSIGN}. {FLAT}.", NEG_REST)
        for key, text in FIX_ROOFS.items():
            emit(key.replace("/", "/roof/"), 1024, 1024, (2541, 2542),
                 f"seamless tileable flat surface pattern, a plain material swatch filling the whole square edge to edge: {text}. "
                 f"Orthographic flat texture seen exactly from the front, even neutral lighting, no shadows, no depth. Style: {plain}.", TOP_NEG + ", frame, border, picture in picture, plants, palm")
    elif what == "items":
        for key, text in ITEMS.items():
            emit(f"items/{key}", 1024, 1024, (2431, 2432),
                 f"game sprite seen exactly from directly above, bird's-eye plan view: {text}, centred, alone on a plain flat pure white background, "
                 "flat vector illustration, crisp edges, even light, no shadow, no text", TOP_NEG.replace("roof edge, parapet, ", ""))
    else:
        sys.exit(__doc__)


main()
