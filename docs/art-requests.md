# Artwork – objednávka do zásoby

Hra dnes kreslí všechno procedurálně (auta podle třídy a rozměrů, portréty = iniciály na kruhu,
pohlednice jen text). Tady je seznam grafiky, kterou budou M1–M3 a M2 potřebovat, aby se dala
vyrábět dopředu (METROPOLE_PLAN kap. 10–12, ComfyUI). Klienti ji napojí, až bude hotová;
do té doby zůstává procedurální záloha.

## Společná pravidla

- **R10:** žádné reálné značky, loga, nápisy firem, SPZ, ani podoba skutečných aut. Památky a
  instituce skutečné jsou v pořádku. Žádní skuteční lidé.
- **Postavy:** zjevně dospělí (21+, věk je u postavy), manga styl, přitažliví, nic explicitního.
- **Styl (vybraný Ol1nem):** New York = **A, plochý vektor**, Praha = **C, sítotisk / risograf**.
  Paleta měst je v `design/tokens.json` → `color.city.<city>` (`specs/style.md`), grafiku ladit s ní.
- **Formát:** PNG s alfou (sRGB), finální velikost níže, k tomu zdrojový soubor / workflow ComfyUI
  a seed (kvůli dalším variantám). Pojmenování přesně podle cest níže.
- **Kam:** `assets/<oblast>/…` v repu (sdílená cesta, větev `shared/art-…`). `metro sync` je
  zkopíruje do obou klientů. Nad ~200 MB se přejde na manifest, takže držet velikosti.
- **Licence:** jen vlastní generování nebo volné licence; do `assets/LICENSES.md` zapsat model
  a licenci výstupu.

## Pořadí (priorita)

### 0. Style board – nejdřív, rozhoduje Ol1n
4 varianty stylu světa a postav (kap. 12: „před M1 style board aspoň 4 varianty“). Každá varianta:
jeden pohled shora na křižovatku Midtownu s autem, jeden portrét postavy, jedna pohlednice.
`assets/styleboard/v1..v4.png`, 1080×1920. Další položky až po Ol1nově výběru, nebo paralelně
v nejpravděpodobnější variantě s vědomím, že se můžou předělat.

### 1. Portréty NPC (hostitelé feedu, dialogy) – 6 postav
`assets/npc/<id>.png`, 1024×1024, ořez hlava a ramena, průhledné pozadí, k tomu
`assets/npc/<id>_bust.png` 768×1280 (karta feedu). Varianty výrazu: `_happy`, `_neutral`, `_annoyed`
(vibe v dialogu), stejné rozměry.

| id | jméno | věk | archetyp | vodítko (bio v `content/npc/characters.yaml`) |
|---|---|---|---|---|
| maya | Maya | 24 | influencerka | natáčí obsah na High Line, brunch |
| theo | Theo | 27 | barista hipster | |
| ray | Ray | 58 | taxikář filozof | |
| iris | Iris | 29 | knihomolka | |
| jules | Jules | 31 | pouliční muzikant | |
| dana | Dana | 38 | manažerka ve spěchu | |

Cíl plánu je 24 postav na město z 16 archetypů (kap. 11); dalších 10 pro Prahu a NYC M2 přijde
s obsahem, kostra archetypů: surfař, fitness nadšenec, gotička, ztracený turista + další.

### 2. Pohlednice památek – 54 karet
`assets/postcards/<city>/<id>.png`, 1080×1350 (4:5), ilustrace památky ve stylu pohlednice,
bez textu (název dodá hra z `i18n/`). Seznam = `hero: true` v `content/cities/<city>/landmarks.yaml`.

- **NYC (34):** empire_state, chrysler, grand_central, times_square, central_park, one_vanderbilt,
  rockefeller, one_bryant_park, park_432, central_park_tower, one57, park_200, eighth_620,
  hudson_yards_30, msg, farley, un_hq, st_patricks, nypl, carnegie_hall, one_wtc, wtc_memorial,
  woolworth, city_hall, federal_hall, trinity_church, flatiron, washington_arch, high_line,
  met_museum, amnh, guggenheim, lincoln_center, brooklyn_bridge
- **Praha (20):** prague_castle, old_town_square, old_town_hall, tyn_church, bridge_tower,
  st_nicholas, wenceslas_square, national_museum, national_theatre, dancing_house, powder_tower,
  municipal_house, rudolfinum, petrin_tower, zizkov_tower, vysehrad, main_station,
  old_new_synagogue, klementinum, vitkov

(Pozor: na budovách nesmí být loga nájemců, např. reklamy na Times Square vymyslet fiktivní.)

### 3. Auta shora – 46 aut + provoz a hlídka (jak je hra kreslí: `specs/art.md` v2 „Auta“)
**Formát (závazný, jinak sprite nesedí na kolizi):**
- Pohled **kolmo shora**, předek **nahoru**, bez perspektivy a bez vrženého stínu (stín kreslí kód).
- Měřítko **32 px na metr skutečného auta** (rozměry z tabulky = `length_m × width_m` v
  `content/cars/<id>.json`, *před* `car_scale`; hra si zvětší sama). Plátno = rozměry × 1,1
  (5 % okraj kolem dokola), zaokrouhleno nahoru – sloupec „plátno px“; ±1 px nevadí.
- Střed plátna = střed auta. Obrys karoserie (bez zrcátek) vyplní obdélník délka × šířka, tedy
  vnitřních 91 % plátna, a nesmí z něj vyčnívat (kolize a měřítko jsou z JSON).
- Silueta podle třídy jako procedurální kresba (`specs/cars.md` → „Kreslení“: poloha kabiny, korba
  pick-upu, rezerva terénního, spoiler supersportu, blatníky veteránu, nákladový prostor dodávky…),
  aby auto bylo stejně čitelné v obou podobách. Detaily (pruhy, cedule) v laku nebo neutrálně.
- **R10:** žádné reálné značky, loga, nápisy, SPZ ani podoba konkrétního skutečného modelu.

**Vrstvy na auto** (`assets/cars/<id>/…`, PNG s alfou, všechny stejně velké jako plátno):
- `body.png` – karoserie bez kol: okna, světla zhasnutá, stínování tvaru. **Lakované plochy
  světle šedé až bílé se stínováním** (hra je násobí barvou laku), nelakované části (sklo,
  nárazníky, chrom, cedule taxi) ve vlastních barvách.
- `paint_mask.png` – maska laku ve stupních šedi (bílá = lak, černá = ne, mezitóny na hranách),
  alfa jako `body.png` nebo plná.
- `wheel.png` – **jedno** kolo shora (pneu + disk), plátno těsně kolem kola, **na střed**; hra ho
  umístí, natáčí a zrcadlí sama. Velikost kola: délka `min(0,36 · L/2, W/2)` × šířka `0,32 · W/2`
  (v metrech × 32 px). Kola stojí na ose `±0,62 · L/2` od středu a `±0,92 · W/2` do stran
  (`content/tuning.yaml` → `drive.axle_offset`), autobus na +0,60 / −0,70 · L/2, tříkolka a rikša mají jedno přední
  kolo uprostřed na +0,75 · L/2 – body.png na těch místech nesmí mít nic, co by kolo zakrylo
  zvenku (podběh smí být tmavý). Třída `micro` (koloběžka, kolo, skútr) má kola i jezdce v `body.png`
  a `wheel.png` nemá.
