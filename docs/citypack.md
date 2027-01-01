# citypack – pipeline map

Go CLI (`tools/citypack`), každý krok jde spustit zvlášť a má cache v `run/citypack/<city>/`.
Geometrii počítá DuckDB přes CLI binárku (`duckdb`, rozšíření `spatial` a `httpfs`), takže Go zůstává
bez CGO a stejně se staví na Macu i na Sparku (ARM64). Cestu k binárce jde přepsat `DUCKDB=`.

## Kroky

Čísla pipeline (pruhy podle třídy, šířka uliček, zjednodušení, výškové pásy, prahy ploch) jsou v
`content/tuning.yaml` (`roads`, `buildings`, `ground`); chybějící klíč je chyba.

Cache nesleduje změny konfigurace: po úpravě `city.yaml`, `tuning.yaml` (šířky silnic) nebo
`landmarks.yaml` spusť `citypack -force build <city>` (stažená data zůstanou, `-refetch` je stáhne znovu).

| Krok | Vstup → výstup | Poznámka |
|---|---|---|
| `fetch` | Overture release → `raw/<vrstva>.parquet` | Z STAC indexu releasu (`collections.parquet`) vybere jen soubory, které protínají bbox oblasti. Midtown: ~5 min místo ~9 min na samotné budovy. |
| `detail` | `arteries.yaml`, `frame.geojson` → `detail.json` | Jen s `-arteries` (M30, `specs/citypack.md` „Tepny“): plný detail = centrum a pásy kolem tepen. Výsledky a spuštění: `plans/M30_TEPNY.md`. |
| `roads` | segmenty + konektory → `graph.pb` | Rozdělí segmenty v konektorech, ořízne hranicí oblasti (konec = uzavírka), zahodí slepé mosty/tunely, nechá největší komponentu, vyznačí ponechané silnice (`road_keep_classes`, `road_keep_names`) a doplní nejkratší spojky: nejdřív bez ohledu na směr, pak po směru jízdy tam i zpět, aby se z každé ponechané silnice dalo dojet k ostatním i s jednosměrkami (silnice ven z oblasti bez cesty zpět zůstanou). Ostatní silnice jsou uličky. Jména podle `city.yaml` `name_block` do `graph.pb` nejdou, `name_replace` místo nich dá jiné jméno (Teherán). |
| `widen` | budovy − koridory silnic | Šířka = pruhy × `lane_width_m` + 2 × `sidewalk_width_m`, uličky 1,5 × pruh. Jen silnice ve vrstvě 0 a pozemní polovina nájezdů (klient ji jede ve vrstvě 0; tunely vedou pod budovami, estakády nad nimi). |
| `buildings` | → `buildings.jsonl` | Výška: `height` → `num_floors` × 3,2 → (s `height_sources: [overture, ghsl]`) GHSL → `default_height_m`, viz „Výšky z GHSL“. Zjednodušení 1,5 m, sloučení sousedů ve stejném výškovém pásmu (DBSCAN 0,5 m). Památky a části budov (`building_part`) se neslučují; části památky se přeškálují na ruční výšku. |
| `ground` | voda, parky, náměstí, kolejiště → `ground.jsonl` | Sjednocení po druhu, ořez oblastí a mřížkou chunků. |
| `alleys` | uličky + budovy → `alleys.json`, `alley_probes.csv` | FL0 (`specs/flow.md`): ulička užší než `flow.gap_close_m` je `micro_only` (jen mikro vozidla) a dostane na oba konce sloupky (`Chunk.barriers`). |
| `nature` | voda, `land_use`, `land_cover` → `nature_water.jsonl`, `nature_green.jsonl`, `nature_shore.jsonl`, `nature_names.jsonl` | N0 (`specs/nature.md`): třída vody a zeleně, povrch, jméno; nepojmenované kusy řeky a moře převezmou jméno nejbližší pojmenované vodní linie (`nature.pipeline.water_name_search_m`), velké parky bez vnitřních ploch se dělí podle `land_cover`; mělčina podél břehu. `city.yaml` `water_class_by_name` přebije třídu podle jména (NYC: Upper New York Bay = moře). |
| `trees` | inventář stromů, OSM `natural=tree`/`tree_row`, parky → `nature_trees.json` | Stromy podél ulic se přichytí na chodník (`street_tree_snap_m`), v parcích a lesích Poissonův disk; nikdy na vozovce (silnice na terénu, i zapuštěné bez příznaku tunelu), v budově ani ve vodě; nejvýš `nature.trees_per_chunk_max` na chunk. `city.yaml` `tree_inventory` (URL CSV, sloupce, atribuce). |
| `elevation` | DEM → `elevation.json`, `graph_z.pb`, `terrain.bin` | T0 (`specs/terrain.md`): dem → clean → profile → pins → exaggerate → grade_clamp → conform → shade, viz níže. Bez `elevation_sources` zůstane balíček plochý. |
| `zones` | pěší segmenty a náměstí − koridory silnic → `zones_ground.jsonl`, `zones_barriers.jsonl` | Pěší zóny a sloupky (`specs/zones.md`): pásy `zones.street_width_m` kolem segmentů `pedestrian` a pěší náměstí, které protínají, bez koridorů silnic (+ `zones.gap_margin_m`). Hranice zóny bez hranice oblasti = zábrana (`Chunk.barriers`). |
| `trams` | segmenty `rail`/`tram` → `trams.pb` | Koleje jako vlastní obousměrný graf (rozdělení v konektorech, ořez oblastí, největší komponenta, bez slepých vleček kratších než `trams.min_track_m`). Zastávky se generují po úsecích mezi výhybkami (`specs/trams.md`). Město bez tramvají má prázdný graf. |
| `ferries` | segmenty `water` → `ferries.pb` | Trajektové linky ořezané oblastí, kusy aspoň `nature.pipeline.ferry_min_m`; `pack` doplní hladinu pod trasou. Trasy lodí jako kulisy (`specs/nature.md` v2 „Lodě“); bez linek prázdný seznam. Istanbul 54 tras. |
| `landmarks`, `spots` | YAML → `landmarks.pb`, `spots.pb` | Památka = nejbližší budova do 40 m od bodu (nebo `overture_id`). Spoty se přichytí na nejbližší ponechanou silnici. |
| `models` | `models.yaml` + CityGML v `raw/models/` → `models.pb` | M7 (`specs/models.md`): budovy zdroje ve výběru památky, převod souřadnic polynomem proloženým PROJ, čištění, rozpočet trojúhelníků, části s patou na terénu, střešní plán, náhled `preview/models/<id>.png`. `pack` doplní `replaces` a atribuci, `validate` hlídá rozpočty a patu. Mosty (v3) z IPR „Mosty 3D“ (`raw/models/mosty_shp/`, `models.yaml` `bridges`); `pack` ořízne most o silnice pod ním. Tokio (v5) z PLATEAU, souřadnice JGD2011 zeměpisné bez PROJ, jen LOD2. New York (v6) z NYC OTI 3-D Building Model, EPSG:2263, výšky ze stop na metry, `drop`. Moskva (v7) ručně: `source: manual`, parametrické tvary z `models.yaml`, půdorysy `from` ze surových vrstev Overture, bez souborů v `raw/models/`. Bez `models.yaml` krok nic nedělá. |
| `pack` | → `app/assets/cities/<city>/` | `manifest.pb`, `graph.pb`, `chunks/{x}_{y}.pb`, `landmarks.pb`, `spots.pb`; vše gzip protobuf, souřadnice v decimetrech. Střechy a země předtriangulované (earcut). Deterministický: kanonické prstence, úplné řazení, bez času buildu – stejný vstup dá stejné bajty. |
| `validate` | hotový balíček | Souvislý graf, mosty a tunely napojené na obou koncích, trasa ze startu ke každému spotu (po ponechaných silnicích, s jednosměrkami), žádná budova na ose silnice, žádné sloupky přes osu silnice, limit velikosti chunku, každá hero památka má budovu. S terénem navíc: výšky uzlů a konců hran souhlasí, žádná hrana (mimo `stairs`) nad `terrain.max_grade` (tolerance clampu se počítá na každý úsek profilu), int16 bez saturace, mosty nad vodou a silnicí aspoň `terrain.pipeline.bridge_min_clear_m` (pod plnou světlostí `terrain.bridge.clear_*` jen varování; u nájezdu mostu, blíž než `clear_road_m / bridge.max_grade` od místa, kde most dosedá, jen varování), okraj silnice na terénu do `road_gap_max_m` u aspoň 1 − `road_gap_share` vzorků (vzorek, kde je do úhlopříčky mřížky jiná silnice v jiné výšce, se nepočítá: conform dá bod mřížky nejbližší silnici). S přírodou: stromy mimo vozovku, budovy a vodu, limit stromů na chunk, velká voda má jméno. |
| `races` | `races.yaml` + hotový `graph.pb` → `races.pb`, `preview/race_<id>.png` | Tratě závodů (`specs/citypack.md` v8 „Tratě“), běží i samostatně nad staženým balíčkem. Viz „Tratě závodů“ níže. |
| `lod` | `terrain.bin` + budovy + zeleň → `lod/{x}_{y}.pb` | Vzdálený prstenec: terén po `terrain.lod.grid_m`, budovy sloučené po blocích, les a park jako hmoty, voda jedním povrchem; dlaždice = `terrain.lod.chunks`² chunků. |
| `preview` | → `preview/{city.png,index.html}`, s terénem `<city>_relief.png` a `steepest.json`, s přírodou `<city>_nature.png` | Přehledka a porovnání s OSM. Reliéf: stínování (pole `shade`) přes barvu výšky, ponechané silnice, 10 nejprudších pojmenovaných ulic (skutečný sklon = herní / `exaggeration`, na úseku aspoň 60 m). Příroda: třídy vody a zeleně, mělčina, stromy, popisky. |

## Tratě závodů (M28 R1, Prompts/10 kap. 4)

Tři tratě na město v `content/cities/<město>/races.yaml`: `short` (2–3,5 km), `eight` (3,5–6 km,
právě jedno křížení), `grand` (7–12 km); pásma a ostatní čísla jsou `race` v `content/tuning.yaml`.
Pravidla stavby a validace: `specs/citypack.md` v8 „Tratě“. Náměty tratí: Prompts/10 kap. 4.5.

**Postup pro nové město** (balíček se nestaví celý, stačí stažený):
1. `run/bin/citypack pull <město>` (balíček podle `packs.lock` do `build/packs/<město>`), postav
   `run/bin/racemap` (`cd tools/citypack && go build -o ../../run/bin/racemap ./cmd/racemap`).
2. Mapa ponechaných silnic: `run/bin/racemap <město> map:x0,y0,x1,y1 0.5 <soubor>.png` (metry
   od počátku města; modrá obousměrná, oranžová jednosměrka se šipkou, fialová most či tunel,
   zelené památky). Šedé uličky trať nesmí. `racemap <město> <památka> 200` vypíše ulice u památky,
   `racemap <město> nodes:<ulice> 0` křižovatky ulice s jinými ponechanými ulicemi (jména přesně
   jako v grafu, i s diakritikou).
3. Zapiš trať: `start` = křižovatka na rovince (rošt potřebuje 45 m rovně před čárou, ideálně
   uprostřed delší ulice, ne v zatáčce), `via` = body v pořadí jízdy. Křižovatky `{a, b}` jsou
   spolehlivější než památky: památka se přichytí na nejbližší silnici, a ta může vést špatným
   směrem (nábřeží v Praze). Na dvouproudé silnici s oddělenými pásy se průjezdní bod sám vybere
   na pásu, kam vede nejlevnější cesta; start ber na obyčejné ulici.
4. `CITYPACK_RACE_STREETS=1 run/bin/citypack races <město>` vypíše délku, kola, ulice trati
   a porušená pravidla; náhledy jsou v `run/citypack/<město>/preview/race_<id>.png` (i u trati, která
   pravidla porušuje). Typické opravy: smyčka kolem bloku nebo otočka = chybí průjezdní bod nebo
   jednosměrka vede opačně (obrať směr celé trati); „crossings“ = trasa se vrací přes vlastní uzel,
   přidej bod, který ji vede jinudy; „grid“ = posuň start na rovný úsek.
5. Průjezd autopilotem: `(cd web && npx vitest run test/raceTracks.test.ts)` jede každé město
   s `races.yaml` a balíčkem v `build/packs`; `RACES_REPORT=<soubor>` zapíše časy a místa vyproštění
   (`rescueAtM` = metry kola).
   Místo, kde autopilot uvízne, trať obejde.
6. `run/bin/citypack validate <město>`, `run/bin/citypack publish <město>` (zapíše `packs.lock`),
   placené město i `run/bin/metro bundles publish <město>` (`city_bundles.lock`), `run/bin/metro gen`
   (seznam tratí serveru). Náhledy pošli Ol1novi ke schválení (K10).

Do `note` napiš téma trati a proč chybí nebo se vyměnila památka z kap. 4.5.

**New York a Praha (R1, 2026-12-19).** NYC: `nyc_midtown` 2,8 km × 2 (6th Avenue, 50th, Lexington,
42nd; Times Square je o blok dál, 7th a 8th Avenue vedou opačně), `nyc_broadway_eight` 4,2 km × 2
(křížení Herald Square), `nyc_manhattan_grand` 9,6 km (West Street, Houston, FDR Drive a South
Street, City Hall; Hudson Yards, Carnegie Hall a OSN by trať prodloužily přes 12 km). Praha:
centrum Starého Města nemá ponechané silnice (pěší zóny) a Malá Strana má jedinou cestu na sever,
Letenskou, kde autopilot u Josefské uvízne (3 vyproštění). Proto `prague_new_town` 3,4 km × 2
(Resslova, Ječná, Legerova, Žitná), `prague_vinohrady_eight` 3,9 km × 2 místo hradní osmičky
(z hradu vede dolů jen Chotkova, Letenská a Nerudova jsou jednosměrné, Mánesův most končí;
křížení Legerova × Žitná × Anglická) a `prague_grand` 8,8 km (nábřeží, Vyšehrad, Nusle,
náměstí Míru, Vítkov, magistrála kolem Hlavního nádraží a Národního muzea; bez Petřína a Letné).