- `lights.png` *(volitelné)* – jen rozsvícená světla na průhledném pozadí: přední teple bílá,
  zadní červená, na správných místech `body.png`. Hra je kreslí v noci; brzdová = zadní polovina
  plátna. Bez souboru kreslí světla kód.

**Taxi a hlídka:** taxi má střešní ceduli bez nápisu (žlutá/bílá, ve vlastní barvě, ne v laku)
a šachovnicový pruh v `body.png`. Hlídka (`assets/cars/police_patrol/…`, 4,9 × 1,95 m) je
fiktivní „City Patrol“ bez znaků a bez nápisu: `body.png` v barvách hlídky (bez masky laku),
`wheel.png`, na střeše prázdné pouzdro majáku napříč (±0,6 · W/2, hloubka 0,12 · L/2, střed
střechy) – blikající světla do něj kreslí kód. Hlídka v Praze a v Tokiu používá stejný sprite.

**Provoz:** auta provozu nemají model, jen jeden generický tvar 4,6 × 1,9 m s náhodným lakem
(`color.traffic.bodies`) – sprite `assets/cars/traffic_sedan/…` (body, paint_mask, wheel; plátno
67 × 162). Další generické tvary (`traffic_hatch`, `traffic_suv`, `traffic_van`) až v další dávce.

**První dávka** (nejvíc vidět: startovní auto, taxi, nejčastější zaparkovaná, provoz, hlídka) =
řádky s **1** + `traffic_sedan` (67 × 162) + `police_patrol` (69 × 173). `lidovka/body.png` už je
hotové (56 × 148), chybí k ní maska a kolo.

| dávka | id | jméno (fiktivní) | třída | délka × šířka m | plátno px (š × v) | lak | města |
|---|---|---|---|---|---|---|---|
| **1** | m0_coupe | Varga Comet | kupé | 4,5 × 1,9 | 67 × 159 | comet_red | nyc |
| **1** | taxi_metro | Halden Metro Cab | taxi | 5 × 1,9 | 67 × 176 | cab_yellow | nyc, tokyo, moscow |
| **1** | hatch_pip | Lumo Pip | hatchback | 3,9 × 1,75 | 62 × 138 | pip_teal | nyc, prague, tokyo, moscow |
| **1** | sedan_harbor | Halden Harbor | sedan | 4,8 × 1,85 | 66 × 169 | harbor_slate | nyc, tokyo, moscow |
| **1** | sedan_crown | Amberline Crown 300 | sedan | 5,2 × 1,9 | 67 × 184 | crown_wine | nyc, tokyo, moscow |
| **1** | van_courier | Halden Courier | dodávka | 5,4 × 2 | 71 × 191 | courier_white | nyc, tokyo, moscow |
| **1** | mini_pebble | Ostra Pebble | mini | 3 × 1,6 | 57 × 106 | pebble_sky | nyc, tokyo, moscow |
| **1** | pickup_hauler | Torvik Hauler | pick-up | 5,4 × 2 | 71 × 191 | hauler_green | nyc |
| **1** | muscle_brute | Corvan Brute 70 | muscle | 4,9 × 1,95 | 69 × 173 | brute_orange | nyc |
|  | bus_city | Halden Citybus 40 | autobus | 12 × 2,55 | 90 × 423 | citybus_blue | nyc |
|  | coupe_nova | Varga Nova | kupé | 4,4 × 1,82 | 65 × 155 | nova_jade | nyc |
|  | coupe_strada | Bellmar Strada GT | kupé | 4,6 × 1,85 | 66 × 162 | strada_pearl | nyc |
|  | hatch_city | Bellmar Civetta | hatchback | 4,1 × 1,75 | 62 × 145 | civetta_silver | nyc |
|  | hatch_rally | Talvik Rallye S | hatchback | 4 × 1,8 | 64 × 141 | rally_blue | nyc |
|  | kolo | Velo Brk | mikro | 1,8 × 0,6 | 22 × 64 | brk_blue | prague |
|  | kolobezka | Šlapka E | mikro | 1,2 × 0,55 | 20 × 43 | slapka_lime | prague |
|  | kombi_fjord | Talvik Fjord Estate | kombi | 4,9 × 1,85 | 66 × 173 | fjord_sage | nyc |
|  | kombi_woody | Corvan Country Woody | kombi | 5,3 × 1,95 | 69 × 187 | woody_tan | nyc |
|  | lidovka | Lidka 105 | sedan | 4,2 × 1,6 | 57 × 148 | lidka_cream | prague |
|  | limo_grand | Amberline Grand Stretch | limuzína | 8,2 × 2,05 | 73 × 289 | grand_white | nyc |
|  | limo_stretch | Nordquist Regent Stretch | limuzína | 7,6 × 2 | 71 × 268 | stretch_black | nyc |
|  | micro_cruiser | Hudsonia Cruiser | mikro | 1,8 × 0,6 | 22 × 64 | cruiser_cobalt | nyc |
|  | micro_scoot | Zip E-Scoot | mikro | 1,15 × 0,55 | 20 × 41 | scoot_aqua | nyc, tokyo, moscow |
|  | mini_bolt | Quillon Bolt E | mini | 3,4 × 1,7 | 60 × 120 | bolt_lime | nyc, tokyo, moscow |
|  | mini_dot | Lumo Dot | mini | 2,7 × 1,55 | 55 × 96 | dot_pink | nyc, tokyo, moscow |
|  | muscle_bulldog | Rennet Bulldog 8 | muscle | 5,1 × 1,98 | 70 × 180 | bulldog_plum | nyc |
|  | muscle_thunder | Corvan Thunder 69 | muscle | 5 × 1,95 | 69 × 176 | thunder_black | nyc |
|  | off_bloc | Nordquist Bloc G | terénní | 4,8 × 1,98 | 70 × 169 | bloc_olive | nyc |
|  | off_ridge | Torvik Ridge 4x4 | terénní | 4,7 × 1,95 | 69 × 166 | ridge_khaki | nyc |
|  | pickup_mesa | Rennet Mesa | pick-up | 5,6 × 2,05 | 73 × 198 | mesa_red | nyc |
|  | sedan_regent | Nordquist Regent | sedan | 5 × 1,88 | 67 × 176 | regent_navy | nyc |
|  | spec_grill | Rennet Grill Wagon | speciální | 7 × 2,3 | 81 × 247 | grill_tomato | nyc |
|  | spec_rickshaw | Pedalo Rickshaw | speciální | 2,6 × 1,2 | 43 × 92 | rickshaw_rose | nyc |
|  | spec_trike | Ostra Trike 3 | speciální | 3,2 × 1,5 | 53 × 113 | trike_violet | nyc |
|  | super_arrow | Kestrel Arrow R | supersport | 4,5 × 1,95 | 69 × 159 | arrow_gold | nyc, tokyo, moscow |
|  | super_lumen | Quillon Lumen EV | supersport | 4,7 × 1,98 | 70 × 166 | lumen_frost | nyc |
|  | super_vento | Ostra Vento | supersport | 4,4 × 1,92 | 68 × 155 | vento_green | nyc |
|  | taxi_classic | Corvan Metro Classic | taxi | 5,4 × 2 | 71 × 191 | classic_yellow | nyc |
|  | van_box | Torvik Boxline | dodávka | 6,6 × 2,2 | 78 × 233 | box_bone | nyc, tokyo, moscow |
|  | van_wander | Bellmar Wanderbus | dodávka | 4,6 × 1,8 | 64 × 162 | wander_amber | nyc |
|  | vega_roadster | Vega Roadster | supersport | 4 × 1,85 | 66 × 141 | vega_cherry | nyc, prague, tokyo, moscow |
|  | vet_skyliner | Amberline Skyliner 59 | veterán | 5,6 × 2 | 71 × 198 | skyliner_mint | nyc |
|  | vet_tourer | Halden Tourer 1931 | veterán | 4,6 × 1,75 | 62 × 162 | tourer_black | nyc |