**Havana, Paříž, Londýn, Berlín, Řím (R3, 2026-12-19).** Havana: `havana_old_town` 3,2 km × 2
(Misiones, Prado, Capitolio), `havana_vedado_eight` 4,3 km × 2 (Univerzita, Malecón), `havana_malecon_grand`
11,6 km (Plaza de la Revolución, Calle G, Malecón; bez Torreónu). Paříž: `paris_louvre_opera` 2,1 km × 3
(Madeleine, Opéra, Vendôme, Concorde; Avenue de l'Opéra je jednosměrka, Louvre mimo),
`paris_seine_eight` 4,8 km (Invalidovna, křížení na Pont Alexandre III), `paris_tour_grand` 11,9 km
(Champs-Élysées, Pont Neuf, Alma, Trocadéro, Vítězný oblouk); Pont d'Iéna není ponechaný, Eiffelovka
je mimo všechny tři. Londýn: `london_westminster` 3,3 km × 2, `london_bridges_eight` 5,0 km (Bank,
Tower Bridge, London Bridge), `london_grand` 10,4 km (bez Marble Arch: Park Lane by vedla dvakrát přes
Hyde Park Corner). Berlín: `berlin_tiergarten` 3,2 km × 2 (Braniborská brána, Potsdamer Platz; smyčka
se Siegessäule je delší než 3,5 km), `berlin_linden_eight` 5,3 km (křížení Friedrichstraße × Unter den
Linden), `berlin_wall_grand` 11,8 km (East Side Gallery, Oberbaumbrücke). Řím: Via dei Fori Imperiali
není ponechaná, proto `rome_colosseum` 3,0 km × 2 bez Piazza Venezia (San Gregorio, Circo Massimo),
`rome_tiber_eight` 3,8 km × 2 (dva mosty, Navona; křížení na Ponte Vittorio Emanuele II; Svatopetrské
náměstí by přidalo křížení), `rome_seven_hills_grand` 9,5 km. Start na dvouproudé silnici: uzel, kterým
trať projede rovně; zatáčka v uzlu startu = chyba „grid“.

**Tokio (R3, 2026-12-19).** `tokyo_ginza` 2,8 km × 2 (Harumi-dōri kolem Kabuki-za k trhu Tsukiji,
Shin-ōhashi-dōri u Hama-rikyū, zpět Chūō-dōri kolem hodinové věže), `tokyo_palace_eight` 4,4 km × 2
(smyčka kolem Parlamentu a Sakuradamonu po palácovém příkopu a smyčka Hibiya-dōri, Sotobori-dōri;
křížení Sakurada-dōri × Kokkai-dōri; Tokyo Tower a Roppongi jsou o 2 km jižněji a osmičku by
protáhly přes 6 km), `tokyo_sumida_grand` 9,3 km (Ueno, Asakusa-dōri k Asakuse, přes Sumidu ke
Skytree, zpět Kasuga-dōri a mostem Kuramae; bez nádraží, Nihonbashi, Kokugikanu a Kachidoki, jinak
přes 12 km nebo s křížením).

**Moskva (R3, 2026-12-19).** `moscow_manege` 2,9 km × 2 (Borovická věž, Mochovaja kolem Manéže,
Vozdviženka, Nikitský bulvár, Znamenka; celý okruh kolem Kremlu má kvůli jednosměrnému Kremelskému
nábřeží a okruhu Kitaj-gorodu nejméně 4,1 km), `moscow_zamoskvorechye` 4,9 km × 1 (Jakimanka,
Kadaševské nábřeží, Ordynka, Žitnaja; křížení Ordynka × Kadaševskaja; přes řeku by osmička měla
6,5 km, Bolšoj Kamennyj most z Kremelského nábřeží nenajede) a `moscow_garden_ring` 11,6 km
(Sadový okruh od Kudrinské k Rudé bráně, Mjasnickaja, Lubjanka, nábřeží pod Kremlem a Zarjadjem,
Mochovaja; bez MID, Gorkého parku a Kotělnické, celý Sadový okruh má 15 km).

**Istanbul (R3, 2026-12-19).** `istanbul_galata` 2,1 km × 3 (Tersane podél Zlatého rohu, Şişhane,
dolů Okçu Musa a Bankalar kolem Galatské věže), `istanbul_sultanahmet` 3,7 km × 2 (mořské hradby na
Kennedy Caddesi, Hippodrom, Modrá mešita; křížení Aksakal × Küçük Ayasofya). Osmička a krátký okruh
si vyměnily téma: smyčka přes oba mosty nemá křížení ani rovinku pro rošt a jednosměrky Sultanahmetu
se samy kříží; Hagia Sophia, Topkapı a Sirkeci nemají ponechanou silnici do 150 m.
`istanbul_bosphorus` 9,8 km (Bosporem z Tophane do Kabataş, Taksim, Atatürkův most, Eminönü
s otočkou u Sirkeci, Galatský most); okruh přes oba kontinenty (most 15 Temmuz a tunel Avrasya) má
asi 21 km a Ortaköy je slepý. Vlásenku z Ragıp Gümüşpala rovnou na Galatský most autopilot neprojede.

**Rio de Janeiro (R3, 2026-12-19).** `rio_copacabana` 3,1 km × 2 (Avenida Atlântica, Figueiredo de
Magalhães, Nossa Senhora de Copacabana do Leme, Princesa Isabel); `rio_arpoador_eight` 4,9 km × 1
místo osmičky Lagoa a Ipanema (okruh kolem Lagoy má sám asi 6,5 km a Ipanema má ponechané příčné
ulice jen na koncích): Joaquim Nabuco, Vieira Souto, Francisco Otaviano pod Arpoadorem a Copacabana,
křížení Nossa Senhora de Copacabana × Joaquim Nabuco; `rio_centro_grand` 11,5 km (Lapa, Mem de Sá
kolem Sambadromu, tunel Santa Bárbara na jih, Botafogo, Senador Vergueiro, Catete, Glória,
Beira-Mar; tunelem na sever autopilot u severního portálu uvízne, Městské divadlo, Muzeum zítřka
a nábřeží Flamenga by trať prodloužily přes 12 km).

**Hongkong (R3, 2026-12-19).** `hongkong_central` 2,8 km × 3 (Hollywood Road kolem Man Mo a Tai Kwun,
Wyndham, Ice House Street, Queen's Road Central; Garden Road vede jen dolů a smyčka přes ni nebo přes
přístaviště je delší než 3,5 km), `hongkong_kowloon_eight` 5,3 km × 1 (osa Nathan Road, jižní smyčka
ke Clock Tower a Cultural Centre, severní k Temple Street; křížení Nathan × Austin Road) a
`hongkong_island_grand` 10,1 km (Gloucester Road kolem Noonday Gun k Victoria Parku, Queen's Road
East, serpentina Cotton Tree Drive a Garden Road; balíček má jen jeden tubus Cross-Harbour Tunnel
a Peak Road na vrcholu končí, takže chybí okruh přes přístav i přes Peak).
**Teherán (R3, 2026-12-19).** `tehran_laleh_park` 2,7 km × 3 (Kargar, Keshavarz, Hejab a Fatemi
kolem parku Laleh; brána univerzity je o dva bloky jižněji), `tehran_valiasr_eight` 5,2 km × 1
(Ferdosi, Valiasr, Takht-e Jamshid, křížení Hafez × Enghelab), `tehran_grand` 10,1 km (Ferdosi,
Azadi, Karegar, Moniriyeh; věž Azadi je 5 km na západ, Golestán a bazar v uličkách bez silnic).
**Jakarta (R3).** `jakarta_monas` 3,2 km × 2 (Lapangan Banteng a Medan Merdeka Timur; celý okruh
kolem náměstí Merdeka má 3,6 km), `jakarta_kota_tua_eight` 3,9 km × 2 (Kopi, Gedong Panjang, Pintu
Kecil, Malaka; nádraží Kota a Kota Intan za kanálem bez průjezdu), `jakarta_grand` 11,4 km
(Thamrin, Sudirman, Taman Suropati, Monas, Lapangan Banteng; GBK je 5 km stranou).
**Buenos Aires (R3).** `buenosaires_9_de_julio` 3,0 km × 2 (Avenida de Mayo, Callao, Corrientes;
Colón dva bloky severně), `buenosaires_puerto_madero_eight` 4,7 km × 2 (Plaza de Mayo, doky,
křížení Moreau de Justo × Belgrano u mostu přes dok; Puente de la Mujer je jen pro pěší),
`buenosaires_grand` 11,1 km (Paseo Colón, Libertador, Alvear, 9 de Julio; La Boca a Floralis
Genérica by trať prodloužily).
**Mexiko (R3).** `mexicocity_condesa` 2,5 km × 4 (kolem Parque México a Parque España; ovál
Amsterdam nemá ponechané silnice), `mexicocity_reforma_eight` 5,1 km × 1 (Revolución, Cuauhtémoc,
Glorieta, Ángel, křížení Insurgentes × Reforma; Diana je až na velké trati), `mexicocity_grand`
10,8 km (Eje Central, Bellas Artes, Zócalo, Alameda, Reforma s Ángelem a Dianou; rovně po
Chapultepecu pod Glorietou autopilot uvízne, trať jede po Insurgentes; Chapultepec s hradem
a muzeem by ji prodloužily přes 12 km). Most #2883 trať nepoužívá.
**Bangkok (R3).** `bangkok_rattanakosin` 2,5 km × 3 (Bamrung Mueang u Obří houpačky, Maha Chai
u Loha Prasat, Ratchadamnoen kolem Pomníku demokracie, Tanao; Zlatá hora o blok východně, pevnost
Phra Sumen 1 km severně), `bangkok_yaowarat_eight` 3,5 km × 2 (Yaowarat, Charoen Krung u Wat
Mangkon, křížení Ratchawong × Yaowarat; Wat Traimit a Hua Lamphong za jednosměrkami opačným
směrem), `bangkok_grand` 11,7 km (Rama IV od Hua Lamphong k Lumphini, Surawong, Charoen Krung,
Yaowarat, Memorial Bridge, Pak Khlong Talat; druhý břeh s Wat Arun, Wat Pho a MahaNakhon by trať
prodloužily na 18 km).

## Terén (M5, `specs/terrain.md`)

`city.yaml`: `elevation_sources` (pořadí = priorita): `local` čte první `content/cities/<id>/dem/*.asc`
(ESRI ASCII grid ve WGS84, postup v `dem/README.md`; adresář je mimo git), `terrain_tiles` stáhne
AWS Terrain Tiles (Terrarium PNG, zoom `terrain.pipeline.dem_zoom`) do `run/citypack/<city>/tiles/`,
`gsi_tiles` výškové dlaždice GSI DEM5A (Japonsko: 5 m z laseru, holý terén, zoom nejvýš 15, voda
a moře bez dat se dopočítají z okolí) do `tiles_gsi/`. Hladina vody je dolní kvartil výšek po
břehu; `water_level_m` (jméno → skutečné metry) ji přebije, kde to nesedí (Kōtō drží vnitřní
řeky pod přílivem: Oyoko River 0 m).
`elevation_is_bare_earth: false` = povrchový model: `clean` vyřízne budovy a vyhladí
(`clean_sigma_m`, u hrubého zdroje `clean_sigma_coarse_m`). Kód dlaždic je port z
MountainsSimulator/terrain-fetch (`internal/dem/`).

- **profile**: výška hran zhuštěných po `profile_step_m`, vyhlazená po trase (`profile_window_m`:
  `lidar` pro lokální mřížku, `coarse` pro dlaždice). Zapuštěná silnice bez příznaku tunelu (příčné
  ulice Central Parku) jede po terénu.
- **pins**: mosty mají dolní mez (voda + `bridge.clear_water_m`, silnice + `clear_road_m`,
  ikonické mosty `landmarks.yaml` `deck_height_m`), tunely horní (`tunnel.depth_*`); obě omezené
  tím, kam se z konců stavby dá dojet sklonem `bridge`/`tunnel.max_grade`.
- **grade_clamp**: sklony hran na `terrain.max_grade` podle třídy. Meze, které se navzájem
  vylučují, povolí dřív, než ze silnice udělají schody: nejdřív meze na koncích porušeného úseku,
  pak aktivní meze do `(clear_road_m + depth_land_m) / bridge.max_grade` po síti (portál tunelu
  a nájezd estakády spojené krátkou ulicí, Mrázovka u Radlické).
  Po clampu **fairing** (`profile_fair_passes`): pila rovina–max. sklon–rovina na strmých
  kopcích se vyhladí k průměru sousedů (v mezích) a clamp proběhne znovu.
- **parallel_roads** (v7): pozemní silnice, které se kreslí přes sebe, se při clampu i vyhlazování
  stahují na společnou výšku (`parallel_roads`: okraj `margin_m`, vůle `tol_m`, dvojice nad `max_m`
  se nechá být). Poslední průchody jen vyhlazují, aby profil neměl zlomy, které mřížka 8 m neunese.
  Validate hlásí „road under a parallel road“; strop `share`, pro svahy Ria a Istanbulu
  `validate_terrain.parallel_share`.
- **conform**: terén řídí jen pozemní hrany (ne most ani tunel, vrstva 0 na obou koncích; mosty
  Overture ve vrstvě 0 jako Mánesův most se neberou). Bod mřížky do úhlopříčky buňky od vozovky
  nese výšku silnice; o sdílený bod vyhraje ponechaná silnice, pak nejbližší, pak vyšší. Pak
  **fit** (`conform_fit`): vzorky po 2 m po vozovce opraví rohy svých buněk (Kaczmarz), jen kde
  celá buňka patří téže hraně. Dál přechod `blend_m` k terénu; ve vodě dno (hladina −
  `underwater_m`), jen body pásu silnice na břehu drží její výšku. Voda se pozná podle týchž
  trojúhelníků, které kreslí balíček; kde se potkají dvě vodní tělesa, platí nižší hladina.
- **shade**: Horn, sklony násobené `shade_strength` (jen kanál `shade`).
- Podzemní vodní toky (Overture `level` < 0 nebo `tunnel=*`, Rudolfova štola pod Letnou) do
  vody ani do jmen nepatří.
- Mosty, nájezdy a estakády (každá netunelová hrana mimo terén, i most Overture ve vrstvě 0:
  Praha 53, NYC 61): v jejich půdorysu + `nature.pipeline.deck_tree_margin_m` neroste strom;
  validate hlídá 0 stromů v půdorysu a spojitou výšku desky (konec hrany = výška uzlu, skok
  uvnitř hrany ≤ 0,05 m).
- T3b: uzel, kde ponechaná silnice na konstrukci potká jen vedlejší silnice na zemi, zůstává na
  konstrukci; hrany na konstrukci u obou konců mají sklon mostu (Nuselský most: nájezdy 0,20 →
  0,08, deska neklesá na svah). Pozemní hrana, která z uzlu mostu pokračuje ve vzduchu nad
  conformovaným terénem (`elevated_flag`), je most (NYC West 38th Street, 2 hrany); profil a
  conform pak běží znovu. Terén do poloviny šířky silnice + `trench.margin_m` nese výšku silnice
  (validate: nad silnicí ≤ `trench.max_m` až na `trench.share` vzorků).
- Sloupky (zóny i uličky) se v kroku `pack` ořežou o vozovky ponechaných silnic a půdorysy mostů a
  nájezdů (Čechův a Jiráskův most); validate jich tam chce 0. Stromy v půdorysu desky, kterou
  označil až krok `elevation`, `pack` vypustí.
- Hrana nad vodou aspoň `bridge_over_water_m` v kuse, napojená na obou koncích, je most i bez
  příznaku (NYC: 2 hrany); slepá hrana nad vodou (molo) zůstane silnicí.
- Nájezd z vrstvy 0, jehož pozemní polovina vede přes vodu, se rozdělí u břehu (první bod nad
  vodou, aspoň `bridge_ramp_min_m` od pozemního uzlu): nájezd drží index hrany, mostovka 1→1 se
  přidá na konec grafu (spoty se proto přichytávají na `graph_z.pb`). Bosporský most (2,4 km
  z asijské země na evropskou estakádu: asijská polovina nad úžinou ve vrstvě 0, bez zábradlí)
  a Galatský most.
- `deck_height_m` je skutečná výška nad vodou, převýší se jako terén.
- `elevated_flag` platí i obráceně: pozemní hrana, která do uzlu mostu vede pod conformovaným
  terénem (> `buried_m` aspoň `run_m`), je most (Haydarpaşa Köprüsü: u paty nadjezdu vlastnila
  buňky Tıbbiye Caddesi o 10 m výš, auto jelo po terénu 2,1 m nad mostovkou a spadlo na ni).
  Kotva výšky paty v conformu ani pahýl mostovky jako silnice nefungovaly: rozbily pás sousední
  silnice (Praha Kongresová, Tokio C1).

Zdroje: NYC AWS Terrain Tiles (USGS 3DEP, veřejné dílo; NYC 1 ft DEM má neověřenou licenci).
Praha zatím také AWS Terrain Tiles (EU-DEM/SRTM, ~25 m, povrchový model): ČÚZK DMR 4G i 5G jsou
jen LAZ v S-JTSK (ATOM `atom.cuzk.gov.cz/DMR4G-SJTSK`), převod na mřížku potřebuje PDAL/GDAL
(`content/cities/prague/dem/README.md`). Po převodu stačí `elevation_sources: [local]` a
`elevation_is_bare_earth: true`.

## Výšky z GHSL (M21 X4, 2026-12-18)

`city.yaml` `height_sources: [overture, ghsl]` (jen tyto dvě hodnoty, Overture vždy první): obrys
budovy nebo části bez `height` i `num_floors` dostane výšku z **GHS-BUILT-H R2023A** (JRC Global
Human Settlement Layer, průměrná čistá výška zástavby ANBH, epocha 2018, mřížka WGS84 3″ ≈ 90 m).
Co nemá ani GHSL, dostane `default_height_m`. Ostatní města zůstávají na `[overture]`, jejich
`buildings` dává stejné bajty jako dřív.

- **Stažení:** jen dlaždice 10° × 10°, které pokrývají bbox oblasti (`internal/ghsl`, Bombaj jedna:
  `…_R8_C26`, zip ~60 MB). Mřížka dlaždic není zarovnaná na celé stupně (R8_C26 začíná na 69,99208° E,
  19,09958° N). GeoTIFF (BigTIFF, Float32, LZW, dlaždice 256²) zůstává v
  `run/citypack/<city>/ghsl/`, zip se smaže; `-refetch` stáhne znovu. Dlaždice bez souboru (moře,
  404) se přeskočí. Čte se jen výřez oblasti + 2 buňky, čtečka je v Go bez GDAL.
- **Vzorkování po obrysu:** průměr zastavěných buněk (hodnota > 0), jejichž střed leží v obrysu
  (díry se odečtou); malý obrys bez středu buňky vezme buňku pod `ST_PointOnSurface`; když je ta
  nezastavěná (0), průměr zastavěných sousedů 3 × 3. Výsledek se ořízne na
  `buildings.ghsl_min_m`…`ghsl_max_m` (`content/tuning.yaml`, 3–120 m) a zaokrouhlí na dm.
  Vzorkuje se před zjednodušením a slučováním do hmot, takže se výšky dál slučují po pásmech
  `height_bands_m` jako dřív.
- **Výstupy:** `ghsl_heights.csv` (id, part, výška) a `ghsl_heights.json` (kandidáti, navzorkováno,
  oříznuto, průměr) v pracovním adresáři.
- **Licence:** © European Union, 1995–2026, JRC; CC BY 4.0 (Commission reuse policy, `copyright.txt`
  u dat). Citace: Pesaresi M., Politis P. (2023), GHS-BUILT-H R2023A, doi:10.2905/85005901-3A49-48DD-9D19-6261354F56FE.
  Změna proti zdroji (průměr po obrysu) je uvedená v řádku `Manifest.attribution` (`ghsl.Attribution`),
  v poznámkách release balíčku (`citypack publish`) a na obrazovce O mapách (`aboutCityData`).
- **Omezení:** 90m buňka je průměr bloku, ne jedné budovy: věže a nízké přístavky v téže buňce
  dostanou stejnou výšku. Hero památky drží ruční `height_m` z `landmarks.yaml`.

## Terén a příroda v číslech (M5, 2026-11-23)

| | New York | Praha |
|---|---|---|
| zdroj výšek | AWS Terrain Tiles (3DEP) | AWS Terrain Tiles (EU-DEM), DMR čeká na GDAL |
| z0, převýšení | −1 m, 2,0 | 183 m, 2,0 |
| schody, povolené meze | 0, 94 | 0, 446 |
| okraj silnice mimo terén > 0,3 m | 187 z 100 516 (0,2 %) | 240 z 55 429 (0,4 %) |
| vozovka ponechané silnice vs terén > 0,15 m (T3) | 79 z 187 946, max 0,42 m | 191 z 82 919, max 0,87 m (serpentiny) |
| body mřížky ve vodě nad hladinou (T3) | 0 | 0 (dřív 357, max 32 m pod mosty) |
| mosty pod plnou světlostí (varování) | 14 vzorků | 171 vzorků (nábřeží u předmostí) |
| stromy (žádný v půdorysu mostu či nájezdu) | 60 996 (35 392 ze Street Tree Census) | 32 782 (OSM + parky) |
| sloupky na vozovce či mostě (T3b) | 284 → 0 | 64 → 0 |
| terén > 0,3 m nad silnicí vedle ní (T3b) | 121 z 451 224 | 686 z 269 091 (Nerudova 8 z 1 062, max 0,68 m) |
| uzavřené štěrbiny, `micro_only` uličky | 9 080, 57 | 3 655, 99 |
| balíček | 4,5 MB | 3,1 MB |

Nejprudší ulice Prahy podle náhledu: Nad Laurovou, Nad Štolou, Donská, Zámecká, Thunovská (14–16,5 %
skutečného sklonu; strop dává `max_grade.alley` 0,33 / převýšení 2,0).

## Ověřeno proti datům (OVĚŘ z plánu, release 2026-11-18.0)

- **`lanes`** ve schématu segmentu pořád není. Pruhy jsou default podle třídy (`defaultLanes` v `roads.go`);
  upřesnění z OSM `lanes` by vyžadovalo extra OSM extrakt – zatím ne.
- **Jednosměrky**: `access_restrictions` s `access_type: denied` a `when.heading` (`backward` = jednosměrka
  ve směru geometrie). Počítají se jen bezpodmínečná omezení (bez módu, času, účelu).
- **Vrstvy**: `level_rules` (hodnoty −3…5) se zaokrouhlí na −1/0/+1; bez nich `road_flags` `is_bridge` / `is_tunnel`.
- **Čtvrti**: Overture `divisions` pokrývá Midtown jen komunitními obvody a pár mikročtvrtěmi →
  ruční `districts.yaml` na manhattanské mřížce (obdélníky ulice × avenue, první shoda vyhrává).
- **Výšky**: Overture má výšku u ~98 % budov Midtownu, NYC Building Footprints proto nejsou zapojené
  (`height_sources: [overture]`). GHSL doplňuje výšky obrysům bez výšky (viz „Výšky z GHSL“, Bombaj,
  Soul, Mexico City, Bangkok a Káhira); generování hmot z GHSL tam, kde obrysy chybí, není hotové.
- **DuckDB vs go-duckdb**: zvolena CLI binárka (bez CGO). DuckDB 2.0 vyžaduje `SET geometry_always_xy = true`.

## Midtown v číslech (M0)

~4 000 uzlů, ~4 700 hran (2 873 ponechaných), 9 407 hmot budov, 209 chunků, balíček 0,6 MB.

## Manhattan v číslech (M1)

Manhattan jižně od 110th St s mosty Brooklyn, Manhattan, Williamsburg a Queensboro a krátkými předmostími
(DUMBO, Williamsburg, Long Island City); brooklynské předmostí Brooklyn Bridge sahá po Tillary Street,
takže sjezd i nájezd tvoří smyčku (balíček 1474376be4b8, 2026-12): 17 234 uzlů, 20 233 hran, 897 chunků
(dřív 17 065 uzlů, 20 037 hran, 32 246 hmot budov, 896 chunků),
90 spotů (30 se minihrou, 8 budek, 12 vstupů do metra, 20 fotomíst, 6 občerstvení, 5 obchodů se suvenýry, 1 bar bez minihry), balíček 2,6 MB. Build s `-refetch` ~5 min.

## Praha v číslech (M3)

Praha 1 a 2 s Letnou, Holešovicemi, Karlínem, Žižkovem, Vinohrady, Smíchovem a Vyšehradem
(`plans/M3_PRAHA.md`): 12 510 uzlů, 14 419 hran (4 524 ponechaných, z toho 435 spojek kvůli
jednosměrkám), 13 942 hmot budov, 507 chunků, 56 spotů (30 se minihrou, 6 budek, 12 vstupů do metra), balíček 1,7 MB. Build s
`-refetch` ~6 min. Organická síť jednosměrek bez spojek po směru jízdy rozpadla ponechané silnice
na ostrovy, kam se nedalo dojet (Národní, Spálená, Dlouhá); proto druhý krok spojek.

Pěší zóny (M3-S4): Praha 274 ploch dlažby a 496 linií sloupků (Karlův most, Staroměstské
náměstí, náplavky), Manhattan 253 a 475 (pěší náměstí jako Times Square). Balíčky 1,6 a 2,6 MB.

Tramvaje (M3-S5): Praha 3 247 hran kolejí, 174 generovaných zastávek, balíček 1,7 MB; New York
prázdný `trams.pb`.

## Tokio v číslech (M4)

Chiyoda, Chūō, sever Minata (Roppongi, Shiba) a laloky přes Kandu, Akihabaru a Ueno do Asakusy,
Ryōgoku a k Skytree (`plans/M4_TOKIO.md` T1, ~50 km²): 31 728 uzlů, 40 625 hran (14 424
ponechaných, z toho 381 spojek kvůli jednosměrkám), 84 927 hmot budov (hustá zástavba, skoro
3× Manhattan), 789 chunků, 43 spotů (7 se minihrou, 2 budky, 11 vstupů do metra, 10 fotomíst,
8 obchodů a barů), balíček 3,7 MB. Levostranný provoz (`drive_side: left`). Build s fetch ~13 min.

Jména silnic: Overture má v Tokiu `names.primary` japonsky. `city.yaml` `name_langs: [ja-Latn,
en]` bere první `names.common` v tomto pořadí a `names.primary` jen v latince, japonská jména bez
přepisu zahodí (klienti nemají písmo CJK). Jména jsou po segmentech nejednotná (`Harumi-dōri`,
`Harumi Street`), HUD je ukáže, jak jsou.

- Spoty mají pole `minigame` (id z katalogu): na tom místě se minihra hraje (9.5).
- `validate` bere při kontrole „silnice v budově“ v úvahu dvory (díry v obrysu): příjezd do dvora
  Dakoty na 72nd St není kolize.

## Moskva v číslech (M6)

Uvnitř Sadového okruhu i s okruhem + Zamoskvorečje, Gorkého park, Komsomolské náměstí a předmostí
u Kutuzovského (`plans/M6_MOSKVA.md` X1; sever oříznutý na 55,777° kvůli dvorním rampám u
Novoslobodské): 28 296 uzlů, 31 834 hran, 15 079 hmot budov, 520 chunků, 48 spotů (13 s minihrou,
2 budky, 12 vstupů do metra, 8 fotomíst, 8 obchodů a barů), 387 hran tramvají a 34 zastávek,
balíček 3,8 MB (`pack-moscow-1cabcee6fcf1`). Build s fetch ~12 min.

Terén z AWS Terrain Tiles (z0 = 122 m, převýšení 2,0, 0 schodů): Moskva je mírná, nejprudší
pojmenovaná ulice je Bolšoj Nikolovorobinskij pereulok 11,5 %, pak Zemljanoj val 9,9 %. Příroda:
14 170 stromů (OSM 46 %, zbytek Poissonův výsev v parcích), řeka Moskva, Jauza, Obtokový kanál,
Patriarší a Golicynské rybníky pojmenované; 62 hran mostů, 43 z nich s koncem ve vrstvě 0.

Jména: Overture má v Moskvě `names.primary` azbukou. `name_langs: [en, ru-Latn]` bere anglické
nebo latinkou přepsané jméno; od M6 platí `name_langs` i pro vodu a zeleň (krok `nature`, dřív
jen silnice), azbuka by se v klientech nevykreslila. Plochy kanálu bez jména berou jméno
z nejbližší pojmenované čáry kanálu jako řeky (Obtokový kanál má jméno jen na ose).

- `validate`: `terrain.pipeline.road_strip.max_m` 1,2 m (dvorní obslužné rampy u Novoslobodské
  a na Taganke 1,04–1,18 m; Praha 0,87, NYC 0,42). Od Tokia 2,1 m (vlásenka ponechané spojky pod
  Tanuki-zaka v Azabu 2,01 m).
- `validate`: přistání mostu je i uzel, kde most navazuje na krátkou rampu z vrstvy 1 do 0 (výjezd
  Shuto na Sendai-dori), nejen na pozemní hranu.
- Borovická věž nemá v Overture budovu, je bod (`kind: plaza`).

## Tokio: přírodní vrstvy a terén (přestavba po M5/N1)

Balíček `5af7637300d7` vznikl před terénem a přírodou, takže neměl `lod/` (mapa v telefonu z nich
kreslí vodu a zeleň) ani mřížku terénu. Terén z AWS Terrain Tiles tu nejde: v Japonsku nesou SRTM,
povrchový model ~12 m nad ulicemi (Shōwa-dōri v Iriya 16 m místo 2 m), řeky pak ležely nad mosty.
Tokio proto bere `gsi_tiles` (DEM5A, holý terén): z0 = −1 m, převýšení 2,0, 2 schody, nejprudší
Ōsaka 16,3 % a Ushi-zaka 16,2 %. Plocha `natural=water` + `water=bay` bez jména u Harumi je moře
(`specs/nature.md`), ne jezero. Obslužná ulička nad vodou se za most nepovažuje (`flagWaterBridges`:
vlásenka pod Shuto u Nihonbashi-gawa nebyla most z břehu na břeh).

## Modely památek (M7, `specs/models.md`, 2026-11-27)

Zdroj Praha: **IPR Praha, 3D model budov** (CityGML 2.0, export CityGRID), licence **CC BY 4.0**,
atribuce „data base © IPR Praha“ (v manifestu „3D model: data base © IPR Praha (CC BY 4.0)“).
Licence: https://www.geoportalpraha.cz/en/data-and-services/open-data , popis dat:
https://geoportalpraha.cz/en/data-and-services/articles-and-projects/3d-model/3d-model-budovy-mosty .
Soubory po mapových listech 1 : 5000 jsou položky ArcGIS Online uživatele `opendatapraha`
(`BD3_Prah_<list>` typu GML); Hrad a pilot pokrývá list **Praha 7-1** (`BD3_Prah_7-1.gml`, 172 MB),
druhá dávka (H4) přidává **6-1** (Obecní dům s Prašnou bránou, 144 MB), **6-2** (Národní muzeum,
Žižkovská věž, 182 MB) a **7-2** (Tančící dům, Vyšehrad, 120 MB); třetí dávka (Hlavní nádraží
a Vítkov v 6-1, Staronová synagoga a Klementinum v 7-1) nový list nepotřebuje:

```
mkdir -p run/citypack/prague/raw/models
d=run/citypack/prague/raw/models; u=https://www.arcgis.com/sharing/rest/content/items
curl -L -o $d/BD3_Prah_7-1.gml $u/88dc83fcd48c4ac9aec3532c19395d72/data
curl -L -o $d/BD3_Prah_6-1.gml $u/78e0a97afa514482b86aa7a53b3fdb4f/data
curl -L -o $d/BD3_Prah_6-2.gml $u/fc9e5b3903d3454fb5c8d02f74179b6e/data
curl -L -o $d/BD3_Prah_7-2.gml $u/94f085ef4a524a129f6bc2bae86f8c22/data
run/bin/citypack -force models prague && run/bin/citypack pack prague && run/bin/citypack lod prague && run/bin/citypack validate prague
```

Surová data nejsou v gitu ani v CI (`run/` je ignorovaný); vydaný balíček nese hotový `models.pb`.
Souřadnice zdroje S-JTSK / Křovák East North (EPSG:5514, v souboru `srsName="unknown"`), výšky Bpv.
Převod do místních metrů: kvadratický polynom proložený PROJ (DuckDB `ST_Transform`) na mřížce 5 × 5
přes obálku listu, reziduum 1 mm. Podrobnosti a čísla v `plans/M7_PAMATKY.md`.

### Tokio – MLIT Project PLATEAU (H5, 2026-11-28)

Zdroj: **3D都市モデル（Project PLATEAU）東京都23区**, data FY2025 (spec 5.0), CityGML 2.0 + i-UR,
po městských obvodech a po **3. stupni sítě (1 km)**, jeden soubor budov na mesh
`udx/bldg/<mesh>_bldg_6697_op.gml`. Stahuje se jen potřebný mesh, ne zip celého obvodu
(0,4–2,5 GB): katalog `https://api.plateauview.mlit.go.jp/datacatalog/citygml/m:<mesh>` vrátí URL
souboru pro každý obvod, který mesh zasahuje (Taitō a Sumida mají pro týž mesh různé soubory).

**Licence:** podmínky webu PLATEAU (https://www.mlit.go.jp/plateau/site-policy/, kap. 3): obsah lze
užít podle **公共データ利用規約（第1.0版）(PDL 1.0)**, https://www.digital.go.jp/resources/open_data/public_data_license_v1.0 ;
pravidla jsou výslovně **kompatibilní s CC BY 4.0** (PDL 1.0 §1.7.3). Autorská práva k 3D modelům
měst drží jednotlivé obce (zde obvody Tokia). Povinné: uvést zdroj a u upravených dat uvést, že
jsou upravená, a nevydávat je za dílo MLIT. Mimo licenci jsou loga a symboly (LOD2 žádné nemá,
R10). Web PLATEAU upozorňuje, že užití výsledků veřejného zeměměření může omezovat zákon
o zeměměřictví (測量法, příručka https://www.mlit.go.jp/plateau/libraries/handbooks/); hra modely jen
zobrazuje jako obraz, příručku jsme nečetli (**neověřeno**). Text atribuce:

```
出典：国土交通省 PLATEAUウェブサイト（https://www.mlit.go.jp/plateau/open-data/）
「3D都市モデル（Project PLATEAU）東京都23区」（国土交通省）（https://www.geospatial.jp/ckan/dataset/plateau-tokyo23ku）を加工して作成
```

V manifestu (hra nemá písmo CJK) anglicky: „3D model: Source: MLIT Project PLATEAU
(https://www.mlit.go.jp/plateau/open-data/), processed (PDL 1.0)“.

**Soubory** (`run/citypack/tokyo/raw/models/`, jméno `<kód obvodu>_<mesh>_bldg_6697_op.gml`):

| Soubor | Památka | Velikost | sha256 |
|---|---|---|---|
| `13103_53393599` (Minato) | Tokijská věž | 110 MB | `95059a52aee0e34c…` |
| `13107_53394654` (Sumida) | Tokyo Skytree | 60 MB | `ca0d97fb6178ca0e…` |
| `13106_53394653` (Taitō) | Sensō-ji (Kaminarimon, Hōzōmon, hlavní síň, pagoda) | 143 MB | `57e8a933ccf054d5…` |
| `13101_53394611` (Chiyoda) | nádraží Tokio (Marunouchi) | 166 MB | `3448bec01ea01591…` |
| `13103_53393589` (Minato, H8) | Zōjō-ji (hlavní síň, Sangedatsumon) | 74 MB | `ee6474d1d783a883…` |
| `13102_53394601` (Chūō, H8) | Kabuki-za, hodinová věž v Ginze (Chiyoda vydává týž soubor) | 219 MB | `f2ed9a5be5bfeabe…` |
| `13106_53394662` (Taitō, H8) | Tokijské národní muzeum (Honkan) | 105 MB | `b0c2850ea3972ca8…` |
| `13101_53394519` (Chiyoda) | Národní sněmovna – budova **v datech není**, soubor se nepoužívá (není v `files`) | 11 MB | `69d22f506861b245…` |

```
d=run/citypack/tokyo/raw/models; mkdir -p $d; a=https://assets.cms.plateau.reearth.io/assets
curl -L -o $d/13103_53393599_bldg_6697_op.gml $a/ea/d75459-6d62-4a1f-8081-317603bd5f8d/13103_minato-ku_pref_2025_citygml_1_op/udx/bldg/53393599_bldg_6697_op.gml
curl -L -o $d/13107_53394654_bldg_6697_op.gml $a/af/d16ede-837d-458a-af51-16771bbb96d8/13107_sumida-ku_pref_2025_citygml_1_op/udx/bldg/53394654_bldg_6697_op.gml
curl -L -o $d/13106_53394653_bldg_6697_op.gml $a/80/45b2b1-5a88-40ab-9877-70b540b8707e/13106_taito-ku_city_2025_citygml_1_op/udx/bldg/53394653_bldg_6697_op.gml
curl -L -o $d/13101_53394611_bldg_6697_op.gml $a/5d/dc07c5-ace7-465a-9c99-53f6d78f6164/13101_chiyoda-ku_pref_2025_citygml_1_op/udx/bldg/53394611_bldg_6697_op.gml
curl -L -o $d/13103_53393589_bldg_6697_op.gml $a/ea/d75459-6d62-4a1f-8081-317603bd5f8d/13103_minato-ku_pref_2025_citygml_1_op/udx/bldg/53393589_bldg_6697_op.gml
curl -L -o $d/13102_53394601_bldg_6697_op.gml $a/93/1f058b-e06b-445c-ae62-2e02cdf72849/13102_chuo-ku_pref_2025_citygml_1_op/udx/bldg/53394601_bldg_6697_op.gml
curl -L -o $d/13106_53394662_bldg_6697_op.gml $a/80/45b2b1-5a88-40ab-9877-70b540b8707e/13106_taito-ku_city_2025_citygml_1_op/udx/bldg/53394662_bldg_6697_op.gml
run/bin/citypack -force models tokyo && run/bin/citypack pack tokyo && run/bin/citypack lod tokyo && run/bin/citypack validate tokyo
```

**Souřadnice:** EPSG:6697 = JGD2011 zeměpisná šířka, délka (v tomto pořadí) a výška T.P. (střední
hladina Tokijského zálivu). JGD2011 se od WGS84 liší o centimetry (obojí ITRF), proto se vrcholy
promítají přímo projekcí balíčku jako Overture (`models.go`, v5 `latLon`), bez PROJ. Výšky T.P.
se používají jen relativně (pata = medián terén − země zdroje), datum nevadí. Kontrola polohy:
střešní plán proti vlastním půdorysům Overture, posun 0–0,7 m (Skytree 3 m, Overture kryje jen
čtvrtinu komplexu), viz `plans/M7_PAMATKY.md`.

**Formát PLATEAU:** budovy mají LOD0 (půdorys), LOD1 (hranol), LOD2 (`bldg:boundedBy` s plochami)
a několik i LOD3/LOD4; čtečka (v5) bere jen LOD2. Instalace (`lod2Geometry`) nemají plochy
`Roof/Wall/Ground` a vypadnou. Podhledy střech a bran (`OuterCeilingSurface`) se čtou jako střecha.

### New York – NYC OTI 3-D Building Model (H5, 2026-11-28)

Zdroj: **NYC Office of Technology and Innovation (OTI, dřív DoITT), „3-D Building Model“**, NYC
Open Data `tnru-abg2` (https://data.cityofnewyork.us/d/tnru-abg2), zveřejněno 2016-04-18,
letecké snímkování 2014, CityGML **1.0** LOD2 (Ground/Wall/RoofSurface pod `lod2MultiSurface`),
jedna budova na BIN (atributy `BIN`, `DOITT_ID`, `SOURCE_ID`), bez `BuildingPart` a bez textur.
Ke stažení tři zipy na `s-media.nyc.gov/agencies/oti/` (CityGML 916 MB, multipatch 257 MB, DGN);
uvnitř 20 dodacích oblastí `DA<n>_3D_Buildings_Merged.gml` a jejich obálky `DeliveryArea.shp`.

**Licence:** NYC Open Data jsou podle NYC Administrative Code **§ 23-502(d)** dostupná „without any
registration requirement, license requirement or restrictions on their use“; město smí od
přeposílatele (i aplikace) žádat uvedení **zdroje, verze a popisu úprav** – proto je má řádek
v manifestu i `NOTICE`. FAQ NYC Open Data: „There are no restrictions on the use of Open Data.“
Odpovědnost za data město odmítá (§ 23-504). Dataset sám licenci neuvádí (`license: null`),
dodatečné podmínky agentury (OTI) jsme nenašli. Loga a jména města (NYC je ochranná známka)
hra nepoužívá (R10). **Lze.**

V manifestu: „3D model: NYC 3-D Building Massing Model, NYC OTI (NYC Open Data tnru-abg2, 2014
survey, published 2016-04-18), simplified and recoloured“.

**Soubory** (`run/citypack/nyc/raw/models/`): stahuje se jen potřebná oblast, ne celý zip. Zip
podporuje HTTP range; centrální adresář je na konci (28 položek), položka se stáhne podle offsetu
a rozbalí (deflate). Všech sedm památek první dávky leží v **DA12** (Manhattan zhruba pod 59. ulicí
a dolní Manhattan; 44 MB komprimovaně, `DA12_3D_Buildings_Merged.gml` 614 061 971 B):

```
d=run/citypack/nyc/raw/models; mkdir -p $d; u=https://s-media.nyc.gov/agencies/oti/DA_WISE_GML.zip
# DA12: lokální hlavička na offsetu 86275704, komprimovaně 43973699 B (z centrálního adresáře)
python3 - "$u" 86275704 43973699 $d/DA12_3D_Buildings_Merged.gml <<'PY'
import sys,struct,zlib,subprocess
u,off,cs,out=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),sys.argv[4]
h=subprocess.run(['curl','-s','-r',f'{off}-{off+29}',u],capture_output=True).stdout
s=off+30+sum(struct.unpack('<HH',h[26:30]))
p=subprocess.Popen(['curl','-s','-r',f'{s}-{s+cs-1}',u],stdout=subprocess.PIPE); d=zlib.decompressobj(-15)
with open(out,'wb') as f:
    for c in iter(lambda:p.stdout.read(1<<20),b''): f.write(d.decompress(c))
    f.write(d.flush())
PY
run/bin/citypack -force models nyc && run/bin/citypack pack nyc && run/bin/citypack lod nyc && run/bin/citypack validate nyc
```

**Souřadnice:** NAD83 / New York Long Island **ftUS** (EPSG:2263, `srsName="EPSG:2263"` v souboru),
výšky NAVD88 v **amerických stopách**. x, y převádí PROJ přes EPSG:4326 do projekce balíčku
(polynom na mřížce 5 × 5 přes obálku DA12, 7 × 8 km, reziduum 1 mm); z se násobí 1200/3937
(`nyc_3d` v `models.go`, v6). Bez převodu výšek by věže byly 3,28× vyšší (ESB ~1 450 m). Datum
NAVD88 nevadí, výška se bere jen relativně (pata = medián terén − země zdroje). Pražskou chybu
117 m (PROJ bez datumu) převod přes EPSG:4326 nemá: poloha 0–1,4 m proti Overture (One WTC 3 m).

**Co v datech je a není:** budovy ano (anténa ESB, špice One WTC a Chrysleru, věže sv. Patrika),
mosty ne (Brooklyn Bridge v DA19 chybí, jen dva nízké objekty u brooklynského pilíře), socha
Svobody ano (DA19, BIN 1000002, podstavec s hvězdicí Fort Wood), ale leží mimo oblast balíčku.
Snímkování 2014: novější stavby chybí a staveniště jsou ve stavu 2014 (u One WTC 10m objekt pod
týmž BIN, `drop`).

### Moskva – ruční modely (H6, 2026-11-28)

**Zdroj:** otevřený úřední 3D model Moskvy **není**. Portál data.mos.ru 3D modely budov nevydává
(jen registry a seznamy pod CC BY 4.0); městský „digitální dvojník“ a 3D modely AGR pro stavebníky
(portál „StroimProsto“) otevřená data nejsou. Jediný otevřený 3D zdroj jsou **části budov OSM**
(`building:part`, `roof:shape`, `min_height`, `roof:colour`), které Overture přebírá do vrstvy
`building_part` (ODbL 1.0): v okolí Rudého náměstí 687 částí, tvary `onion`, `dome`, `pyramidal`,
`hipped`, `gabled`. Kvalita kolísá: chrám Vasila Blaženého je v OSM složený z desítek 0,5m disků
na kupoli (231 částí, jako model by přetekl rozpočet), Kreml má věže z několika pater, GUM a
Historické muzeum hrubé bloky. Plán (kap. 4.1, H6, K7) proto platí: Overture části + ruční popis,
nejvýš šest památek ručně.

**ODbL:** balíčky jsou už teď odvozená databáze pod ODbL (`NOTICE`), protože budovy, silnice a
voda jdou z Overture/OSM. Ruční modely z části budov přebírají půdorysy (`from`) a změřené polohy
a výšky; jsou tedy součást téže odvozené databáze a šíří se pod ODbL s atribucí „© OpenStreetMap
contributors“ (řádek v manifestu). Share-alike se týká databáze (balíčku), ne kódu ani her
vykreslených z ní (Produced Work, stačí atribuce). V gitu (`models.yaml`) jsou jen id objektů
Overture a pár desítek změřených čísel (nepodstatný výňatek); prstence se čtou při buildu ze
surových vrstev v `run/citypack/moscow/raw/` a v gitu nejsou.

V manifestu: „3D model: hand-built shapes after public dimensions; footprints © OpenStreetMap
contributors (ODbL) via Overture Maps“.

**Build:** žádné stažení navíc (`raw/building.parquet`, `raw/building_part.parquet` z kroku
`fetch`): `run/bin/citypack -force models moscow && run/bin/citypack pack moscow && run/bin/citypack lod moscow && run/bin/citypack validate moscow`.
Neznámé id v `from` je chyba kroku (Overture id se mezi vydáními mohou změnit: při novém
`overture_release` zkontrolovat).
`pack` přepíše `manifest.pb` bez `lods` a staré dlaždice `lod/` nechá na disku, proto po něm vždy
`lod`. Balíček `pack-moscow-2447e29ddc84` takhle vyšel bez `lods` (klienti pak nemají vodu na mapě
ani vzdálený prstenec); od té doby `validate` porovná `lod/*.pb` s `manifest.lods`. Opraveno celým
buildem `pack-moscow-b843c3f733af` (43 dlaždic lod; navíc z pozdějších oprav pipeline 2 trasy
trajektů a 7 hran mostů z rozdělených nájezdů u břehu, 28 303 uzlů, 31 841 hran).

## Istanbul v číslech (M9)

Historický poloostrov, Galata, Beyoğlu bez Kasımpaşy, Beşiktaş, Ortaköy, Bosporský most s nájezdy
a asijský břeh od Beylerbeyi přes Üsküdar a Harem do Kadıköy (`plans/M9_ISTANBUL.md` X1):
12 245 uzlů, 15 872 hran (5 818 ponechaných + 3 mostovky z rozdělených nájezdů), 32 175 hmot
budov, 952 chunků, 58 spotů, 159 hran tramvají (T1, nostalgická na İstiklalu) a 28 zastávek,
25 190 stromů (OSM 4 %, zbytek Poissonův výsev), 54 tras trajektů, balíček 7,4 MB (chunky 4,4 MB). Build s fetch ~10 min.

- **Moře:** Bospor, Zlatý roh a Marmara jsou v Overture jen popisky (`physical`), plocha vody
  chybí a chráněné území „Marmara Denizi ve Adalar Özel Çevre Koruma Bölgesi“ (`land_use`
  `protected`) ji kreslilo jako park. `city.yaml` `sea_from_land: true` bere moře jako oblast minus
  pobřežní pevninu `base/land` (krok `nature` i `ground`); kusy moře dostanou jméno nejbližšího
  popisku (İstanbul Boğazı, Haliç, Marmara Denizi).
- **Jména:** `name_langs: [tr, en]` (turecky latinkou; jména arabským písmem padají).
- **Terén:** AWS Terrain Tiles (z0 = 0 m, převýšení 2,0, 1 schod), strmé uličky Beyoğlu,
  Kuzguncuku a Üsküdaru (nejprudší 16,5 % skutečného sklonu: Kumbaracı Yokuşu, Asmalı Mescit) po
  převýšení narážejí na `max_grade`, proto má Istanbul v `city.yaml` vlastní tolerance
  `validate_terrain` (jen pro sebe, `tuning.yaml` drží přísné výchozí): okraj silnice mimo
  terén 1,6 % (`road_gap_share` 0,02), pás vozovky 1,8 %, nejhůř 5,05 m na Bedrettin Sokağı
  (`road_strip_share` 0,02, `road_strip_max_m` 6), terén nad silnicí 0,9 % (`trench_share`
  0,01; nábřeží v Haremu pod selimiyeským srázem). Hodnota pod výchozí se nepoužije.
- **Mosty:** Bosporský most (O-1, `deck_height_m` 64; `deck_name` = jméno hrany v Overture, „15 Temmuz Şehitler Köprüsü“, když se liší od jména památky), Galatský, Atatürkův; 73 hran na konstrukci.
  Bosporský most po rozdělení u asijského břehu: nájezd 336 m, mostovka 2,1 km; nad úžinou 90 → 128
  herních m (HUD 45 → 64 m), výš od asijského portálu nedovolí `bridge.max_grade` 0,07.
- **Chráněné území** „Marmara Denizi ve Adalar Özel Çevre Koruma Bölgesi“ (`land_use` `protected`,
  1,2 mil. ha, převážně moře) už není zeleň: chráněné území z víc než poloviny ve vodě je mořská
  zóna (`specs/nature.md` v2). Pruh u Haydarpaşa a Yenikapı je holá zem.
- **Trajekty:** 54 tras v `ferries.pb` (linky Şehir Hatları, Turyol, Dentur aj. jen jako čáry,
  bez jmen dopravců v klientech).
- **buildings:** uzavření štěrbin (FL0) dávalo u jedné hmoty neplatný polygon (TopologyException
  v rozdílu); neplatné uzavření se opraví `ST_MakeValid`, platná zůstávají beze změny.
- Velký bazar nemá v Overture budovu, je bod (`kind: plaza`).

## Rio de Janeiro v číslech (M10)

Centro s Praça Mauá a Sambódromem, Lapa, Santa Teresa, Glória, Catete, Flamengo s Aterrem,
Laranjeiras, Cosme Velho, silnice Paineiras – Corcovado, Botafogo, Urca s Praia Vermelha, Leme,
Copacabana, Arpoador, Ipanema, Lagoa, Jardim Botânico a Humaitá (`plans/M10_RIO.md` X1):
9 866 uzlů, 11 871 hran (4 760 ponechaných, z toho 163 spojek kvůli jednosměrkám), 40 722 hmot
budov (výchozí výška 9 m, X4), 918 chunků, 52 spotů (vč. místních miniher futevôlei na Copacabaně u Posto 4, botão ve fiktivní
kavárně v Botafogu a pipa na Aterru), 6 ručních 3D modelů památek, silueta sochy a lanovka (`models.yaml`), 374 hran tramvají (bondinho Santa Teresy přes
Lapské oblouky, X11) a 29 zastávek, 93 093 stromů (OSM 6 %, zbytek Poissonův výsev v lese Tijuky
na svazích Corcovada), 7 tras trajektů, balíček 8,8 MB, archiv 6,9 MB (chunky 7,3 MB, hlavně les; verze `7b108ca15de0`: terrain v6, socha Krista jako vzdálená silueta nad masivem Corcovada, masiv Cukrové homole a lanovka na Cukrovou homoli, `models.md` v10; kusy rozdělené smyčky dědí `micro_only` uličky). Build s fetch
~10 min.

- **Moře:** záliv Guanabara a Atlantik jsou v Overture jen popisky (`physical`) nebo vůbec (popisek
  Atlantiku leží daleko na moři mimo stažená data): `sea_from_land: true` jako Istanbul a nové
  `city.yaml` `water_labels` (body se jménem „Oceano Atlântico“ před plážemi, `specs/nature.md`).
  Laguna Rodrigo de Freitas je jezero (`water_class_by_name`) s hladinou 0,5 m (`water_level_m`;
  odhad z břehů povrchového modelu dával 15 m).
- **Jména:** `name_langs: [pt]` (s `en` braly vodní plochy anglická jména z `names.common`).
- **Silnice do kopců** (bod 11): Ladeira de Santa Teresa, Rua Dias de Barros, Rua Almirante
  Alexandrino, Rua Cosme Velho, Rua Professor Mauriti Santos, Ladeira do Ascurra, Ladeira dos
  Guararapes, Estrada das Paineiras, Estrada do Corcovado a Estrada Mirante Dona Marta jsou
  v Overture `residential`/`unclassified`, ponechané jménem (`road_keep_names`). Corcovado končí
  na otočce u horní stanice (`corcovado_summit`), Cukrová homole je dolní stanice lanovky (X9).
- **Terén:** AWS Terrain Tiles (z0 = 0 m, převýšení 2,0, 0 schodů). `grade_clamp` na Riu
  potřeboval ~35 000 průchodů (dřív strop 500 × 3: 179 hran schodů u portálů tunelů Rebouças
  a Santa Bárbara, Rua Humaitá, Cosme Velho); `terrain.pipeline.grade_passes` je 20 000, clamp
  končí, jakmile drží, ostatní města se nemění. `conform` fit vynechá buňku, kde vzorky téže hrany
  chtějí výšky dál od sebe než půl kroku mřížky (otočka na vrcholu Corcovada, vlásenky: dřív
  87 m chyba). Nejprudší pojmenované ulice 16,5–16,6 % skutečného sklonu (strop `max_grade.alley`
  0,33 / 2,0): Avenida Pavão, Ladeira Cerro-Corá, Estrada das Paineiras, Ladeira de Santa Teresa.
- **Tolerance validate** (`city.yaml` `validate_terrain`, jen pro Rio): okraj silnice mimo terén
  3,7 % (`road_gap_share` 0,04), pás vozovky 2,8 % (`road_strip_share` 0,03), nejhůř 27 m
  mezi dvěma vlásenkami Estrada do Corcovado (`road_strip_max_m` 27,5; vlásenky ~10 m od sebe
  a 7 m skutečné výšky nad sebou jedna mřížka 8 m neunese, auto tam jede po profilu silnice),
  terén nad silnicí vedle ní 1,8 % (`trench_share` 0,02). Uličky favel na svazích (Santa Marta,
  Pavão-Pavãozinho, Tavares Bastos) mají skutečně 20–30 %.
- **Kopce v autě:** `web/test/rioHills.test.ts` a `docs/rio-hills.md` (trasy Santa Teresa,
  Corcovado, Dona Marta).

## Hongkong v číslech (M11)

Severní břeh ostrova od Sheung Wan (Hollywood Road, Western Market) přes Central, Admiralty a Wan Chai
po Causeway Bay a Victoria Park, Mid-Levels a Peak Road / Stubbs Road na Victoria Peak, přístav
s Cross-Harbour Tunnel a Hung Homem, v Kowloonu Tsim Sha Tsui, Jordan, Yau Ma Tei a Mong Kok po
Prince Edward (`plans/M11_HONGKONG.md` X1): 10 044 uzlů, 12 102 hran (5 806 ponechaných),
11 417 hmot budov, 505 chunků, 55 spotů, 344 hran tramvají (ostrovní patrová linka) a 36 zastávek,
47 431 stromů (OSM 1 125, zbytek Poissonův výsev na zalesněných svazích), 30 tras trajektů,
balíček 4,1 MB (archiv 3,0 MB, chunky 2,7 MB), daleko pod cílem 12 MB (X11). Build s fetch ~6 min.

- **Jména:** `name_langs: [en]` (X6); čínská jména padají, klienti nemají CJK písmo (jako Tokio).
- **Výšky budov:** Overture, `default_height_m` 30 (hustá vysoká zástavba); věže přes 300 m
  (Triangle Tower 367 m, Central Plaza 374 m) se kreslí jako ostatní budovy (X11).
- **Moře:** Victoria Harbour je v Overture jen popisek jako Bospor, proto `sea_from_land: true` a
  `water_class_by_name` Victoria Harbour → `sea`.
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), terén 0–524 m. Převýšení **1,0**
  (`city.yaml` `terrain_exaggeration`, nové pole; výchozí 2,0 z `tuning.yaml`): s převýšením 2 by
  Peak měl 1 100 m a silnice v Mid-Levels (skutečně 15–20 %) by narážely na `max_grade` a vzdálily
  se terénu až o 200 m. Klienti čtou převýšení z manifestu, beze změny.
- **Tolerance `validate_terrain`** (jen Hongkong): Magazine Gap, Stubbs, Peak, Kennedy a Robinson
  Road se vinou po svazích 30–40° ve vracečkách, které jedna mřížka 8 m neunese: okraj silnice mimo
  terén 1,8 % (`road_gap_share` 0,02), pás vozovky 1,3 % (`road_strip_share` 0,015), terén nad
  silnicí 0,8 % (`trench_share` 0,01). Pás vozovky nejvýš 11,4 m od terénu (`road_strip_max_m` 12)
  tam, kde se o buňku dělí dvě ramena vracečky. Dřívějších 76 m u vracečky Magazine Gap Road nad
  Kennedy Road byl zastaralý krok terénu v balíčku e9b825d3ac7f; balíček ad56d8962afe je postavený
  s `-force` a dorovnání mřížky nechá uzel sdílený rameny vracečky být (terrain v6).
- **Terrain v6** (balíček ad56d8962afe): parkovací rampa v Hung Homu (#11542) a smyčka pod Peakem
  byly jedna hrana křížící sama sebe, rozdělené na tři; terén pod mostovkami mimo pozemní silnice
  je aspoň `deck_gap_m` pod nimi (validate: terén pod mostovkami 0 vzorků nad mostovkou).
  Zůstávají dva uzly estakád ve vrstvě 0, kde povrchový model zvedá silnici vedle mostovky o
  15–40 m (Wan Chai Interchange západním směrem, pata nájezdu Cotton Tree Drive u Garden Road):
  `web/test/bridges.test.ts` KNOWN.
- **Nízké mostovky:** Overture vede Rumsey Street Flyover a sjezdy u Robinson Road a Connaught
  Road West ve stejné vrstvě jako silnici pod nimi; 86 vzorků mostovky je méně než 2 m nad silnicí.
  Nové pole `validate_terrain.low_deck_samples` (90) je povolí jen pro Hongkong.
- **Cross-Harbour Tunnel** (X10): trunk s `is_tunnel` a úrovní −2, ponechaný; do Kowloonu se
  autem dojede (validate: všechny spoty dosažitelné ze startu na Connaught Road Central).
  Aberdeen Tunnel končí na hranici oblasti a jako slepý tunel vypadne.
- **Trajekty:** 30 tras v `ferries.pb` (linky přes přístav i k ostrovům, jen jako čáry, bez jmen
  dopravců v klientech); přístaviště Central, Wan Chai a Tsim Sha Tsui jsou spoty `kind: ferry`.

## Havana v číslech (M13)

Habana Vieja, Centro Habana, celý Malecón, Vedado po Plaza de la Revolución a ústí řeky Almendares
(Torreón de La Chorrera), přes vjezd do zálivu El Morro, La Cabaña a Casablanca
(`plans/M13_HAVANA.md` X1): 4 889 uzlů, 7 161 hran (2 878 ponechaných), 19 398 hmot budov,
432 chunků, 40 spotů, žádné tramvaje, 7 770 stromů (OSM 1 164, zbytek Poissonův výsev),
2 trasy lodiček (Casablanca, Regla), balíček 3,4 MB (archiv 2,5 MB, chunky 2,8 MB), daleko pod cílem
12 MB (X11). Build bez fetch ~20 s; fetch ~23 min (souběžně s dalšími čtyřmi městy).

- **Jména:** `name_langs: [es]` (X6); Overture vede Malecón jako „Malecón (Avenida de Antonio Maceo)“.
- **Výšky budov:** Overture, `default_height_m` 10 (nízká koloniální zástavba); 15 hero budov
  spárovaných s hmotou. Tři pevnosti (Real Fuerza, La Punta, Torreón de La Chorrera) a Hotel
  Nacional, nádraží a Bacardího věž musely na těžiště budovy z Overture (body z paměti padaly
  vedle; na původním bodu Muzea výtvarných umění stála jiná budova).
- **Moře:** oceánský polygon Overture oblast mine a Bahía de La Habana je jen popisek
  (`physical`), proto `sea_from_land: true`; `water_labels` pojmenují Estrecho de Florida u
  Malecónu a záliv, `water_class_by_name` obojí → `sea` (145 kusů moře).
- **Staré město:** ulice Habana Vieja jsou v Overture `residential` nebo `pedestrian`, spoty u Plaza
  Vieja a Obispa byly přes 250 m od ponechané silnice; `road_keep_names` Cuba, O'Reilly, Compostela,
  Muralla, Lamparilla (Obispo zůstává pěší).
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), terén −3…104 m; převýšení výchozí
  2,0. Nejstrmější Carretera de la Cabaña 12,2 %; validate projde bez `validate_terrain`
  (okraj silnice mimo terén 91 vzorků z 56 595, nejhůř 4,4 m Estrada Palma v Casablance).
- **Túnel de la Bahía de La Habana:** motorway s `is_tunnel`, ponechaný; El Morro, La Cabaña a
  Casablanca jsou dosažitelné autem ze startu na Malecónu (validate). Tunely Malecónu a Avenidy 31
  pod Almendares končí na hranici oblasti.
- **Metro:** Havana nemá metro, spoty `kind: subway` nejsou (tlačítko Metro se neukáže,
  `specs/travel.md`); rychlý přesun je taxi a lodička Muelle Luz – Casablanca (`kind: ferry`).

## Paříž v číslech (M14)

Trocadéro a Champ de Mars s Eiffelovou věží, Étoile a Champs-Élysées, Concorde, Tuileries a Louvre,
Île de la Cité a Île Saint-Louis, Marais po Bastilu, Latinská čtvrť, Saint-Germain a Lucemburská
zahrada, Invalidovna, Opéra, Pigalle a Montmartre (`plans/M14_PARIZ.md` X1, ~25 km²): 13 381 uzlů,
15 455 hran (5 290 ponechaných, z toho 22 spojek a 274 spojek kvůli jednosměrkám), 10 632 hmot
budov, 419 chunků, 50 spotů, žádné tramvaje (v oblasti nejsou), 26 047 stromů (OSM 24 653, Poissonův
výsev 1 676), 3 trasy lodí po Seině (jen kulisa, žádná přístaviště), balíček 3,8 MB (chunky 2,9 MB,
LOD 0,3 MB), daleko pod cílem 12 MB (X10). Build s fetch ~23 min (stahování souběžně s dalšími
městy), `-force` bez stahování ~35 s.

- **Jména:** `name_langs: [fr]` (X6), diakritika (é, è, ç, œ) se systémovými písmy.
- **Silnice:** Champs-Élysées je v Overture `primary`; Montmartre (Rue Lepic, Rue Lamarck, Rue
  Norvins, Rue des Abbesses) a ostrovy (Rue Saint-Louis en l'Île) jsou `residential`
  / `living_street`, ponechané přes `road_keep_names`. Rue de Rivoli je od 2024 skoro celá
  `residential` (auta omezená), zůstává uličkou.
- **Výšky budov:** Overture, `default_height_m` 20 (haussmannovské bloky); 17 z 17 budovových hero
  památek našlo budovu, 8 památek jsou náměstí, mosty a zahrady (`kind: plaza`). Kotvy velkých
  zahrad (Tuileries, Lucemburská zahrada) a Eiffelovky posunuté k okraji, ať jsou do
  `discover_radius_m` od silnice.
- **Terén:** AWS Terrain Tiles z15 (120 dlaždic), DEM 22–132 m (Seina ~27 m, Montmartre 130 m),
  převýšení 2 z `tuning.yaml`. Nejprudší úseky ve `steepest.json` jsou ze strmých ulic Passy pod
  Trocadérem (Rue Beethoven 13 %) a Montmartru (Rue Caulaincourt 10 %); Place Saint-Michel
  a Rue Dauphine (~10 %) jsou artefakt povrchového modelu u nábřeží (skutečně rovné).
- **Mosty:** 80 hran na mostovkách, 14 nájezdů rozdělených u břehu. Pont Marie pokračuje rovně do
  Rue des Deux Ponts přes 7 m kus bez příznaku mostu, takže jeden vzorek mostovky u přistání se
  počítá „nad“ ulicí, do které vede (0,2 m): `validate_terrain: {low_deck_samples: 1}` jen pro
  Paříž. Quai de l'Archevêché (jižně od Notre-Dame) leží v Overture kus nad vodou Seiny a terén ho
  bere jako nevyznačený most (46 m nad vodou). 150 vzorků pod plnou světlostí (jen varování).
- **Voda:** Seina (`La Seine`, ramena `Bras de la Monnaie` a `Bras Marie`) jako řeka, Bassin de
  l'Arsenal jako kanál; žádné `water_class_by_name` ani `sea_from_land` nebylo potřeba.

## Londýn v číslech (M15)

Westminster a Whitehall, St James's a Buckinghamský palác, Mayfair a východní Hyde Park s Hyde
Park Corner a Marble Arch, Soho, Covent Garden, Bloomsbury, Holborn, City po Tower a Tower Bridge
se St Katharine Docks, jižní břeh od Lambethu přes Waterloo a Southwark po Bermondsey
(`plans/M15_LONDYN.md` X1, asi 26 km²): 17 078 uzlů, 19 304 hran (6 337 ponechaných),
15 939 hmot budov, 442 chunků, 55 spotů, žádné tramvaje, 21 223 stromů (OSM 14 074, Poissonův
výsev 7 149), 21 tras lodí po Temži, balíček 3,8 MB (chunky 2,8 MB, LOD 36 dlaždic 327 kB), daleko
pod cílem 12 MB (X10). Build ~25 min, z toho stahování Overture ~24 min (pět měst souběžně);
kroky bez fetch ~25 s.

- **Jízda a jednotky:** `drive_side: left` jako Tokio a Hongkong, `units: imperial` (mph) jako
  New York.
- **Jména:** `name_langs: [en]`; `road_keep_names` drží ulice, které Overture vede jako
  residential nebo unclassified (The Mall, Birdcage Walk, Constitution Hill, Old Compton Street,
  Cornhill, Southwark Street, Tooley Street, …).
- **Výšky budov:** Overture, `default_height_m` 15; landmark matcher spároval všech 18 budov.
  Tower Bridge má v Overture dvě věže jako samostatné budovy nad řekou, bod památky proto leží
  na severní věži (bod uprostřed mostu nad vozovkou budovu nenašel).
- **Voda:** Temže je v Overture řeka (`WATER_RIVER` 65 kusů), bez `water_class_by_name`
  a `sea_from_land`; validate: terén ve vodě 0 vzorků nad hladinou.
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), DEM −8,2–43,0 m, terén po
  převýšení 2 z `tuning.yaml` −4,4–71,2 m; nejstrmější King William Street 6,8 %. Bez tolerancí
  `validate_terrain`: okraj silnice mimo terén 32 z 81 547 vzorků, pás vozovky 4 vzorky
  (nejvýš 0,18 m: Park Lane, City Road, Waterloo Place).
- **Mosty:** Lambeth, Westminster, Waterloo, Blackfriars, Southwark, London Bridge a Tower
  Bridge jako mostovky (82 hran); u Blackfriars, Waterloo, Lambeth a London Bridge se nájezd
  dělí na hraně břehu. 59 vzorků mostovek je pod plnou podjezdnou výškou (jen varování).
- **Lodě po Temži:** 21 tras v `ferries.pb`; přístaviště Westminster, Embankment, Bankside
  a London Bridge City jsou spoty `kind: ferry` (bez jména dopravce). Tower Pier vypadl: leží
  ~300 m od ponechané silnice za hradbami Toweru.

## Berlín v číslech (M16)

Mitte (Unter den Linden, Muzejní ostrov, Alexanderplatz, Hackescher Markt, Spandauer Vorstadt),
Tiergarten s Braniborskou bránou, Reichstagem a Siegessäule, Potsdamer Platz a Kulturforum,
Gedenkstätte Berliner Mauer na Bernauer Straße, jih Prenzlauer Bergu, sever Kreuzbergu (Checkpoint
Charlie, Oranienstraße) a Friedrichshain podél Sprévy s East Side Gallery a Oberbaumbrücke
(`plans/M16_BERLIN.md` X1, asi 26 km²): 12 043 uzlů, 13 182 hran (4 621 ponechaných, po rozdělení
nájezdů mostů), 10 207 hmot budov (8 duplicit vypadlo), 443 chunků, 50 spotů,
1 136 hran tramvají a 69 zastávek (východní síť), 31 023 stromů (OSM 20 184, Poissonův výsev
10 839), žádné trajekty, 13 z 13 památek-budov přichycených k půdorysu. Balíček 3,4 MB (archiv
2,6 MB, chunky 2,6 MB, LOD 38 dlaždic 369 kB), daleko pod cílem 12 MB (X11). Build s fetch ~21 min
(stahování souběžně s dalšími čtyřmi městy), `-force` bez stahování ~30 s.

- **Jména:** `name_langs: [de]` (X6); ä, ö, ü a ß vykreslí systémová písma.
- **Výšky budov:** Overture, `default_height_m` 20 (berlínská římsa kolem 22 m); Fernsehturm 368 m
  se kreslí jako ostatní budovy.
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), DEM 23,6–83,3 m, z0 28 m;
  rovina údolí Sprévy, jen Prenzlauer Berg mírně stoupá. Výchozí tolerance `validate_terrain`
  stačí, žádná výjimka.
- **Voda:** Spréva je řeka ve dvou úrovních podle odhadu z břehů (pod Mühlendammem ~30 m n. m.,
  nad ním ~32 m), Spreekanal, Landwehrkanal a Flutgraben jsou kanály (60 kusů řeky, 36 kanálu,
  62 jezer a rybníků, 45 malých). Odhad z břehů povrchového modelu dal Landwehrkanalu 35,7 m, nad
  mostovku Köthener Brücke (validate: 2 vzorky mostu méně než 2 m nad vodou); `water_level_m`
  Landwehrkanal 32,3 m (skutečná hladina horní Sprévy) to spraví. Zůstává 24 vzorků mostů pod
  plnou světlostí (jen varování, nízké berlínské mosty).
- **Start:** Unter den Linden u Braniborské brány a Pariser Platz jsou v Overture `residential`
  jen pro dopravní obsluhu; ponechaná primární silnice začíná u Wilhelmstraße. Start je na jižním
  (východním směrem) jízdním pásu za Wilhelmstraße, směr Muzejní ostrov.
- **Prenzlauer Berg:** Kollwitzplatz leží 300 m uvnitř rezidenčních ulic; `road_keep_names`
  Wörther Straße, Kollwitzstraße a Knaackstraße ho napojí na Prenzlauer Allee.
- **Mosty:** nájezdy rozdělené u břehu (Moltkebrücke, Köthener Brücke, Paulstraße,
  Konrad-Adenauer-Straße, Tucholskystraße); 66 hran mostovek, terén pod mostovkami 0 vzorků nad.

## Řím v číslech (M17)

Centro Storico (Pantheon, Piazza Navona, Campo de' Fiori, Trevi, Piazza di Spagna, Piazza del
Popolo), Fóra a Koloseum, Palatino a Circo Massimo, Aventino, Testaccio po Piramide, Caracalla,
Trastevere a Gianicolo, Borgo a Prati po Castel Sant'Angelo, Monti, Esquilino a Termini a jižní
část Villa Borghese, ~25 km² (`plans/M17_RIM.md` X1): 11 664 uzlů, 14 049 hran (5 153
ponechaných), 9 405 hmot budov, 423 chunků, 49 spotů, 411 hran tramvají a 20 zastávek, 21 244
stromů (OSM 4 817, zbytek Poissonův výsev), 1 trasa lodí, balíček 4,0 MB (archiv 3,1 MB, chunky
3,0 MB, LOD 33 dlaždic 378 kB), daleko pod cílem 12 MB. Fetch ~21 min (pět měst souběžně),
build bez fetch ~35 s.

- **Jména:** `name_langs: [it]` (X6); titulky pohlednic italsky v obou jazycích.
- **Výšky budov:** Overture, `default_height_m` 16 (pěti- a šestipatrové paláce); všech 12 hero
  památek s výškou má budovu (Koloseum, Pantheon, Castel Sant'Angelo, Vittoriano, Piramide…),
  zbylých 13 jsou náměstí a parky (`kind: plaza`).
- **Start:** Via dei Fori Imperiali je v Overture `service` se zákazem motorových vozidel (jen
  bus, taxi a zásobování), proto start na jednosměrné Via di San Gregorio od Circo Massimo směr
  Konstantinův oblouk a Koloseum (X2). Via Labicana je jednosměrka od Kolosea.
- **Ponechané podle jména:** Via del Corso (v Overture `unclassified`/`living_street`, ZTL),
  Via del Babuino, Via di Ripetta, Via Giulia, Via della Conciliazione, Via di Santa Sabina.
  Centrum kolem Pantheonu a Piazza Navona nemá ponechanou silnici: spoty tam jsou až 257 m od ní
  (varování, dojede se uličkami).
- **Vatikán:** oblast končí na hranici u Piazza Pio XII (lon 12,459); Piazza San Pietro je
  památka `kind: plaza` na okraji, silnice za vatikánskými zdmi v balíčku nejsou.
- **Voda:** Tibera je v Overture `Tevere`, `river` (57 kusů řeky), bez `water_class_by_name`
  a `sea_from_land`; 12 jezírek, 212 malých vod (kašny).
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), terén 6,8–143,5 m, převýšení 2
  z `tuning.yaml`. Sedm pahorků i Gianicolo a Monteverde jsou v terénu vidět.
- **Tolerance `validate_terrain`** (jen Řím): Viale Gabriele D'Annunzio stoupá z Piazza del Popolo
  na Pincio ve vracečkách pod Valadierovými opěrnými zdmi, jedna mřížka 8 m neunese obě ramena:
  pás vozovky nejvýš 9,5 m od terénu (`road_strip_max_m` 10); podíly zůstávají ve výchozích
  (okraj silnice mimo terén 241 z 54 764 vzorků, pás 235 z 83 101, terén nad silnicí 548
  z 261 447, nejvýš 5,5 m na Via Ambrogio Traversari v Monteverde).
- **Mosty:** 52 hran mostovek (mosty přes Tiberu), 131 vzorků pod plnou světlostí (jen varování); Overture
  nemá jako most úsek Lungotevere Arnaldo da Brescia nad vodou (82 m, `unflagged bridge`).
- **Lodě:** v `ferries.pb` jedna trasa (výletní lodě po Tibeře), jen jako kulisa; spoty
  `kind: ferry` nejsou, pravidelná osobní linka v oblasti není (X9).

## Teherán v číslech (M18)

Náměstí Azadí a pás podél Azadi Street k univerzitě, park Laleh s muzei, Valiasr a Keshavarz,
Ferdowsi a Lalehzar, historické jádro (Toopkhaneh, palác Golestán, Velký bazar, Baharestan) a pás
podél Valiasr na sever do Abbas Abadu k mostu Tabiat (`plans/M18_TEHERAN.md` X1, ~44 km²):
17 508 uzlů, 20 465 hran (7 055 ponechaných), 27 311 hmot budov, 762 chunků, 49 spotů, žádné
tramvaje ani trajekty, 13 673 stromů (OSM 1 286, zbytek Poissonův výsev v parcích), balíček
4,0 MB (adresář 6,2 MB, chunky 4,9 MB), daleko pod cílem 12 MB. Fetch Overture 18 min (pomalé
vrstvy water, land_cover a division_area při souběžných buildech), build bez fetch ~40 s.

- **Jména:** `name_langs: [en]` (X6); perská jména v arabském písmu padají (jako Istanbul).
  Latinkou má jméno 72 % délky ponechaných silnic, ale jen 23 % uliček; 1 161 různých jmen.
- **Skrytá jména (X7, rozhodnutí Ol1na 2026-12-11, upravené 2026-12-12):** jména ulic, parků
  a vody spojená s režimem, jeho postavami a politickými událostmi balíček nenese; silnice
  zůstane bez jména, nebo ukáže doložené staré jméno. `city.yaml` `name_block` je seznam
  regulárních výrazů Go (bez ohledu na velikost písmen, kdekoli ve jméně), `name_replace` seznam
  dvojic `match` (výraz musí pokrýt celé jméno) a `name`. Pořadí: první shoda `name_replace`, pak
  `name_block`, jinak skutečné jméno; totéž v kroku `roads` (`graph.pb`) i `nature` (plochy,
  popisky). `road_keep_names` pořád hledá skutečné jméno (Panzdah-e Khordad Street zůstane
  ponechaná). Chybný výraz, prázdné `match` nebo `name` a staré jméno, které by samo spadlo do
  `name_block`, jsou chyba při načtení. Ručně psaná jména (spoty, čtvrti) filtr nemění.
  - **Skryté:** tituly mučedníků a veteránů (`Shahid`, `Martyr`, `Shohada`, `Janbazan`, Neznámý
    voják; příjmení jako Shahidi zůstávají), revoluce a Islámská republika (Khomeini, Enqelab,
    Jomhuri-ye Eslami, data 15 Khordad, 17 Shahrivar, 30 Tir, 16 Azar, 12 Farvardin, operace
    Valfajr), politici, duchovní-politici a velitelé (Modarres, Navvab Safavi, Hemmat, Hakim,
    Bagheri, Soleimani, Amir-Abdollahian, Fakouri, Jahanara, Kalhor aj.), oběti atentátu na
    stranickou centrálu 1981 (Abbaspour, Azodi, Moayeri) a zahraniční politické kauzy (Palestina,
    Qods, Bobby Sands, Rachel Corrie, Sinwar, Fathi Shaghaghi, Soleiman Khater aj.).
  - **Zůstávají:** místa, básníci, vědci, panovníci a starší státníci (Ferdowsi, Hafez, Karim
    Khan Zand, Amir Kabir), náboženské tituly (Valiasr), obecná slova (Azadi = svoboda) a od
    2026-12-12 znovu Haft-e Tir, Sattar Khan, Fatemi, Shariati, Mandela, Gándhí, Lumumba a Džinnáh
    (`Jenah Highway`). S titulem mučedníka by je dál skryl vzor titulu, v datech tak nejsou.
  - **Staré jméno** se ukáže, jen když je doložené, platí pro celou dnešní ulici a je neutrální:
    ne dynastie Pahlaví, její politici, generálové a výročí. U části jmen je doložené jen jako
    předchozí jméno, bez dokladu z doby před rokem 1979 (druhá tabulka níže).

  V balíčku je z 1 160 jmen ulic 64 bez jména a 33 nahrazených starším jménem.

### Teherán: stará jména ulic a jejich zdroje

Zdroje: **P** = fa.wikipedia „فهرست نام‌های گذرگاه‌های تهران در دوران پهلوی“ (jména za Pahlaví),
**H** = fa.wikipedia „فهرست خیابان‌های اصلی تهران“ a „فهرست بزرگراه‌های تهران“ (sloupec „نام قبلی“,
s konci ulice), **W** = vlastní článek ulice na fa.wikipedia. Ověřeno 2026-12-12.

| Dnešní jméno v datech | Ukazuje se | Zdroj |
|---|---|---|
| Taleqani | Takht-e Jamshid Street | P, H, W; hamshahrionline.ir/news/819412 |
| Motahhari Street | Takht-e Tavus Street | P, H, W |
| Beheshti | Abbas Abad Street | P, H, W |
| North / South Mofateh Street | Roosevelt Street | P, H, W |
| Nejatollahi Street | Villa Street | P, H, W |
| Qarani Street | Fisher Abad Street | H, W; mladší jméno Sepahbod Zahedi (generál a premiér) se nepoužije |
| Khaled Islamboli Avenue, Shahid Nasrullah Avenue | Vozara Street | P, H, W (jedna ulice, od 2025 Nasrallah) |
| Palestine Street, Shahid Ismail Haniyeh (Street) | Kakh Street | P (náměstí), H (až k náměstí Fatemi), W; hamshahrionline.ir/news/248552; Haniyeh je do 2024 severní Palestine Street (snn.ir/fa/news/1192319) |
| Felestin Square | Kakh Square | P, W |
| Bobby Sands St. | Churchill Street | en.wikipedia „Bobby Sands“; rte.ie (2014), bobbysandstrust.com |
| Emam Khomeini Street | Sepah Street | P, H, W (za Pahlaví celá ulice) |
| Imam Khomeini Square | Toopkhaneh Square | P, W; hamshahrionline.ir/x7zgn |
| Martyr Fayyazbakhsh St. | Varzesh Street | kojaro.com/travel-photos/307028 (snímek ze 70. let); fa.wikipedia „رمضانعلی شاهرخ“ (1922) |
| Mostafa Khomeini | Sirus Street | P, H, W |
| Mojahedin Eslam Street | Zhaleh Street | H, W; fararu.com/fa/news/403993 |
| (Shahid) Chamran Expressway | Parkway Expressway | P, H, W; hamshahrionline.ir/news/659104 |
| (Shahid) Lashgari Expressway | Makhsus-e Karaj Road | H, W; fa.wikipedia „شهاب خودرو“ (adresa z roku 1966) |
| Qods | Anatole France Street | H, S, J; khabaronline.ir/news/1780471 (přejmenovaná 1979) |
| Jahanara Street | Nadid Street | hamshahrionline.ir/news/840918, taadolnewspaper.ir/fa/news/318247 (jméno od konce doby Kádžárovců); W „یوسف‌آباد“ a A uvádějí jako předchozí „Druhého června“, původ nejasný, nepoužije se |

Další zdroje (doplněno 2026-12-12): **S** = fa.wikipedia „گذرگاه‌ها و میدان‌های تهران“, **J** =
seznam starých jmen jooyab.com a **A** = ariarman.org (oba v archivu web.archive.org, 2007 a 2009).

**Jen předchozí jména.** Tahle jména jsou doložená jako předchozí jména ulic, ale **bez dokladu
z doby před rokem 1979**; zdroje neříkají, odkdy platila. Ukazují se i tak (Ol1n 2026-12-12):

| Dnešní jméno v datech | Ukazuje se | Zdroj |
|---|---|---|
| Ahmad Gasir Avenue / Street | Bokharest Street | H, S; fa.wikipedia „احمد قصیر“ |
| Shahid Ayatollah Raeisi St. | Pasteur St. | W; mehrnews.com/news/6175720 (východní Pasteur, do 2024) |
| Yahya Sinwar Street | Bisotoon Street | kojaro.com/news/209874, etemadonline.com news-692614 (jižní část Bisotoon, do 2024) |
| Soleiman Khater Street | Amir Atabak Street | H, A; fa.wikipedia „سلیمان خاطر“; aftabnews.ir/fa/news/222738 |
| Abbaspour Street / Square | Tavanir Street / Square | J, A (ulice); forum.gigablog.ir/post/…-4049 (i náměstí; ulice přejmenovaná 1981) |
| Azodi | Aban Street | J, A; fa.wikipedia „قنادی هانس“ |

Doložené staré jméno se nepoužije:

- **Dynastie Pahlaví:** Enqelab (Shah Reza), náměstí Enqelab (24 Esfand, narozeniny Rezy Šáha),
  Jomhuri-ye Eslami (Shah; úseky Naderi a Shahabad jen pro část ulice) a její náměstí (Mohammad
  Reza Shah), Modarres (Shahanshahi), 17 Shahrivar (Shahbaz, v oblasti jen uličky téhož jména),
  Sarhang Sakhaee (3 Esfand, převrat Rezy Chána), 16 Azar (21 Azar, režimní výročí), Vahdat-e
  Eslami (Shahpur, psané i jako titul prince; původ nedoložený), Sa'idi (Shahyad).
- **Politici a generálové té doby:** 15 Khordad (Buzarjomehri je Karim Buzarjomehri,
  starosta Teheránu za Rezy Šáha, ne starověký Bozorgmehr), 30 Tir (premiér Qavam os-Saltaneh),
  Amir Abdullahian (Foroughi, premiér; mezitím Kooshk-e Mesri podle kazatele Kiška).
- **Jen část ulice:** Neauphle-le-Château (východ Churchill, západ France), Soleimani (Daryush jen
  od Seyyed Khandanu na východ, úsek v oblasti nedoložený), Fathi Shaghaghi (východ Pátá, západ Osmá).
- **Předchozí jméno bez dokladu z doby před 1979, zatím nepoužité:** Haghani (Jahan-e Kudak),
  Rachel Corrie (27.), Yadegar-e Emam („100“).
- **Bez nalezeného starého jména:** Navvab-e Safavi, 12 Farvardin, Keshvardoust, Gomnam, Hakim,
  Hemmat, Mena, Tarasht, Moayeri, Dialameh, Fakouri, Kalhor, malá Jahan Ara a uličky pojmenované
  po mučednících.

### Teherán: další čísla

- **Výšky budov:** Overture, `default_height_m` 12; 14 ze 14 budovových hero památek našlo budovu,
  11 památek jsou náměstí, parky, ulice a most (`kind: plaza`): brána Teheránské univerzity jako
  stavba v Overture není, most Tabiat stojí nad dálnicí Modarres.
- **Staré jádro:** palác Golestán, Sabzeh Meydan a bazar jsou v bloku pěších uliček přes 250 m od
  ponechané silnice; `road_keep_names` Naser Khosro Street a Panzdah-e Khordad Street (`service`,
  auta povolena) je zpřístupní.
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), terén 1 108–1 512 m, z0 1 127 m,
  převýšení výchozí 2,0, 0 schodů; nejstrmější Alvand Street 11,2 % v Abbas Abadu, Valiasr 7,8 %.
  Validate projde bez `validate_terrain` (pás vozovky nejhůř 0,79 m, terén nad silnicí 749 vzorků
  z 530 124). Povrchový model nechává na svazích Abbas Abadu terasy po blocích budov (náhled reliéfu).
- **Voda:** jen bazény a jezírka v parcích (51 jezer, 93 malých ploch), žádná řeka ani moře,
  `water_class_by_name` ani `sea_from_land` nejsou potřeba.

## Jakarta v číslech (M19)

Centrální Jakarta od Monasu a Merdeka Square na sever ke Kota Tua, Sunda Kelapě a Glodoku, na jih
po Thamrinu a Sudirmanu k Bundaran HI a Senayanu (`plans/M19_JAKARTA.md` X1): 16 669 uzlů, 21 356 hran,
72 506 hmot budov (hustá nízká zástavba kampungů), 681 chunků, 50 spotů, 8 662 stromů, bez tramvají
a trajektů, balíček 6,4 MB (lod 573 kB). Jízda vlevo. Build s fetch ~22 min.

- **Řeky:** odhad z břehů dal Ciliwung, Krukut a Cideng 4 m nad mořem, stejně vysoko jako mostovky
  u Jalan Pakin; `water_level_m` 1,5 m (jako Landwehrkanal v Berlíně).
- **Moře:** oceánský polygon Overture má prázdné `source_tags`; filtr tunelů v `nature.go` ho
  dřív zahodil (`list_contains` nad NULL je NULL), od opravy (`coalesce(…, false)`) projde.
  Přístavní bazén Sunda Kelapy je teď moře s popiskem Teluk Jakarta (5 kusů `WATER_SEA`),
  kanál dál kreslí řeka Kali Besar. Severní okraj oblasti zůstává u pobřeží (X1, otevřený záliv
  za ním je mimo oblast); rozšíření na sever už pipeline nebrání, jen by změnilo graf.

## Buenos Aires v číslech (M20)

Microcentro a Plaza de Mayo, Avenida de Mayo po Plaza del Congreso, Avenida 9 de Julio s Obeliskem,
Retiro, Recoleta a jižní okraj Palerma, Puerto Madero s Reserva Ecológica a břehem Río de la Plata,
San Telmo, Constitución a La Boca po Riachuelo (`plans/M20_BUENOS_AIRES.md` X1, asi 37 km²):
8 911 uzlů, 11 115 hran (4 247 ponechaných), 21 595 hmot budov, 618 chunků, 50 spotů, žádné
tramvaje, 33 460 stromů (OSM 5 619, zbytek Poissonův výsev), 3 trasy trajektů z Overture (vedou
z oblasti do Colonie a Montevidea, přístaviště nejsou), balíček 4,6 MB (log `pack` 2,9 MB, chunky
3,7 MB, LOD 417 kB), daleko pod cílem 12 MB (X11). Build bez fetch ~25 s; fetch ~17 min
(souběžně s dalšími městy).

- **Jména:** `name_langs: [es]` (X6). Overture nese i politická jména ulic a náměstí (Teniente
  General Juan Domingo Perón, Plaza Eva Perón, Paseo del Bajo – Presidente Dr. Raúl R. Alfonsín);
  zůstávají jako data, skrývání by chtělo funkci pipeline.
- **Výšky budov:** Overture, `default_height_m` 18; všech 13 hero budov spárovaných s hmotou.
  Body Cabilda, Mercado de San Telmo, Basílica del Pilar a Palacio de Aguas Corrientes posunuté
  na pojmenované budovy Overture (z paměti padaly 35–170 m vedle). Obelisco (půdorys 50 m² mezi
  jízdními pásy 9 de Julio) ořízne koridor silnice, proto `kind: plaza` jako Siegessäule; Torre
  Monumental má v Overture jméno „Torre de los Ingleses“ 46 m od původního bodu.
- **Voda:** Río de la Plata je v Overture jeden skutečný polygon `river` přes celé ústí (bez
  `sea_from_land`); `water_class_by_name` ho dělá mořem (66 kusů moře), doky Puerto Madera
  (Dique 1–4, Dársena Norte a Sur) a Riachuelo zůstávají řekou (89 kusů). Oblast sahá přes
  Reserva Ecológica až k břehu, jinak by řeka v mapě nebyla vidět.
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), terén −3…49 m. Na plošině Recolety
  a Microcentra zůstává po budovách blokový šum několika metrů a barranca u Retira je ostrá:
  s výchozím převýšením 2,0 měla Suipacha, Posadas a Quintana rampy přes 25 %, proto
  `terrain_exaggeration: 1.0` (jako Hongkong); nejstrmější Avenida Alvear 14,9 % na 64 m (šum
  povrchového modelu, ve skutečnosti mírnější). Validate projde bez `validate_terrain` (okraj
  silnice mimo terén 23 vzorků z 82 188, terén nad silnicí 103 z 352 123, nejhůř 1,9 m Avenida
  Ingeniero Huergo); 16 vzorků mostů pod plnou podjezdnou výškou (jen varování).
- **Subte:** 12 vstupů (`kind: subway`, jen jméno stanice), trajekty přes Río de la Plata vedou
  mimo oblast, proto bez `kind: ferry`.

## Mexico City v číslech (M22)

Centro Histórico se Zócalem, Madero a Garibaldi, Alameda Central a Bellas Artes, Juárez a Zona Rosa,
Tabacalera s Monumento a la Revolución, Paseo de la Reforma po Chapultepec, Cuauhtémoc, Roma,
Condesa a východní část lesa Chapultepec s hradem a Museo Nacional de Antropología
(`plans/M22_MEXICO_CITY.md` X1, asi 28 km²): 7 702 uzlů, 10 275 hran (4 621 ponechaných),
11 828 hmot budov, 480 chunků, 50 spotů (s lotería od M22 bodu 6), žádné tramvaje ani trajekty, 15 089 stromů (OSM 2 208,
zbytek Poissonův výsev), balíček 2,5 MB (rozbalený 3,2 MB, log `pack` 2,2 MB, LOD 269 kB), daleko pod cílem 12 MB
(X11). Fetch ~7,5 min, build bez fetch ~20 s.

- **Jména:** `name_langs: [es]` (X6); ulice v Overture nesou úplné tvary („Avenida Paseo de la
  Reforma“), start proto míří na toto jméno.
- **Výšky budov (X4):** Overture má výšku jen u 3,7 % budov. Od 2026-12-18 `height_sources:
  [overture, ghsl]`: všech 36 043 obrysů v oblasti (po ořezu koridory, z toho 29 částí) bez výšky
  i pater dostalo výšku z GHSL (68 oříznuto na 3 m), `default_height_m` 12 nedostal žádný. Výšky
  GHSL: medián 13,9 m, 10 % pod 10,4 m, 90 % pod 21,8 m, maximum 57,2 m, průměr 15,2 m. Hmot
  11 828 (dřív 11 342), balíček pack-mexicocity-6f794febed30 2,5 MB, dlaždice GHSL R7_C9 v cache,
  stažení ~4 min, validate projde beze změny mezí terénu. Všech 13 hero budov spárovaných s hmotou.
  Body Palacio de Iturbide, Mercado de San Juan, Museo Franz Mayer, Plaza Río de Janeiro
  a Monumento a Cuauhtémoc posunuté na pojmenované budovy, plochy a křižovatku Reformy
  s Insurgentes z Overture (z paměti padaly 150–270 m vedle). Antropologické muzeum nemá
  v Overture jméno; bod je na největším křídle u nádvoří „El Paraguas“.
- **Voda:** jen jezera Chapultepecu (Lago de Chapultepec, Lago Menor) a fontány (27 kusů jezer,
  112 malých vod), moře ani řeky nejsou (X10).
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), surová výška 2 226–2 332 m. Pod
  věžemi Reformy zůstává po budovách hřbet několika metrů a v Juárez a Cuauhtémoc blokový šum;
  s výchozím převýšením 2,0 měla Reforma mezi glorietami rampy 6 %, proto
  `terrain_exaggeration: 1.0` (jako Buenos Aires). Kopec Chapultepec s hradem je vidět i tak.
  Nejstrmější Calle Río Sena 8,5 % na 75 m a Donato Guerra 7,8 % (šum povrchového modelu,
  ve skutečnosti rovina). Validate projde bez `validate_terrain` (okraj silnice mimo terén
  21 vzorků ze 119 163, terén nad silnicí 51 z 379 530, nejhůř 1,0 m).
- **Metro:** 12 vstupů (`kind: subway`, jen jméno stanice, X9); šest bodů posunutých na budovy
  „Metro …“ z Overture. Přístaviště nejsou.

## Káhira v číslech (M26)

Downtown (Talaat Harb, Egyptské muzeum), Bulaq, Zamalek s Káhirskou věží a operou, Garden City
a Corniche, ostrov Roda s Nilometrem, koptská Stará Káhira, islámská Káhira (Al-Azhar, Khan
el-Khalili, Al-Muizz, Bab Zuweila, Bab al-Futuh), park Al-Azhar, citadela, mešity sultána Hasana
a Ibn Túlúna a výlet do Gízy: koridor podél Pyramids Road (Al Ahram Street) na plošinu
s pyramidami a Sfingou (`plans/M26_KAHIRA.md` X1, asi 48 km²): 22 607 uzlů, 28 527 hran (5 905
ponechaných), 39 987 hmot budov, 886 chunků, 55 spotů (s tawlou od M26 bodu 6), žádné tramvaje, 9 274 stromů (OSM 1 817,
zbytek Poissonův výsev), 1 trasa přívozu přes Nil u Rody, 3 ruční modely pyramid, balíček 6,3 MB
(rozbalený 7,9 MB, chunky 6,1 MB, LOD 701 kB), pod cílem 12 MB (X11). Build bez fetch ~40 s;
fetch ~4 min.