**Moskva, dávka moscow-cars** (M6-S5, `plans/M6_MOSKVA.md` bod 5, styl E – konstruktivistický plakát):
tři místní vozidla. Siluety fiktivní (R10, ne podoba skutečného sovětského modelu), formát a vrstvy
stejné jako výše. Taxi: střešní cedule bez nápisu a šachovnicový pruh v `body.png` (jako ostatní
taxi). Trolejbus: třída `bus` (kola +0,60 / −0,70 · L/2), na střeše dva sběrače ve směru jízdy
uvnitř obrysu (nelakované, tmavé), dveře na pravém boku. Do té doby je hra kreslí procedurálně.

| dávka | id | jméno (fiktivní) | třída | délka × šířka m | plátno px (š × v) | lak | města |
|---|---|---|---|---|---|---|---|
| moscow-cars | sedan_sokol | Sokol 21 | sedan | 4,8 × 1,8 | 64 × 169 | sokol_ochre | moscow |
| moscow-cars | taxi_sokol | Sokol 21 Taksi | taxi | 4,8 × 1,8 | 64 × 169 | sokol_cream | moscow |
| moscow-cars | bus_iskra | Iskra TB-9 | autobus (trolejbus) | 11,8 × 2,5 | 88 × 416 | iskra_red | moscow |

**Istanbul, dávka istanbul-cars** (M9-S3, `plans/M9_ISTANBUL.md` bod 4, styl F – íznická dlaždice):
tři místní vozidla. Siluety fiktivní (R10, ne podoba skutečného modelu), formát a vrstvy stejné
jako výše. Sedan: hranatý sedan 70. let, malé poloměry rohů, dvě podélné prolisy na kapotě a víku
kufru, chromová lišta. Taxi: střešní cedule bez nápisu a šachovnicový pruh (jako ostatní taxi).
Dolmuš: třída `van`, hladká střecha v laku, boční okna podél okrajů, střešní větrák, cedule bez
nápisu nad čelním sklem, posuvné dveře na pravém boku (nelakované).

| dávka | id | jméno (fiktivní) | třída | délka × šířka m | plátno px (š × v) | lak | města |
|---|---|---|---|---|---|---|---|
| istanbul-cars | sedan_ceylan | Ceylan 74 | sedan | 4,2 × 1,65 | 59 × 148 | ceylan_coral | istanbul |
| istanbul-cars | taxi_ceylan | Ceylan 74 Taksi | taxi | 4,2 × 1,65 | 59 × 148 | ceylan_yellow | istanbul |
| istanbul-cars | van_dolmus | Kervan Dolmuş | dodávka (minibus) | 6 × 2 | 71 × 212 | dolmus_yellow | istanbul |

**Hongkong, dávka hongkong-cars** (M11-S3, `plans/M11_HONGKONG.md` bod 5, styl H – neonová noc nad
přístavem): dvě místní vozidla, siluety fiktivní (R10), formát a vrstvy stejné jako výše. Taxi:
sedan s mírně zaoblenými rohy, stříbrná střecha (nelakovaná), střešní cedule bez nápisu, bez
šachovnice, chromová lišta. Minibus: třída `van`, krémová střecha (nelakovaná) se dvěma poklopy,
zelený lak v pásu po obvodu, boční okna, tmavá cedule s jantarovým pruhem nad čelním sklem bez
nápisu, dveře na levém boku (jízda vlevo).

| dávka | id | jméno (fiktivní) | třída | délka × šířka m | plátno px (š × v) | lak | města |
|---|---|---|---|---|---|---|---|
| hongkong-cars | taxi_hk_red | Fung 88 Cab | taxi | 4,7 × 1,7 | 60 × 166 | fung_red | hongkong |
| hongkong-cars | van_hk_minibus | Pak Hok 16 | dodávka (minibus) | 7 × 2,1 | 74 × 247 | pak_hok_green | hongkong |

**Tokio, dávka tokyo-cars** (M4-S5, `plans/M4_TOKIO.md` bod 5, styl D): čtyři místní vozidla,
siluety fiktivní (R10), formát a vrstvy stejné jako výše. Kei auto: vysoká hranatá kabina skoro
po celé délce, krátká kapota. Taxi: hranatý sedan, zrcátka na předních blatnících, cedule bez
nápisu a šachovnicový pruh. Kei dodávka: třída `van`, kabina nad přední nápravou, žebrovaná
střecha. Skútr: třída `micro` (kola a jezdec v body.png, bez wheel.png), štít a podlážka v laku,
rozvážkový box na nosiči (nelakovaný).

| dávka | id | jméno (fiktivní) | třída | délka × šířka m | plátno px (š × v) | lak | města |
|---|---|---|---|---|---|---|---|
| tokyo-cars | mini_momiji | Momiji K | mini (kei) | 3,4 × 1,48 | 53 × 120 | momiji_mint | tokyo |
| tokyo-cars | taxi_kumo | Kumo 90 Cab | taxi | 4,7 × 1,7 | 60 × 166 | kumo_green | tokyo |
| tokyo-cars | van_kotori | Kotori Kei Van | dodávka (kei) | 3,4 × 1,48 | 53 × 120 | kotori_white | tokyo |
| tokyo-cars | micro_suzume | Suzume 50 | mikro (skútr) | 1,75 × 0,68 | 24 × 62 | suzume_red | tokyo |

**Rio, dávka rio-cars** (M10-S3, `plans/M10_RIO.md` bod 4 a 5, styl G): tři místní vozidla, siluety
fiktivní (R10, žádné znaky ani tvary log skutečných výrobců), formát a vrstvy stejné jako výše. Brouk:
oblé blatníky (velké poloměry rohů), středový prolis kapoty, mřížka chlazení motoru na víku vzadu, nášlapné
lišty mezi koly. Kombi: třída `van`, kabina nad přední nápravou, světlá střecha (nelakovaná druhá barva),
okna podél boků, dva světlíky, posuvné dveře na pravém boku. Moto-taxi: třída `micro` (kola, jezdec
a spolujezdec v body.png, bez wheel.png), nádrž a jezdcova helma v laku, vesta bez čísel a nápisů.

| dávka | id | jméno (fiktivní) | třída | délka × šířka m | plátno px (š × v) | lak | města |
|---|---|---|---|---|---|---|---|
| rio-cars | mini_tatu | Tatu 1300 | mini | 4,05 × 1,55 | 55 × 143 | tatu_sky | rio |
| rio-cars | van_jangada | Jangada Lotação | dodávka (kombi) | 4,5 × 1,75 | 62 × 159 | jangada_coral | rio |
| rio-cars | spec_mototaxi | Moto Morro | mikro (moto-taxi) | 2 × 0,75 | 27 × 71 | morro_orange | rio |

**Osm měst M13–M20, dávka cities8-cars** (bod 5 plánů `plans/M13_HAVANA.md` … `plans/M20_BUENOS_AIRES.md`):
22 místních vozidel, siluety fiktivní (R10, žádné znaky, čísla ani nápisy), formát a vrstvy stejné jako
výše. Místní taxi jsou bez šachovnice, cedule bez nápisu uprostřed střechy. Uzavřené tříkolky (kokotaxi,
tokek): třída `special` pod 2,8 m, přední kolo je pod karoserií. Patrové autobusy: hladká střecha, okna
horního patra po obvodu, dveře na straně chodníku. Colectivo: vlastní ornament filete na krémové střeše.

| dávka | id | jméno (fiktivní) | třída | délka × šířka m | plátno px (š × v) | lak | města |
|---|---|---|---|---|---|---|---|
| cities8-cars | coupe_salitre | Salitre 57 Descapotable | coupe | 5,2 × 1,95 | 69 × 184 | salitre_pink | havana |
| cities8-cars | spec_coco | Coco Caracol | special | 2,3 × 1,3 | 46 × 81 | coco_yellow | havana |
| cities8-cars | taxi_almendra | Almendra 56 Taxi | taxi | 5,3 × 1,95 | 69 × 187 | almendra_turquoise | havana |
| cities8-cars | micro_moineau | Moineau 50 | micro | 1,8 × 0,7 | 25 × 64 | moineau_blue | paris |
| cities8-cars | mini_canette | Canette 4 | mini | 3,8 × 1,5 | 53 × 134 | canette_grey | paris |
| cities8-cars | bus_marchmont | Marchmont Twin 56 | bus | 10,5 × 2,5 | 88 × 370 | marchmont_red | london |
| cities8-cars | taxi_wexcombe | Wexcombe Cab | taxi | 4,6 × 1,75 | 62 × 162 | wexcombe_black | london |
| cities8-cars | bus_mueggel | Müggel Doppel 80 | bus | 12 × 2,55 | 90 × 423 | mueggel_yellow | berlin |
| cities8-cars | mini_fips | Fips 26 | mini | 3,55 × 1,5 | 53 × 125 | fips_blue | berlin |
| cities8-cars | taxi_panke | Panke 82 Taxi | taxi | 4,8 × 1,8 | 64 × 169 | panke_ivory | berlin |
| cities8-cars | hatch_briciola | Briciola 60 | hatchback | 3 × 1,35 | 48 × 106 | briciola_sage | rome |
| cities8-cars | micro_ronzio | Ronzio 125 | micro | 1,8 × 0,72 | 26 × 64 | ronzio_red | rome |
| cities8-cars | taxi_tevere | Tevere 90 Taxi | taxi | 4,5 × 1,75 | 62 × 159 | tevere_white | rome |
| cities8-cars | kombi_chenar | Chenar Savari | kombi | 4,5 × 1,68 | 60 × 159 | chenar_orange | tehran |
| cities8-cars | sedan_alborz | Alborz 54 | sedan | 4,3 × 1,6 | 57 × 152 | alborz_cream | tehran |
| cities8-cars | taxi_alborz | Alborz 54 Taksi | taxi | 4,3 × 1,6 | 57 × 152 | alborz_yellow | tehran |
| cities8-cars | spec_tokek | Tokek Tiga | special | 2,65 × 1,3 | 46 × 94 | tokek_orange | jakarta |
| cities8-cars | taxi_nusa | Nusa 12 Taksi | taxi | 4,4 × 1,7 | 60 × 155 | nusa_blue | jakarta |
| cities8-cars | van_melati | Melati Angkot | van | 3,9 × 1,6 | 57 × 138 | melati_red | jakarta |
| cities8-cars | sedan_ombu | Ombú 71 | sedan | 4,75 × 1,8 | 64 × 168 | ombu_tan | buenosaires |
| cities8-cars | taxi_ceibo | Ceibo 78 Taxi | taxi | 4,5 × 1,7 | 60 × 159 | ceibo_black | buenosaires |
| cities8-cars | van_jacaranda | Jacarandá 60 Colectivo | van | 7,2 × 2,2 | 78 × 254 | jacaranda_blue | buenosaires |

Lak = klíč barvy v `design/tokens.json` → `color.carPaint` (hra ho dosadí; sprite ho nemaluje).

### 4. Chodci a hlídka
- `assets/peds/ped_<n>.png` – 8 chodců shora (dospělí), 32 px/m, 2 snímky chůze + 1 „uskočení“.
- Hlídka je v kapitole 3 (`assets/cars/police_patrol/…`).

### 5. M2 – budou potřeba později (stačí v pořadí)
- **Ikony HUD a telefonu** `assets/ui/<id>.png` 256×256, bílý glyf na alfě (tónovatelný,
  `specs/art.md` v3): `feed`, `map`, `taxi`, `garage`, `passport`, `camera`, `contacts`, `wallet`,
  `travel`, `settings`, `radio`, `weather_clear`, `weather_rain`, `weather_fog`, `wanted_star`.
- **Obchody a bary** (fiktivní podniky, R10): 6 výloh / vývěsních štítů shora 256×256
  (`assets/shops/`): kavárna, bar, pizzerie, suvenýry, stánek s hot dogy, bodega.
- **Telefonní budka** shora + zvonící stav (`assets/props/booth.png`, `booth_ring.png`).
- **Stanice metra**: vstup shora + ikona linky bez oficiálního loga MTA (fiktivní kolečka).
- **Fotomísta**: 20 pohledových ilustrací (výhledy, ne památky) 1080×1350,
  `assets/photos/nyc/<id>.png`, seznam = spoty `kind: photo` v `content/cities/nyc/spots.yaml`
  (jméno = co je na obrázku). Zatím hra obrázek nepotřebuje, jen do zásoby.
- **Počasí**: textura kapek a kaluží (tileable 512×512), mlha (gradient), odlesk mokré silnice.
- **Kosmetika** (`specs/garage.md` v2, `specs/art.md` v3, barvy kouře řeší kód):
  - 8 polepů `assets/garage/decals/<id>.png`, 512×1024, předek nahoru, bílý motiv na alfě
    (tónuje se `color.garage.decal`, klient ho roztáhne na plátno karoserie a ořízne maskou laku,
    takže žádné kruhy, které se v dlouhém autě zdeformují): `stripes`, `flames`, `checker`,
    `stars`, `lightning`, `waves`, `camo`, `halftone`.
  - 6 kol `assets/garage/wheels/<id>.png`, 128×128, kolmo shora jako `wheel.png`, světlý disk
    (tónuje se `color.garage.wheels`): `sport`, `whitewall`, `five_spoke`, `mesh`, `turbine`,
    `offroad`.