- **Gíza (X1, Ol1n 18. 12.):** `area.geojson` čte jen vnější prstenec prvního polygonu, takže
  výlet je výběžek oblasti: koridor asi 560 m široký podél Al Ahram Street od náměstí Giza
  (navazuje na západní břeh u mostů na Rodu) 7,5 km na západ a obdélník plošiny 2,9 × 2,5 km
  (pyramidy, Sfinga, Nazlet el-Samman po Abou Al Houl Al Syahi Street). Přidává asi 10 km².
  `road_keep_names` drží neklasifikovaný konec Al Ahram Street k bráně u pyramid a ulici ke
  Sfinze (Abou Al Houl Al Syahi, i její západní část). Silnice uvnitř plošiny jsou nepojmenované
  `service` a `unclassified`, tedy uličky. Plošina je v Overture chráněné území „Giza Pyramids“,
  v balíčku zeleň `sand`. Rychle se tam dá i taxíkem (cíle jsou hero památky).
- **Pyramidy:** Overture má Chufuovu, Rachefovu a Menkaureovu pyramidu (a menší pyramidy
  královen) jako budovy s výškou 139, 136 a 66 m; bez modelu by z nich byly hranoly. `models.yaml`
  (`source: manual`) z nich dělá jehlany na půdorysu Overture: `great_pyramid` (Chufu a tři
  pyramidy královen jako části, 17 trojúhelníků), `pyramid_of_khafre`, `pyramid_of_menkaure`.
  Barvy zatím ze společných rolí `color.model` (Káhira nemá `color.city.cairo.model*`, styl V
  čeká). Sfinga je budova se dvěma částmi (tělo 11 m, hlava 20 m).