- **Minihry M2 (22):** skiny stolů a herních ploch 1080×1920 (dřevo, plsť, asfalt NYC):
  karty (1 sada 52 + žolík, fiktivní rub „Metropole“), kostky, šachovnice/dáma, kulečník,
  bowling, minigolf (dráhy s motivem NYC), vzdušný hokej, stickball ulice, švihadla Double Dutch.

### 6. Textury povrchů (objednané, dávka gtt-tex1)
`assets/cities/<city>/<id>.png`, tileable 512×512, shora, neutrální světlo: nyc/asphalt,
nyc/sidewalk_concrete, nyc/roof_tar, prague/cobblestone, prague/mosaic_sidewalk, prague/roof_tiles.

### 7. Suvenýry na poličku (M2-S5, `specs/shops.md`)
`assets/souvenirs/<id>.png`, 512×512, průhledné pozadí, jeden předmět zepředu ve stylu A, bez
textu a log (R10). Id = spot obchodu: `souvenir_times_sq` (sněžítko s mrakodrapy),
`souvenir_canal` (porcelánová kočka mávající tlapkou), `souvenir_battery` (soška ženy s pochodní,
bez nápisu), `souvenir_dumbo` (malý model visutého mostu), `souvenir_soho` (taška s abstraktním
vzorem). Do té doby klient kreslí ikonu a jméno.

### 8. Portréty NPC po městech (dávka gtt-npc-cities)
Dnes mají všech šest postav ve všech městech stejný portrét. Každé město dostane vlastní podobu
stejných šesti postav (stejné `id`, archetyp, věk a povaha z `content/npc/characters.yaml`):
etnikum, vizáž, účes a oblečení odpovídají lidem, které v té metropoli dnes běžně potkáš.
Stávající portréty zůstávají pro New York (rozmanité město, ponechat).

Soubory: `assets/npc/<city>/<id>.png` (= `_neutral`), `<id>_happy|_neutral|_annoyed.png` 1024×1024,
`<id>_bust.png` 768×1280; rozměry, ořez, průhledné pozadí a styl jako v kap. 1, aby ladily s NYC.
Města `prague`, `tokyo`, `moscow` → 6 postav × 5 souborů × 3 města = 90 obrázků.
Istanbul (dávka istanbul-npc, M9-S3) přidává `istanbul` → dalších 30 obrázků; podoby: současní
Istanbulané (influencerka v trenčkotu, barista z kahvehane, starší taxikář s knírem, knihomolka
v kardiganu, muzikant s dlouhokrkou loutnou, manažerka v saku), popisy v `tools/art/make_npc_cities.py`.
Rio (dávka rio-npc, M10-S3) přidává `rio` → dalších 30 obrázků; podoby: současní Cariocas (influencerka
v lněné košili, barista z kavárny, starší taxikář s knírem, knihomolka v lněné halence, muzikant s akustickou
kytarou, manažerka v tyrkysovém saku), bez dresů a klubových barev, popisy v `tools/art/make_npc_cities.py`.
Hongkong (dávka hongkong-npc, M11-S3) přidává `hongkong` → dalších 30 obrázků; podoby: současní
Hongkonžané (influencerka v pastelovém saku, barista v zástěře a kulatých brýlích, starší taxikář
v košili s krátkým rukávem, knihomolka v kardiganu, muzikant s kytarou v džínové bundě, manažerka
v šedém saku), seedy 1701–1706.

| id | archetyp | Praha | Tokio | Moskva |
|---|---|---|---|---|
| maya (24) | influencerka | středoevropská, streetwear, kavárna na Letné | japonská, módní vrstvení z Harajuku/Shibuye | ruská/slovanská, upravená, kabát a výrazné doplňky |
| theo (27) | barista hipster | český hipster z Vinohrad, svetr, brýle | japonský barista, zástěra, minimalistický styl | moskevský barista, beanie, tetování bez symbolů |
| ray (58) | taxikář filozof | starší Pražák, bunda, knír | japonský taxikář v uniformě a bílých rukavicích | starší Moskvan, kožená bunda, placatá čepice |
| iris (29) | knihomolka | středoevropská, pletený svetr, plátěná taška | japonská, kardigan, úhledná, brýle | ruská/slovanská, dlouhý kabát, šála |
| jules (31) | pouliční muzikant | buskr z Karlova mostu, kytara | japonský pouliční muzikant (Shinjuku), kytara | muzikant z Arbatu, kytara nebo harmonika |
| dana (38) | manažerka ve spěchu | česká manažerka, sako, telefon | japonská office lady/manažerka, tmavý kostým | moskevská manažerka, elegantní kabát, telefon |

Pravidla: dospělí, fiktivní (žádné skutečné osoby), důstojně a bez karikatury či stereotypů,
současné oblečení (žádné kroje ani kostýmy), bez čitelného textu, log a značek (R10), bez
politických a státních symbolů. Výrazy `_happy/_neutral/_annoyed` mají být stejná osoba.
Klient: výběr portrétu podle města s návratem na `assets/npc/<id>*.png` popisuje `specs/art.md` v4
(„Portréty podle města“, parita F-084).

## Hotovo

(sem připisovat dodané položky: cesta, datum, poznámka)

- **Style board v1**, 22. 11. 2026: Ol1n vybral NYC = A (plochý vektor), Praha = C (risograf).
  Sprity, postavy a UI sdílené ve stylu A. Paleta a parametry risografu předány zvlášť (tokens, tuning).
- `assets/npc/<id>.png` (= `_neutral`), `<id>_happy|_neutral|_annoyed.png` 1024², `<id>_bust.png`
  768×1280 (výraz happy), 22. 11. 2026, všech 6 postav, průhledné pozadí (BiRefNet-general, `tools/art/run_rmbg.py`).
- `assets/cars/lidovka/body.png`, 22. 11. 2026, karoserie Lidky kolmo shora 56×148 (32 px/m, plátno +10 %),
  alfa. `paint_mask.png` a `wheel.png` zatím chybí, ostatní auta taky (zatím jen test postupu).
- `assets/postcards/nyc/*.png`, 22. 11. 2026, všech 34 (amnh z ostrého úhlu se štítem bez nápisu).
- `assets/postcards/prague/*.png`, 22. 11. 2026, všech 20.
- `assets/souvenirs/<id>.png`, 23. 11. 2026, všech 5 (times_sq, canal, battery, dumbo, soho), 512², průhledné
  pozadí, styl A, bez textu.
- Postup: `tools/art/make_batch1.py` (prompty, seedy) + `tools/art/run_board.py` (workflow ComfyUI).
- `assets/cities/prague/{cobblestone,mosaic_sidewalk,roof_tiles}.png` a `assets/cities/nyc/asphalt.png`,
  22. 11. 2026, tileable 512×512, 256 barev.
- `assets/cities/nyc/{sidewalk_concrete,roof_tar}.png`, 22. 11. 2026, procedurálně (`tools/art/proc_tex.py`):
  chodník 4×4 desky se spárami, střecha štěrk se švy. Tím je sada textur kompletní.