- **Hero památky:** Velká pyramida a Sfinga nahradily mezi 25 hero Muzeum Gayer-Anderson a Wikalu
  al-Ghouri (obě zůstávají jako obyčejné památky bez pohlednice). Rachefova a Menkaureova
  pyramida jsou obyčejné památky kvůli modelům. Fotomísto Sfingy s Velkou pyramidou od brány
  Sfingy nahradilo průčelí Visutého kostela (kostel má dál pohlednici); fotomíst zůstává 8.
- **Hotel:** golfové hřiště u pyramid nese jméno hotelového řetězce, `name_block` ho nechá
  bez jména (X5).
- **Jména:** `name_langs: [en, ar-Latn]` (X6); Overture má anglická jména u 98 % pojmenovaných
  silnic (přepis typu „Kornish Al Nil Street“, „Al Moez Ldin Allah Al Fatemi Street“),
  `ar-Latn` v datech chybí. Jména v arabském písmu padají.
- **Ponechané silnice:** `road_keep_names` drží ulici Al-Muizz, ulici stanařů (Al Khaiamyh) od
  Bab Zuweila a Suliman Pasha Al Khadem Street v Bulaqu (sloupky souběžné obslužné uličky 6 m
  vedle by ji jinak křížily). Bez prvních dvou byly spoty v islámské Káhiře 400–470 m od
  ponechané silnice.
- **Výšky budov (X4):** Overture má výšku nebo patra jen u 1,0 % budov. Od 2026-12-18
  `height_sources: [overture, ghsl]`: všech 49 880 obrysů v oblasti (po ořezu koridory, z toho
  121 částí) bez výšky i pater dostalo výšku z GHSL (254 oříznuto na 3 m), `default_height_m` 18
  nedostal žádný. Výšky GHSL: medián 16,0 m, 10 % pod 9,4 m, 90 % pod 26,3 m, maximum 54,8 m,
  průměr 17,2 m. Hmot 39 987 (dřív 39 857), balíček pack-cairo-283d4823c82f 6,3 MB, dlaždice
  GHSL R6_C22 v cache, stažení ~3 min, validate projde beze změny mezí terénu; tři ruční modely
  pyramid se nemění. 22 budov památek
  spárovaných s hmotou, body posunuté na pojmenované budovy Overture. Nilometr (šachta pod malou
  kupolí) budovu v Overture nemá a Bab al-Futuh ořízne koridor ulice Al-Muizz, která branou
  prochází: obě `kind: plaza` (jako Obelisco).
- **Voda:** polygon Nilu v Overture jméno nemá, středové čáry jsou „Nile“ (en) a „Río Nilo“
  (latinkou v `names.primary`, bez en). `name_replace` dělá z „Río Nilo“ Nile, sedm
  `water_labels` pojmenuje obě ramena u Zamaleku, rameno u Tahríru a západní rameno u Rody
  (víc než 1 km od čar); `water_class_by_name` je drží jako řeku. Jezera parku Al-Azhar
  (Ain Al Hayat Lake) a jezero Fustat jsou jezera.
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), výchozí převýšení 2,0 kvůli
  výběžku Mokattamu: terén −1…318 m herních (skutečně asi 13…165 m, nejvýš lom za citadelou).
  Nejstrmější Al Gabakhanat Street 14,5 % na 41 m pod citadelou; v rovném Dokki zůstává šum
  povrchového modelu (Al Sad Al Aali Street 13,2 %). Validate projde bez `validate_terrain`
  (terén nad silnicí 1 552 vzorků z 628 764, nejhůř 5,3 m Al Nasr Road); 248 vzorků mostů pod
  plnou podjezdnou výškou (jen varování). Na plošinu v Gíze stoupá ulice ke Sfinze (Abou Al Houl
  Al Syahi Street 12,4 % na 64 m).