- **Tokio** (styl D, anime cel), 23. 11. 2026: `assets/postcards/tokyo/*.png` všech 25 podle
  `content/cities/tokyo/landmarks.yaml`, bez nápisů (zbylé falešné znaky na štítech a lampionech přebarveny plochou
  barvou), `assets/cities/tokyo/` asphalt, sidewalk_tile, roof (procedurálně), `assets/styleboard/tokyo/`
  (2× křižovatka v pohledu 3/4 a 1× pohlednice, jen reference palety).
- **Auta, dávka 1**, 23. 11. 2026: `assets/cars/<id>/{body,paint_mask,wheel,lights}.png` pro m0_coupe,
  taxi_metro, hatch_pip, sedan_harbor, sedan_crown, van_courier, mini_pebble, pickup_hauler, muscle_brute,
  traffic_sedan a police_patrol (bez masky), procedurálně (`tools/art/cars_proc.py`), plátna podle tabulky.
  Lidovka: k hotovému body.png lak převeden na šedou, výřezy pro kola, doplněny maska, kolo a světla
  (`tools/art/post_lidovka.py`).
- **Auta, dávka 2**, 23. 11. 2026: zbylých 33 aut z tabulky (všechna kromě dávky 1 a lidovky), procedurálně
  (`tools/art/cars_proc.py`). Třída micro (kolo, micro_cruiser, kolobezka, micro_scoot) má kola a jezdce v body.png,
  bez wheel.png a lights.png; rikša bez lights.png. Rozdíly proti procedurální kresbě kvůli pravidlu „kolo zvenku
  nezakryté“: markýza food trucku −0,42…0,40 hl (místo −0,60…0,30), blatníky veteránů jen uvnitř a před a za koly,
  rezerva terénních aut uvnitř obrysu.
- **Lidovka, oprava**, 23. 11. 2026: `assets/cars/lidovka/*` nově procedurálně (`tools/art/cars_proc.py`), 57×148,
  souměrná, karoserie 51 px na šířku, výřezy pro kola, čistě kolmo shora (nahrazuje body.png z ComfyUI).