- **Metro:** 12 vstupů (`kind: subway`, jen jméno stanice). Stanice nesou jména politiků
  (Sadat, Nasser, Mohamed Naguib, Orabi, Saad Zaghloul); zůstávají jako běžná místní jména,
  rozhodne Ol1n (X7). Stanice El-Geish (armáda) a Maspero (budova vysílání, X7) vynechány.
- **Říční autobus:** přístaviště Maspero, Manial a Stará Káhira (`kind: ferry`, X9).
## Miami v číslech (M23)

South Beach od South Pointe po 23rd Street (Ocean Drive, Collins, Washington Avenue, Lincoln Road,
Flamingo Park), MacArthur Causeway s Watson Island, Venetian Causeway a záliv mezi hrázemi,
Downtown s Bayfront Parkem a Museum Parkem, Brickell a Brickell Key, Little Havana po Calle Ocho
a Domino Park, Overtown, Edgewater, Wynwood a Design District (`plans/M23_MIAMI.md` X1, asi
38 km² včetně zálivu): 14 291 uzlů, 16 994 hran (4 757 ponechaných), 15 850 hmot budov,
656 chunků, 50 spotů (s dominem od M23 bodu 6), žádné tramvaje, 5 047 stromů (OSM 2 283, zbytek Poissonův výsev),
5 tras vodních taxi z Overture jako kulisa (přístaviště nejsou, X9), balíček 3,9 MB (archiv 2,3 MB,
chunky 2,9 MB, LOD 317 kB), daleko pod cílem 12 MB (X11). Fetch ~7 min, build bez fetch ~20 s.

- **Jména:** `name_langs: [en]` (X6); `road_keep_names` Ocean Drive (v Overture z části
  `residential`) a Meridian Avenue (k Flamingo Parku). Trasy vodních taxi nesou v `ferries.pb`
  jméno provozovatele (klienti ho nezobrazují).
- **Výšky budov:** Overture, `default_height_m` 12 (X4); všech 8 hero budov spárovaných s hmotou.
  Body The Bass, Freedom Tower, Olympia Theater, Gesu Church a Tower Theater posunuté na
  pojmenované budovy a místa Overture (z paměti padaly 60–150 m vedle). Pérez Art Museum a Frost
  Museum of Science jsou v Overture jedna půdorysná plocha: budova patří Pérezu, Frost je bod
  (`kind: plaza`).
- **Voda:** Atlantik i Biscayne Bay jsou v Overture jeden nepojmenovaný polygon `ocean` (bez
  `sea_from_land`); `water_labels` mu dávají jména Atlantic Ocean a Biscayne Bay. Bagrované
  kanály v zálivu (Atlantic Intracoastal Waterway, Main Channel, Government Cut, Dodge Island Cut,
  Fisherman's Channel) jsou v Overture `canal` přes otevřenou vodu, `water_class_by_name` je dělá
  mořem (304 kusů moře). Řeka Miami zůstává řekou, Collins Canal a Wagner Creek kanálem (X10).
  Venetian Way má dva úseky nad vodou bez příznaku mostu (most z `bridge_over_water_m`).
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), terén −3…19 m. Pod věžemi
  Edgewater a Brickellu zůstávají po budovách hrboly a krátké ulice k zálivu měly s převýšením 2,0
  rampy 15 %, proto `terrain_exaggeration: 1.0` (jako Buenos Aires); nejstrmější Southeast 15th
  Road 7,4 % na 45 m (šum povrchového modelu, ve skutečnosti rovina). Okraj silnice mimo terén
  5 vzorků z 97 213, terén nad silnicí 30 z 392 659 (nejhůř 0,75 m). Dva krátké nízké mosty
  k ostrovům (Sunset Drive a jeden bez jména) mají 1,9 m nad vodou, těsně pod
  `bridge_min_clear_m`: `validate_terrain: {low_deck_samples: 2}` (jako Paříž); 103 vzorků mostů
  pod plnou podjezdnou výškou (jen varování).
- **Metrorail a Metromover:** 12 vstupů (`kind: subway`, jen jméno stanice, X9), trajekty nejezdí.

## Bombaj v číslech (M21)

Jižní Bombaj od Colaby (po Sassoon Docks a Afghan Church) přes Fort, Kala Ghodu, Churchgate
a Oval Maidan, Nariman Point a Marine Drive s Back Bay, Girgaum Chowpatty, Malabar Hill
s Banganga, Kalbadevi a Crawford Market, CSMT a Byculla po Tardeo, Mahalaxmi a Haji Ali
(`plans/M21_BOMBAJ.md` X1, 42 km² včetně Back Bay a pruhu moře): 8 366 uzlů, 10 923 hran
(4 180 ponechaných), 20 347 hmot budov, 712 chunků, 49 spotů, bez tramvají, 7 488 stromů
(OSM 2 358, zbytek Poissonův výsev), 3 trasy lodí z Overture (od Gateway of India ven z oblasti,
přístaviště nejsou), balíček 3,0 MB (chunky 3,9 MB na disku, LOD 375 kB), daleko pod cílem
12 MB (X11). Fetch ~7,5 min, build bez fetch ~20 s. Jízda vlevo.

- **Jména:** `name_langs: [en]` (X6); všech 865 jmen ulic je latinkou, dévanágarí v grafu není.
  Mezi jmény ulic jsou i jména podle úředních budov (Raj Bhavan Road); zůstávají jako data.
- **Výšky budov (X4):** Overture má výšku jen u 25 z 34 229 budov a počet pater u 1 338.
  Od 2026-12-18 `height_sources: [overture, ghsl]`: z 28 974 obrysů v oblasti (po ořezu koridory)
  bez výšky i pater dostalo 28 972 výšku z GHSL (91 oříznuto na 3 m), `default_height_m` 15 jen 2.
  Výšky GHSL: medián 16,3 m, 10 % pod 10,1 m, 90 % pod 27,8 m, maximum 57,2 m. Hmot 20 528
  (dřív 20 347, víc výškových pásem), balíček pack-mumbai-88f80d9cdf80 3,0 MB (chunky 2,6 MB,
  LOD 385 kB), dlaždice GHSL R8_C26 ~60 MB v cache, vzorkování ~10 s. 15 hero památek spárovaných s budovou, 10 jako `kind: plaza` (Flora Fountain,
  Marine Drive, Chowpatty, Hanging Gardens, Kamala Nehru Park, Banganga, art deco fronta Oválu,
  Sassoon Docks, Wellington Fountain a stadion Wankhede, jehož půdorys ořízly koridory silnic).
  Body CSMT, Crawford Market (Mahatma Phule Market, z paměti 370 m vedle), Afghan Church,
  Mani Bhavan a Haji Ali posunuté na pojmenované budovy Overture. Rajabai Clock Tower je v Overture
  jedna stopa 5 000 m² pro knihovnu i věž bez `building_part`, proto výška 35 m místo 85 m (věž
  počká na model).