- **Ikony HUD a telefonu (dávka ui1):** `assets/ui/<id>.png` 256×256, id podle `phoneAppIds` (feed, map, taxi, garage, passport, camera, contacts, wallet, travel, settings) + radio, weather_clear, weather_rain, weather_fog, wanted_star. Bílý glyf na průhledném pozadí, klient ho tónuje (`color.phone.app`/`appOff`, `color.weather.icon`); `tools/art/ui_icons.py`.
- **Kosmetika garáže (dávka garage1):** polepy `assets/garage/decals/<id>.png` 512×1024 (stripes, flames, checker, stars, lightning, waves, camo, halftone = volby 1–8), předek nahoru, bílý motiv na alfě, tvary navržené pro poměr auta ~2,6 a s roztažením 2,2–3,5 snesitelné; kola `assets/garage/wheels/<id>.png` 128² (sport, whitewall, five_spoke, mesh, turbine, offroad = volby 1–6), tmavá pneumatika a světlý disk. `tools/art/garage_cosmetics.py`. Rastr (halftone) je z kosočtverců, ne z kroužků.
- **Moskva (styl E), 24. 11. 2026:** 25 pohlednic `assets/postcards/moscow/<id>.png` 1080×1350 (id z `content/cities/moscow/landmarks.yaml`), style board `assets/styleboard/moscow/`, textury `assets/cities/moscow/{asphalt,sidewalk,roof}.png` procedurálně. Bez textu, azbuky, vlajek a státních znaků (vlajky a znak na Ministerstvu zahraničí přebarveny); hvězdy jen na kremelských věžích. Puškin přegenerován bez plnovousu.
- **Auta, dávka moscow-cars**, 24. 11. 2026: sedan_sokol, taxi_sokol (64×169) a trolejbus bus_iskra (88×416) procedurálně (`tools/art/cars_proc.py`). Taxi: šachovnice a cedule bez nápisu jako ostatní taxi. Trolejbus: sběrače ve směru jízdy uvnitř obrysu (tmavé, nelakované), troje dveře na pravém boku.
- **Ikona aplikace (gtt-icon)**, 25. 11. 2026: `assets/ui/app_icon/<mód>.png` 1024² neprůhledné + `<mód>_fg.png` (auto a stín na alfě, v bezpečné zóně 66/108) a `<mód>_bg.png` pro adaptivní ikonu Androidu. Módy `sunset` (výchozí), `day`, `night`, `teal`, `japan`, stejná kompozice: Varga Comet shora rovně nahoru na křižovatce, za ním fiktivní panorama. `tools/art/app_icon.py`.
- **Portréty NPC po městech (gtt-npc-cities)**, 24. 11. 2026: `assets/npc/{prague,tokyo,moscow}/<id>{,_happy,_neutral,_annoyed}.png` 1024² a `<id>_bust.png` 768×1280, 6 postav × 3 města = 90 souborů, styl a ořez jako várka 1, průhledné pozadí (BiRefNet), 256 barev. Popisy podob v `tools/art/make_npc_cities.py`.
- **Chodci shora**, 25. 11. 2026: `assets/peds/ped_<1–8>.png` pás 3 snímků 24×24 px (chůze A, chůze B, uskočení; předek nahoru, 32 px/m, bez stínu) a `ped_<n>_mask.png` (bílá = tričko, tónuje se `color.pedestrians.shirts`). Jedna sada pro všechna města (shora ~20 px, rozdíly měst nejsou vidět). Variace: účesy, čepice, klobouk, batoh, taška přes rameno, odstíny pleti. `tools/art/peds_proc.py`.
- **Obchody a bary**, 25. 11. 2026: `assets/shops/{cafe,bar,pizza,souvenir,hotdog,bodega}.png` 256², kruhový štít shora v barvě druhu (`color.shops`: food, bar, souvenir), bílý symbol, bez textu. `tools/art/props_proc.py`.
- **Telefonní budka**, 25. 11. 2026: `assets/props/booth.png` a `booth_ring.png` 96×96 px (plátno 3 m, budka 2,4 m, 32 px/m), barvy `color.booth`; zvonící stav má rozsvícený maják a žlutou záři kolem.
- **Stanice metra**, 25. 11. 2026: `assets/props/metro_entrance.png` 96×224 px (3 × 7 m, vstup nahoře, schody dolů, zábradlí, dvě kulové lampy) a `metro_line_<1–6>.png` 128², fiktivní barevná kolečka s geometrickým znakem (bez písmen a čísel).
- **Počasí**, 25. 11. 2026: `assets/weather/rain_drops.png`, `puddles.png`, `wet_sheen.png` (512², bezešvé) a `fog.png` (1024², radiální maska krytí od středu k okraji se smoothstep jako ve `specs/weather.md`). Světlé na alfě, klient tónuje `color.weather`. `tools/art/weather_tex.py`.
- **Plochy miniher M2 (do zásoby)**, 25. 11. 2026: `assets/minigames/{karty_stul,kostky,sachy,kulecnik,bowling,hokej,minigolf,stickball,doubledutch}.png` 1080×1920 shora a `karty_rub.png` 512×768 (fiktivní rub Metropole: panorama v medailonu, bez písmen). Lícové strany karet nejsou (index a symboly kreslí klient). `tools/art/minigame_skins.py`.
- **Fotomísta New York**, 25. 11. 2026: `assets/photos/nyc/<id>.png` 1080×1350, 20 výhledů podle spotů `kind: photo`, styl A. V1 (s601–603) měla falešné nápisy na taxících a prázdné billboardy, v2 je bez aut a billboardů v promptu; zbylé malé taxíky mají značky automaticky přebarvené na žlutou.
- **Fotomísta a suvenýry Tokia a Moskvy (cities2)**, 26. 11. 2026: `assets/photos/tokyo/<id>.png` (10, styl D) a `assets/photos/moscow/<id>.png` (8, styl E) 1080×1350 podle spotů `kind: photo`; suvenýry `assets/souvenirs/<id>.png` 512² pro spoty `kind: souvenir` (vějíř, kapslová hračka, kuchyňský nůž; matrjošky, porcelánový šálek, pohlednice bez písma). Tokio přegenerováno dvakrát (stánky s lampiony a cedule se znaky), nakonec pohledy z vody, mostu a trávníku. Zbylé vlajky, lampiony se znaky a falešné popisky ploše přebarveny.
- **Portréty NPC Istanbulu (istanbul-npc)**, 4. 12. 2026: `assets/npc/istanbul/<id>{,_happy,_neutral,_annoyed}.png` 1024² a `<id>_bust.png` 768×1280, 6 postav × 5 souborů = 30, styl a ořez jako gtt-npc-cities, seedy 1401–1406, průhledné pozadí (BiRefNet), 256 barev. `run_board.py` a `run_rmbg.py` berou `--base` (URL ComfyUI); `run_rmbg.py` bez `--comfy-input` nahrává vstup přes `/upload/image`.
- **Textury Istanbulu (styl F)**, 4. 12. 2026: `assets/cities/istanbul/{asphalt,sidewalk,roof}.png` 512² bezešvé procedurálně (`tools/art/proc_tex_istanbul.py`): chladný modrošedý asfalt, šestiúhelníková slonovinová dlažba, terakotové prejzy.
- **Auta, dávka istanbul-cars**, 4. 12. 2026: sedan_ceylan, taxi_ceylan (59×148) a dolmuš van_dolmus (71×212) procedurálně (`tools/art/cars_proc.py`). Taxi: šachovnice a cedule bez nápisu jako ostatní taxi. Dolmuš: hladká střecha, boční okna, cedule bez nápisu, posuvné dveře na pravém boku.
- **Auta, dávka hongkong-cars**, 7. 12. 2026: taxi_hk_red (60×166) a minibus van_hk_minibus (74×247) procedurálně (`tools/art/cars_proc.py`, volby `hk_taxi` a `hk_minibus`). Taxi: stříbrná střecha, cedule bez nápisu, bez šachovnice. Minibus: krémová střecha s poklopy, cedule bez nápisu, dveře na levém boku.
- **Istanbul (styl F), 4. 12. 2026:** 25 pohlednic `assets/postcards/istanbul/<id>.png` 1080×1350 (id z `content/cities/istanbul/landmarks.yaml`), style board `assets/styleboard/istanbul/` (2× křižovatka, 1 pohlednice), 8 fotomíst `assets/photos/istanbul/<id>.png` podle spotů `kind: photo` a 3 suvenýry `assets/souvenirs/<id>.png` 512² (mozaiková lampa, íznický talíř, nazar amulet). Generováno na SPARKu a na L40S stejným modelem a workflow. Opakované potíže: kaligrafie v orámování a vlysech, vlajky, cedulky v bazarech, hieroglyfy na obelisku a dětské kočárky (anglické „strollers“ = chodci → v promptu „pedestrians“). Řešeno opravnými várkami (Rüstem Paşa jako exteriér, bazary jako zátiší) a plochým přebarvením zbytků. Taksim bez pomníku.
- **Portréty NPC Hongkongu (hongkong-npc) a style board H**, 7. 12. 2026: `assets/npc/hongkong/<id>{,_happy,_neutral,_annoyed}.png` 1024² a `<id>_bust.png` 768×1280, 6 postav × 5 souborů = 30, styl a ořez jako gtt-npc-cities, seedy 1701–1706, průhledné pozadí (BiRefNet), 256 barev. Style board `assets/styleboard/hongkong/` (1 křižovatka, 2 pohlednice hodinové věže v TST): styl H, neonová noc nad přístavem, ploché výplně, modrozelená noc, rumělková, nefritová, bambusová žluť, neonová purpurová jen jako akcent (`tools/art/make_hongkong1.py style`). Křižovatka vyšla spíš v nadhledu než kolmo shora, druhá varianta (s21) měla neonové písmeno, nepoužitá.
- **Hongkong (styl H), 7. 12. 2026:** 25 pohlednic `assets/postcards/hongkong/<id>.png` 1080×1350 (id z `content/cities/hongkong/landmarks.yaml`), 8 fotomíst `assets/photos/hongkong/<id>.png` podle spotů `kind: photo` a 3 suvenýry `assets/souvenirs/<id>.png` 512² (nefritový náramek, hliněná konvička, červený papírový lampion). Neonová noc nad přístavem, soumrak, neon jen jako abstraktní kruhy a vlnovky. Opakované potíže: Qwen-Image skoro všude přidává vlajky (červené, i cizí) na střechy, stožáry a lodě a negativní prompt ani výslovné „bare masts“ nepomáhají; dál čínské znaky v neonu, nápis na planetáriu, dětské kočárky („strollers“) a bílé rámečky. Řešeno opravnou várkou a hlavně plochým přebarvením (`post_hongkong.py` umí kromě převládající barvy okolí i přechod shora dolů `vert` a barvu sloupce po řádcích `row`, aby záplata na nebi s přechodem nebyla vidět). Věž s trojúhelníkovou fasádou je bez loga a jména, trajekty bez znaku dopravce.
- **Auta, dávka tokyo-cars**, 4. 12. 2026: mini_momiji, van_kotori (53×120), taxi_kumo (60×166) a skútr micro_suzume (24×62) procedurálně (`tools/art/cars_proc.py`, nové volby `fender_mirrors` a `moped`).
- **Textury Ria (styl G)**, 7. 12. 2026: `assets/cities/rio/{asphalt,sidewalk,roof}.png` 512² bezešvé procedurálně (`tools/art/proc_tex_rio.py`): teplý šedý asfalt, mozaiková dlažba z bílého vápence s tmavými vlnami (vlastní vzor), oranžové koloniální prejzy; `surface/` přes `tools/art/surface_detail.py`.
- **Textury Hongkongu (styl H)**, 7. 12. 2026: `assets/cities/hongkong/{asphalt,sidewalk,roof}.png` 512² bezešvé procedurálně (`tools/art/proc_tex_hongkong.py`) z palety `color.city.hongkong` (asfalt #3E4449, chodník #D3D7CC, střecha #8FA39C): asfalt se dvěma plochými tóny skvrn a kamínky, čtvercová betonová dlažba 8 × 8, ploché betonové střechy se švy a větracími šachtami s tvrdým stínem; `surface/` přes `tools/art/surface_detail.py`.
- **Auta, dávka rio-cars**, 7. 12. 2026: mini_tatu (55×143), van_jangada (62×159) a moto-taxi spec_mototaxi (27×71) procedurálně (`tools/art/cars_proc.py`, nové volby `beetle`, `kombi_bus`, `moto`). Bez znaků značek, cedulí a čísel.
- **Auta, dávka cities8-cars**, 12. 12. 2026: 22 místních vozidel osmi měst procedurálně (`tools/art/cars_proc.py`, nové volby `fins`, `cabrio`, `coco`, `bajaj`, `canvas`, `scooter`, `cabbie`, `decker`, `fips`, `sunroof`, `angkot`, `colectivo`, `roof`, `side`, `plain`). Starší sprity beze změny.
- **Portréty NPC Ria (rio-npc)**, 7. 12. 2026: `assets/npc/rio/<id>{,_happy,_neutral,_annoyed}.png` 1024² a `<id>_bust.png` 768×1280, 6 postav × 5 souborů = 30, styl a ořez jako gtt-npc-cities, seedy 1501–1506, průhledné pozadí (BiRefNet), 256 barev (`tools/art/post_rio.py`). Opraveno se stejným seedem: bust Mayi (odhalené břicho → zastrčený top) a `ray_happy` (za ramenem cedule taxi s nápisem).
- **Rio (styl G), 7. 12. 2026:** 25 pohlednic `assets/postcards/rio/<id>.png` 1080×1350 (id z `content/cities/rio/landmarks.yaml`), style board `assets/styleboard/rio/` (2× křižovatka, 1 pohlednice), 8 fotomíst `assets/photos/rio/<id>.png` podle spotů `kind: photo` a 3 suvenýry `assets/souvenirs/<id>.png` 512² (dřevěný model tramvaje ze Santa Teresy, malovaný tukan, láhev s barevným pískem). Generováno na SPARKu (úlohy 1207-285 a 1207-292). Opakované potíže: vlajky na střechách a stožárech, jméno budovy na průčelí (divadlo, knihovna), znak na Paço Imperial, sambódromo jako fotbalové hřiště, logo a číslo na tramvaji, malá auta ve fotomístech. Řešeno opravnou várkou (s1011, „nothing on the roof“) a plochým přebarvením zbytků (řádkové přebarvení stožárů). Socha na Corcovadu je podle X7 jednobarevná silueta bez detailů (pohlednice i fotomísto).
- **Textury Káhiry, Mexico City a Miami (M30)**, 1. 1. 2027: `assets/cities/{cairo,mexicocity,miami}/{asphalt,sidewalk,roof}.png` 512² bezešvé procedurálně (`tools/art/proc_tex_cairo_mexico_miami.py`): prašný asfalt, vápencová dlažba a omítnuté ploché střechy; světlý popraskaný asfalt, desky cantera s kostkami tezontle a keramické dlaždice; šedý asfalt, betonové desky a bílé membránové střechy; `surface/` přes `tools/art/surface_detail.py`.
- **Káhira (styl V), 1. 1. 2027:** 25 pohlednic `assets/postcards/cairo/<id>.png` 1080×1350 (id z `content/cities/cairo/landmarks.yaml`, hero). S LoRA Lightning stačí v promptu slovo „postcard“ nebo jméno památky a model kreslí titulek a papírový okraj; oprava je prompt jen s popisem výjevu.
- **Mexico City (styl R), 1. 1. 2027:** 25 pohlednic `assets/postcards/mexicocity/<id>.png` 1080×1350 (id z `content/cities/mexicocity/landmarks.yaml`, hero); prompty `tools/art/make_cairo_mexico_miami1.py`.
- **Miami (styl S), 1. 1. 2027:** 25 pohlednic `assets/postcards/miami/<id>.png` 1080×1350 (id z `content/cities/miami/landmarks.yaml`, hero), art deco bez jmen hotelů, Freedom Tower jen jako architektura; prompty `tools/art/make_cairo_mexico_miami1.py`.
- **Portréty NPC Káhiry (M30)**, 1. 1. 2027: `assets/npc/cairo/<id>{,_happy,_neutral,_annoyed}.png` 1024² a `<id>_bust.png` 768×1280, 6 postav × 5 souborů = 30, styl a ořez jako gtt-npc-cities, průhledné pozadí, 256 barev.
- **Portréty NPC Mexico City (M30)**, 1. 1. 2027: `assets/npc/mexicocity/<id>{,_happy,_neutral,_annoyed}.png` 1024² a `<id>_bust.png` 768×1280, 6 postav × 5 souborů = 30, styl a ořez jako gtt-npc-cities, průhledné pozadí, 256 barev.
- **Portréty NPC Miami (M30)**, 1. 1. 2027: `assets/npc/miami/<id>{,_happy,_neutral,_annoyed}.png` 1024² a `<id>_bust.png` 768×1280, 6 postav × 5 souborů = 30, styl a ořez jako gtt-npc-cities, průhledné pozadí, 256 barev.
- **Soul, Bangkok, Sydney, Bombaj (gtt-art7, M30), 1. 1. 2027:** po 25 pohlednicích `assets/postcards/<city>/<id>.png` 1080×1350 (styly U, W, T, Q; Opera v Sydney bez pohlednice podle M24 X7), textury `assets/cities/<city>/{asphalt,sidewalk,roof}.png` a `surface/` (`proc_tex_cities4.py`) a portréty NPC `assets/npc/<city>/` (seedy 4161–4166, 4261–4266, 4361–4366, 4461–4466). Qwen-Image s LoRA Lightning (8 kroků, cfg 2,5; klíče `steps`, `cfg`, `lora` v `run_board.py`) je asi 3× rychlejší než 24 kroků a zákazy v negativním promptu dál fungují. Prompty fotomíst jsou v `make_cities4.py photos`, suvenýry zatím nejsou.
- **Soul, Bangkok, Sydney, Bombaj (gtt-art7, M30), 1. 1. 2027:** po 25 pohlednicích `assets/postcards/<city>/<id>.png` 1080×1350 (styly U, W, T, Q; Opera v Sydney bez pohlednice podle M24 X7), textury `assets/cities/<city>/{asphalt,sidewalk,roof}.png` a `surface/` (`proc_tex_cities4.py`) a portréty NPC `assets/npc/<city>/` (seedy 4161–4166, 4261–4266, 4361–4366, 4461–4466). Qwen-Image s LoRA Lightning (8 kroků, cfg 2,5; klíče `steps`, `cfg`, `lora` v `run_board.py`) je asi 3× rychlejší než 24 kroků a zákazy v negativním promptu dál fungují. Fotomísta: hotovo 7 z 8 v Soulu (chybí `photo_sungnyemun`) a 2 z 8 v Bangkoku (`photo_golden_mount`, `photo_wat_arun_river`); zbytek má prompty v `make_cities4.py photos`, suvenýry zatím nejsou.
- **Fotomísta Káhiry**, 1. 1. 2027: `assets/photos/cairo/<id>.png` 1080×1350, 8 výhledů podle spotů `kind: photo`, styl V.