- **Voda (X10):** Arabské moře i Back Bay jsou jeden nepojmenovaný oceánský polygon Overture
  (moře bez `sea_from_land`); jména kusům dávají ručně umístěné `water_labels` (Back Bay,
  Arabian Sea, Mumbai Harbour), Overture sám pojmenuje Haji Ali Bay. Indira Dock je kanál,
  Banganga Tank malá nádrž.
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), výchozí převýšení 2,0, terén
  ve hře −4…119 m; Malabar Hill je jediný kopec, nejstrmější Gamadia Colony Road 14,2 % na 65 m
  (skutečně asi 7 %). Validate projde bez `validate_terrain`; 1 vzorek mostu pod plnou
  podjezdnou výškou (jen varování).
- **Rychlý přesun (X9):** 12 vstupů (`kind: subway`, jen jméno stanice): linka 3 a příměstské
  stanice Western a Central Railway; stanice Vidhan Bhavan vynechána (X7).

## Bangkok v číslech (M27)

Jižní Rattanakosin s Wat Pho, Tha Tien a Pak Khlong Talat, Phra Nakhon po Banglamphu a pevnost
Phra Sumen, Wat Saket se Zlatou horou, Wat Suthat a Obří houpačka, protější břeh Thonburi s Wat Arun
a Wat Kalayanamit, Yaowarat a Sampeng, Talat Noi, Hua Lamphong, Pathum Wan se Siamem, park
Lumphini, Silom, Sathorn a Bang Rak po most Taksin (`plans/M27_BANGKOK.md` X1, asi 33 km²):
14 629 uzlů, 16 942 hran (4 956 ponechaných), 39 943 hmot budov, 559 chunků, 56 spotů (s mak rukem od M27 bodu 6), žádné
tramvaje, 11 175 stromů (OSM 4 890, Poissonův výsev 6 285), 30 tras lodí po Chao Phraya a khlongech,
balíček 4,6 MB (rozbalený 5,5 MB, log `pack` 4,0 MB, LOD 46 dlaždic 520 kB), daleko pod cílem 12 MB (X11). Jízda
vlevo. Build bez fetch ~1 min; fetch ~8 min (souběžně s dalšími městy).

- **Jména:** `name_langs: [en, th-Latn]` (X6), thajské písmo padá. X7: `name_block` skrývá popisky
  parků, vody a ulic se jménem nebo poctou královské rodiny, královská místa a Pomník demokracie
  (His Majesty The King's 72nd Birthday Anniversary Park, Princess Mother Memorial Park, Chaloem
  Phrakiat 80 Phansa Park, Sanam Luang, Saranrom a paláce, Democracy Monument Circle). Ulice
  pojmenované po historických králích (Rama I, IV, V, VI Road, Rama VIII Bridge) a Ratchadamnoen
  jméno drží; skrýt je by chtělo rozhodnutí Ol1na.
- **Velký palác:** v oblasti zůstává jako obyčejné budovy Overture bez jména, není památkou ani
  spotem (X7, rozhodne Ol1n).
- **Výšky budov (X4):** Overture má výšku nebo počet pater u 15,1 % budov, většinou jen patra
  (výšku u 845 obrysů, patra bez výšky u 8 630; patra × 3,2 m mají dál přednost). Od 2026-12-18
  `height_sources: [overture, ghsl]`: GHSL dostávají jen obrysy bez výšky i pater, všech 46 784
  v oblasti (po ořezu koridory, z toho 62 částí) ji dostalo (5 oříznuto na 3 m), `default_height_m`
  12 nedostal žádný. Výšky GHSL: medián 14,5 m, 10 % pod 10,7 m, 90 % pod 25,0 m, maximum 72,9 m,
  průměr 16,4 m. Hmot 39 943 (dřív 39 734), balíček pack-bangkok-1f1ffb8370a4 4,6 MB, dlaždice
  GHSL R8_C29 v cache, stažení ~4,5 min, validate projde beze změny mezí terénu. Všech 17 hero
  budov spárovaných. Zlatá hora:
  vlastní budova (pahorek, 2 255 m²) má v Overture jen jednu malou část pod `min_area_m2`, takže
  zmizí i s rodičem; památka proto drží `overture_id` záznamu Wat Saket, jehož část je chedi 80 m
  (přeškálovaná na 78 m). Pahorek pod ním v balíčku chybí; oprava (rodič bez použitelných částí
  zůstane) by změnila i jiná města. Body Hua Lamphong (o 150 m), Haroon Mosque, staré celnice,
  Santa Cruz, katedrály, Loha Prasat a Mahanakhon posunuté na budovy Overture.
- **Voda:** Chao Phraya je v Overture nepojmenovaný polygon `river`, jméno dostane od linie řeky;
  khlongy (Rop Krung s Ong Ang, Phadung Krung Kasem, Saen Saep, Sathon, Bangkok Yai, …) jako
  `canal` (146 kusů), jezero Lumphini. Odhad z břehů dal řece 4,6 m a khlongům 5–8 m nad mořem,
  kanály tak stály metry nad řekou; `water_level_m` dává všem pojmenovaným tokům 1,5 m.
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), terén −2,5…40 m. Delta je rovná,
  povrchový model ale nechává u věží Lang Suan a Silomu blokový šum; s převýšením 2 měly boční soi
  rampy přes 13 %, proto `terrain_exaggeration: 1.0` (jako Buenos Aires). Nejstrmější Soi
  Mahatlek Luang 2 13,5 % na 64 m (šum). Validate projde bez `validate_terrain`: okraj silnice
  mimo terén 70 z 105 581 vzorků, terén nad silnicí 214 z 440 888 (nejvýš 0,87 m); 51 vzorků
  mostů pod plnou podjezdnou výškou (jen varování).
- **Lodě:** 30 tras Overture po Chao Phraya (expresní lodě, převozy Tha Chang–Wang Lang a Tha
  Phra Chan) a po khlongech Saen Saep a Phadung Krung Kasem. Jména tras v datech nesou dopravce
  a hotely (do balíčku jdou, klienti je neukazují). Přístaviště Tha Tien, Tha Chang, Ratchawong,
  Si Phraya a Sathorn jako `kind: ferry` (X9).
- **BTS a MRT:** 12 vstupů (`kind: subway`, jen jméno stanice). Místní minihra zatím není (X8).

## Sydney v číslech (M24)

The Rocks a Circular Quay, Bennelong Point s Operou, Royal Botanic Garden a Domain s Mrs Macquarie's
Chair, CBD, Hyde Park, Darling Harbour, Barangaroo, Pyrmont, Ultimo s Glebe Island a Anzac Bridge,
Haymarket, Surry Hills, Woolloomooloo a Potts Point, přes Harbour Bridge Milsons Point, Kirribilli
a North Sydney, mezi nimi Port Jackson (`plans/M24_SYDNEY.md` X1, asi 27 km² včetně přístavu):
10 042 uzlů, 11 753 hran (4 096 ponechaných), 13 794 hmot budov, 472 chunků, 58 spotů (s kriketem od M24 bodu 6), žádné
tramvaje, 15 058 stromů (OSM 6 750, zbytek Poissonův výsev), 36 tras trajektů po přístavu, balíček
2,7 MB (log `publish`; rozbalený 3,7 MB, chunky 2,9 MB, LOD 396 kB), daleko pod cílem 12 MB (X11).
Fetch ~7 min, build bez fetch ~8 min (z toho krok `elevation` 7 min). Jízda vlevo.

- **Jména:** `name_langs: [en]` (X6). Overture vede ulice CBD jako `unclassified` či
  `residential` (George, Pitt, Castlereagh, Kent, Sussex Street, Macquarie Street), stejně jako
  přístupy k přístavištím na severním břehu (Olympic Drive, Alfred Street South, Kirribilli
  Avenue) a Pyrmontu (Pirrama Road, Bowman Street); drží je `road_keep_names`, jinak se spoty
  přichytávaly 300–490 m od bodu.
- **Výšky budov:** Overture, `default_height_m` 15 (X4); všech 13 hero budov a Opera spárované
  s hmotou. Body Customs House, State Library, Maritime Museum, Finger Wharf, St Andrew's
  Cathedral a Opery posunuté na pojmenované budovy Overture; Central Station na budovu „Central“
  (z paměti padal 50 m vedle). Sydney Fish Market je nová hala u Blackwattle Bay, ne stará budova.
  Opera je památka bez pohlednice (X7), mezi 25 hero ji nahradila State Library of New South Wales.
- **Voda:** Port Jackson a Sydney Harbour jsou v Overture obyčejné polygony `water` (plus
  nepojmenovaný oceán); `water_class_by_name` je spolu s ústím Parramatta River dělá mořem
  (445 kusů moře), jezírka v Hyde Parku a zahradě zůstávají vodou (28 jezer, 93 malých vod).
  Bez `sea_from_land`.
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), terén −3…103 m. S výchozím
  převýšením 2,0 se patrové nájezdy Cahill Expressway, Western Distributor a Warringah Freeway
  dostaly do sporu (37 vzorků mostů pod 2 m, 1,9 % silnic pod souběžnou silnicí, schody 18), proto
  `terrain_exaggeration: 1.0` jako Buenos Aires a Hongkong. Nejstrmější McDougall Street
  v Kirribilli 33 % na 47 m a Margaret Street v CBD 32 % na 45 m (krátké úseky na pískovcových
  hřbetech, částečně šum povrchového modelu). Silnice mimo terén > 0,15 m 103 z 66 438 vzorků,
  terén nad silnicí 425 z 247 719, pod souběžnou silnicí 0,36 %.
- **Mosty:** Harbour Bridge nese v Overture jméno Bradfield Highway (`deck_name`,
  `deck_height_m` 49; v `graph_z.pb` má hlavní pole mostu 49,0 m nad hladinou, ověřeno v balíčku
  1a078be8e108); Anzac Bridge a Pyrmont Bridge (pěší) jako v datech. Estakáda Pier Street
  v Ultimu přechází Harris Street hned za nájezdem a po clampu sklonu jí zbude asi 1 m (17 vzorků),
  proto `validate_terrain: {low_deck_samples: 20}` jako Paříž; 347 vzorků mostů pod plnou podjezdnou
  výškou (jen varování).
- **Trajekty a vlaky:** 36 tras v `ferries.pb`; přístaviště Circular Quay, Barangaroo, Pyrmont Bay,
  Milsons Point a McMahons Point jsou spoty `kind: ferry` bez dopravce (X9). 13 vstupů vlaků
  a metra (`kind: subway`, jen jméno stanice), mezi nimi Gadigal pod Pitt Street pod oficiálním
  jménem (rozhodnutí Ol1n 2026-12-18) a Victoria Cross v North Sydney.

## Soul v číslech (M25)

Jongno pod Gyeongbokgungem (bez Cheong Wa Dae, X7), Seochon, Bukchon a Samcheong-dong, Changdeokgung,
Changgyeonggung a Jongmyo, Insadong a Ikseon-dong, Sejong-daero, Cheonggyecheon, Euljiro, Myeongdong,
Jung-gu s Deoksugungem, Sungnyemun a nádraží Soul, Dongdaemun s DDP a trhem Gwangjang, Naksan a Namsan
s věží (`plans/M25_SOUL.md` X1, 25 km²): 8 919 uzlů, 11 449 hran (3 160 ponechaných), 22 246 hmot
budov, 426 chunků, 52 spotů, žádné tramvaje ani trajekty, 33 728 stromů (OSM 1 276, zbytek Poissonův
výsev), balíček 4,0 MB (archiv 3,1 MB, chunky 3,2 MB, LOD 404 kB), daleko pod cílem 12 MB (X11).
Jízda vpravo. Fetch ~9 min, build bez fetch ~15 s.

- **Jména:** `name_langs: [en, ko-Latn]`, obráceně než X6: v Overture je `en` oficiální romanizace
  uličních tabulí u 6 665 z 11 919 silnic (Jong-ro, Sejong-daero 7-gil), `ko-Latn` jen u 1 093
  a nejednotně (Jongno, Sajingno, „Sejong-daero chil-gil“). Hangul padá, klienti nemají CJK písmo.
  `name_block` skrývá u parků hotely (Hotel Shilla Sculpture Park, Westin Chosun Hotel), úřad
  (Board of Audit and Inspection) a heliport (X5, X7).
- **Výšky budov (X4):** Overture má výšku jen u 1 231 z 27 189 budov (4,5 %) a počet pater
  u 2 007. Od 2026-12-18 `height_sources: [overture, ghsl]`: z 23 720 obrysů v oblasti (po ořezu
  koridory, 23 561 budov a 159 částí) bez výšky i pater dostaly výšku z GHSL všechny (34 oříznuto
  na 3 m), `default_height_m` 12 nedostal žádný. Výšky GHSL: medián 20,3 m, 10 % pod 14,6 m, 90 %
  pod 35,0 m, maximum 87,1 m, průměr 22,8 m. Hanoky Bukchonu tak vycházejí vyšší než dřív (průměr
  bloku 90 m), věže centra s výškou v Overture zůstávají. Hmot 22 246 (dřív 22 224), balíček
  pack-seoul-864477fb20bc 3,1 MB (rozbalený 4,0 MB, chunky 3,2 MB, LOD 404 kB), dlaždice GHSL
  R6_C31 v cache, stažení ~2,5 min, validate projde se stejnými mezemi terénu.
- **Památky:** 15 budov spárovaných s hmotou Overture (body posunuté na pojmenované budovy:
  Geunjeongjeon, Jeongjeon v Jongmyu, Daeungjeon v Jogyesa, staré nádraží, Národní muzeum lidové
  kultury), 10 jako `kind: plaza`: Bosingak (pavilon zvonu v Overture nemá půdorys), trh Gwangjang
  a Namdaemun (uličky mezi bloky), Bukchon, Insadong, Ikseon-dong, prameny Cheonggyecheonu,
  Seoullo 7017, náměstí Gwanghwamun a hradby na Naksanu. Věž Namsan 236 m (`height_m`).
- **Voda:** Cheonggyecheon Stream jako řeka v korytě (X10), jezírka v palácových zahradách
  (Gyeonghoeji, Buyongji, Chundangji, Gwaneoji, Aeryeonji); řeka Han mimo oblast.
- **Terén:** AWS Terrain Tiles (povrchový model, krok `clean`), terén −3…233 m. S převýšením 2,0
  neprošel validate (okraj silnice mimo terén 2,1 %, terén nad silnicí 1,2 %, nejhůř 14 m), proto
  `terrain_exaggeration: 1.0` jako Hongkong a Buenos Aires. Úzké strmé uličky Sajik-dongu, Sopa-ro
  na Namsanu, Huam-dongu a Cheongpa-dongu mřížka 8 m neunese: pás vozovky mimo terén 0,8 % vzorků
  (nejhůř 2,8 m, Cheongpa-ro 71ga-gil), proto jen pro Soul `validate_terrain: {road_strip_share:
  0.01, road_strip_max_m: 3.0}`. Nejstrmější Noksapyeong-daero 60-gil 27 % na 60 m (jižní okraj
  u Haebangchonu), Jibong-ro 17-gil 22,8 %, Sopa-ro 2-gil 22,1 %. 21 vzorků mostů pod plnou
  podjezdnou výškou (jen varování).
- **Metro:** 12 vstupů (`kind: subway`, jen jméno stanice, bez čísel a barev linek, X9); spot
  `bukchon_yutnori` (dvůr hanoku v Gahoe-dongu) pro místní minihru yut nori.

## Projetí všech ulic
`web/scripts/driveAll.ts` projede bez obrazu každou ulici města v obou směrech fyzikou klienta W
(`DriveWorld`) a vypíše místa, kde auto uvízne. Běží po každé stavbě balíčku, před vydáním:

```
(cd web && npx tsx scripts/driveAll.ts --packs ../build/packs-arteries --out ../run/drive-all --cities sydney)
```

- **Jízda:** každá trasa jednou běžným autem v tempu a jednou nejrychlejším s boostem. Událost je
  vyproštění, pád do vody nebo 12 s bez postupu.
- **Ověření:** každé místo se zkusí ještě 6× (4 auta, jiná stopa). `traps` selhala aspoň 4× na
  rovné silnici, `corners` v ostré zatáčce, `maybe` selhala jen někdy. Vydat jde balíček s 0 `traps`.
  Past na odbočce z mostu se zapíše do `arteries.yaml` → `forks` a město se postaví znovu.
- **Čas:** 3–40 minut na město, jedno jádro, asi 2 GB paměti.
- Provoz a tramvaje jsou průjezdné. Klienta F test nekryje.

## Portály tunelů

Overture dělí silnice jen v křižovatkách, začátek tunelu (`road_flags: is_tunnel`, `between`) může ležet mezi nimi.
Krok `roads` proto v portálu založí vlastní uzel (dál než 12 m od křižovatky nebo konce). Bez toho byl tunel
i s nájezdy jeden kus s oběma konci na zemi a stavěl se na povrchu: v Havaně jelo auto po hladině zálivu.
Opraveno a přestavěno: `havana`, `berlin`, `london`, `paris`, `rome`, `moscow`, `sydney`, `tehran`, `buenosaires`,
`istanbul`, `rio`. **Zbývá přestavět:**
- `mumbai`, `seoul`, `cairo`, `mexicocity`, `nyc`: server GHSL (výšky budov) byl 24. 12. 2026 v odstávce a místo zipu
  posílal HTML; vadný soubor v `run/citypack/<město>/ghsl/` před dalším pokusem smaž.
- `tokyo`, `prague`, `nyc`: na čistém klonu chybí podklady modelů v `run/citypack/<město>/raw/models/`.
- `hongkong`, `jakarta`: mapa se postaví, ale `web/test/bridges.test.ts` najde mosty, ze kterých auto propadne
  (Cotton Tree Drive; pět mostů v Jakartě). Nezveřejněno.
