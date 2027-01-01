# Citypack – formát balíčku města

**version: 12** · P0 · schéma `tools/citypack/proto/citypack.proto` (`format_version` 1)

## Účel
Jeden balíček města, který čtou oba klienti. Staví ho `citypack` (Go), čte F (`world_engine`) i W.

## Stav (soubory)
`manifest.pb`, `graph.pb`, `chunks/{x}_{y}.pb`, `landmarks.pb`, `spots.pb`, od v3 `trams.pb`
(`specs/trams.md`; starší balíček ho nemá, klient pak bere prázdný graf) – každý gzip protobuf.
Souřadnice: metry lokální rovinné projekce od `origin` (x = Δlon·cos(lat0)·R, y = Δlat·R, y na sever,
R = 6 371 008,8 m), v souborech decimetry `sint32`. Ploché seznamy `x0, y0, x1, y1, …`.

## Pravidla čtení
- `format_version` ≠ 1 → odmítnout balíček.
- Chunk (x, y) pokrývá [x·chunk_m, (x+1)·chunk_m) × [y·chunk_m, (y+1)·chunk_m).
- Budova: prstence za sebou, `ring_ends` = výhradní konce; prstenec 0 vnější (CCW), díry CW;
  `roof` = trojúhelníky do vrcholů všech prstenců; `min_height_m` > 0 = stohovaná část.
- Hrana: `points` včetně obou uzlů; `oneway` 1 = jen from→to, −1 = jen to→from; `kept` = provoz a GPS,
  jinak průjezdná ulička; vrstva v bodě t (0..1) = `layer_from`, pro t ≥ 0,5 `layer_to`.
- Země: `Mesh` = trojúhelníky jednoho druhu (`GroundKind`). `PEDESTRIAN` (v2) = dlažba pěší zóny
  (`specs/zones.md`); klient, který ho nezná, ho kreslí jako `PLAZA`.
- Zábrana (v2): `Chunk.barriers` = lomené čáry sloupků pěších zón ve vrstvě 0 (`specs/zones.md`).
  Starší balíček je nemá; klient bez podpory zón je ignoruje. `format_version` zůstává 1 (pole
  přibyla, nic se neodebralo).
- Terén a příroda (v4): `Manifest.terrain_version`, `z0_m`, `exaggeration`, `terrain_grid_m`,
  `Node.z_dm`, `Edge.z_dm`, `Edge.stairs`, `Chunk.terrain`, `Chunk.shade` (`specs/terrain.md`);
  `Manifest.nature_version`, třídy a jména na `Mesh`, `Chunk.trees`, `Chunk.shore`, `Chunk.labels`,
  `Spot.area_name` (`specs/nature.md`); `Edge.micro_only` a sloupky na koncích uliček
  (`specs/flow.md`); vzdálený prstenec `lod/{x}_{y}.pb` (`Manifest.lods`, `lod_chunks`,
  `lod_grid_m`). Verze 0 nebo chybějící pole = plochý balíček bez přírody, kreslí se jako v3.
  `Manifest.attribution` nese i zdroj výšek a stromů. `format_version` zůstává 1.
- Modely památek (v5): `models.pb` a `Manifest.models_version` (`specs/models.md`). Balíček bez
  nich se kreslí jako v4, klient bez podpory soubor ignoruje; kolize se nemění.
  `Manifest.attribution` nese zdroj modelů.
- Povrchy modelů (v6): `ModelPart.surfaces` (třída plochy CityGML na trojúhelník), role
  `ROLE_SLATE`, `Manifest.models_version` 2 (`specs/models.md` v2). Starší klient pole ignoruje.

- Trajekty (v7): `ferries.pb` (`FerryRoutes`: jméno, lomená čára v dm, hladina `z_dm`), trasy
  lodí jako kulisy (`specs/nature.md` v2 „Lodě“). Balíček bez souboru = žádné lodě; klient bez
  podpory soubor ignoruje.

- Tratě závodů (v8): `races.pb` (`Races`), viz „Tratě“. Balíček bez souboru = město bez závodů;
  klient bez podpory soubor ignoruje.

- Tepny (v9, M30): `Edge.artery` = rychlá silnice s vlastním tempem (`specs/artery.md`). Balíček bez
  pole = žádná tepna, vše jako ve v8. Viz „Tepny“.

## Tepny (v9, v10; Prompts/12 kap. 6)
Zdroj `content/cities/<město>/arteries.yaml` a `frame.geojson`. Čte je jen `citypack -arteries`, který staví
do `build/packs-arteries/<město>` (pracovní data `run/citypack/<město>-arteries`). Od M30 V4 se z něj vydává
(`citypack -arteries publish <město>`); stavba bez `-arteries` se nemění.

- **Rámec** (`frame`) nahradí oblast pro stažení dat, rozsah chunků a `Manifest.area`, `bounds`.
- **Plný detail** (krok `detail`) = centrum (`area.geojson`) ∪ pás `corridor_m` na každou stranu od silnic
  tříd `classes` a silnic jmenovaných ve `fast_names` a `link_names`, oříznuté rámcem. Zůstane jen část
  spojená s centrem; díry menší než `min_hole_km2` se vyplní. Bod leží uvnitř, když je v lichém počtu
  prstenců (vnější i díry).
- **Okruh mimo centrum** (v12): tepny delší než 3 km, kterých se centrum nedotýká, se k němu připojí
  nejlevnější cestou tam a nejlevnější cestou zpět po silnicích aspoň třídy tertiary; ty dostanou pás 150 m.
  `fast_names` a `link_names` platí pro zobrazené i místní jméno silnice.
- **Silnice v pásu:** mimo centrum jen třídy `corridor_road_classes` a nájezdy; ostatní v balíčku nejsou.
- **Rozestup směrů** (v11): jednosměrné tepny se posunou ke svému okraji, aby mezi vozovkami (`lanes` ×
  `lane_width_m`) zbylo `median_m`. Hra kreslí pruhy 2,5krát širší, směry by se jinak překrývaly. Posun se
  podél silnice vyhladí a na napojených silnicích do 250 m zmizí. `lanes` = pruhy jednoho směru.
  S `tunnels_stay` (v12) tunely zůstanou na své ose, když by odsunutý tubus běžel pod vlastním nájezdem (Sydney).
- **Díly pod silnicí** (v11): každý chunk, kterým vede silnice, v balíčku je, i když v něm nic nestojí.
- **`Edge.artery`** = ponechaná hrana třídy z `classes` nebo se jménem ve `fast_names`, ne nájezd. V centru
  jen dálnice a tunely: jeho ulice drží dnešní tempo.
- **Ostrůvky** (v10, `islands`: `id`, `name`, `at` = [lon, lat], `radius_m`): malé oblasti plného detailu se všemi
  ulicemi u tepny, cíle cest a místa srazů. V `spots.pb` jsou na konci jako druh `island`, `id` = `island_<id>`.
- **Řeky** (v10): pojmenovaná řeka nemá v rámci jednu hladinu, každý její díl bere dolní kvartil břehů do
  1 200 m. Vltava tak v rámci Prahy klesá o 12 m jako přes jezy.
- **Strmé silnice** (v10, v12 i na zemi a pro třídu primary): silnice třídy motorway, trunk a primary, které
  výšky nevyjdou do povoleného sklonu, zůstává sjízdná do 20 % (6 m na 30 m); víc jsou schody.
- **Validace** (v10): každý okruh z `rings` (`via` = [lon, lat] po směru hodin) se musí uzavřít oběma směry po
  ponechaných hranách bez schodů, aspoň z 90 % po tepnách; na každý ostrůvek vede cesta ze startu a zpět.
  Meze v rámci (v12): nejvýš 20 vzorků mostů pod tvrdou výškou (víc jen s `low_deck_samples`), jednotlivý
  vzorek vozovky do 15 m od terénu, nejvýš 2 hrany nad sklonem; velká voda beze jména je jen varování.
  Mostovka, která vychází z tunelu, smí být do 200 m od portálu nízko nad ulicí (jen varování).
- **Pozadí:** mimo plný detail nejsou chunky, jen dlaždice `lod/` s hmotami budov, zelení a vodou
  celého rámce.

## Tratě (v8, Prompts/10 kap. 4)
Zdroj `content/cities/<město>/races.yaml` (`schema/races.schema.json`), pořadí v souboru je součást
protokolu (jen přidávat na konec; `metro gen` dá serveru seznam id v tomto pořadí, `City.Races`).
Krok `races` běží po `pack` nad hotovým `graph.pb` a `landmarks.pb` balíčku a zapíše `races.pb`.

**Stavba.** Bod `{a, b}` = uzly, kde se potkají ponechané hrany pojmenované `a` i `b` (start: uzel
s nejmenším indexem; průjezdní bod: kterýkoli z nich, platí ten, ke kterému vede nejlevnější cesta).
Bod-památka = nejbližší ponechaná hrana do `race.via_search_m` od kotvy památky (`landmarks.pb`),
trasa ji musí projet celou v povoleném směru. Úsek = Dijkstra po orientovaných hranách (hrana `i`
ve směru from→to je `2i`, opačně `2i+1`), cena podle `specs/route.md` (`floor` délky segmentů v dm ×
`route.class_cost`), fronta podle (cena, orientovaná hrana), zlepšení jen ostře menší cenou. Jen
ponechané hrany bez `stairs` a `micro_only`, jednosměrky platí, žádná orientovaná hrana použitá dřív
na téže trati, žádná zatáčka na uzlu ostřejší než `race.turn_max_rad` (směr posledního a prvního
nenulového segmentu); poslední úsek zpět na start musí navázat na první hranu kola stejně.

**`Race`.** `edges` = orientované hrany od startovní čáry (`i`, nebo `−i−1` proti směru `points`
hrany), `points` = uzavřená lomená čára kola v dm (poslední bod = první = start), `layers` = vrstva
v každém bodě (`layer_from`, od poloviny délky hrany `layer_to`), `length_dm`, `laps` =
`clamp(round(race.target_m / délka), 1, race.laps_max)`, pokud definice nedá `laps`.
Kontroly (`Checkpoint`: `s_dm`, bod, směr, vrstva): 0 = startovní čára; pak každý uzel trati, kde se
směr od bodu `race.cp_radius_m` před uzlem k uzlu a od uzlu k bodu `race.cp_radius_m` za ním změní
o víc než `race.cp_turn_rad` (ne blíž než `cp_radius_m` k předchozí kontrole ani ke konci kola);
mezera mezi kontrolami (i poslední ke konci kola) delší než `race.cp_every_m` se rovnoměrně doplní.
Rošt `grid`: místo `i` = řada `i / 2` ve vzdálenosti `(řada + 1) · race.grid_row_m` před čárou na
trati, sloupec `i % 2` posunutý o `lane_width_m / 2` vlevo (0) nebo vpravo (1), směr trati. Nájezd
`staging` = bod trati `race.stage_m` před čárou. Otisk `fp` = fnv1a32 nad `edges` (každá hodnota
4 bajty little-endian, dvojkový doplněk).

**Validace** (krok `races` i `validate`; chyba = balíček se nevydá): kolo je uzavřené a navazuje,
délka v pásmu `race.len_m.<druh>`, žádná orientovaná hrana dvakrát, jen ponechané hrany v povoleném
směru, žádná zatáčka nad `race.turn_max_rad` (ani přes start), křížení = uzly projeté víc než jednou
spojené společnými hranami trati: `short` a `grand` 0, `eight` právě 1. Posledních `race.grid_len_m`
před čárou se směr neodchýlí o `race.grid_turn_rad` a hrany tam mají 2 pruhy v jednom směru (u
obousměrné 4) nebo šířku aspoň `race.grid_width_m`. Průjezd autopilotem (`specs/bench.md`, kolo
a 200 m za čárou, 0 `respawns`, 0 vyproštění, 0 pádů do vody) hlídá test W
`web/test/raceTracks.test.ts` nad sestavenými balíčky.

**Náhled.** `races` i `preview` kreslí `run/citypack/<město>/preview/race_<id>.png`: okolí trati,
čára kola (mosty tmavě, tunely oranžově), šipky směru, startovní čára, rošt, nájezd, kontroly
a jména památek. `CITYPACK_RACE_STREETS=1` vypíše ulice trati za sebou.

## Hraniční případy
- Uzel s `border` = silnice opouští oblast, kreslí se uzavírka.
- Chunk z manifestu, který nejde načíst, nesmí zastavit hru (zkusí se znovu po `streaming.retry_s`).

## Vektory
P0 kontrola dekódování: oba klienti musí z `build/packs/nyc` dostat stejné počty uzlů, hran, chunků,
budov a stejný start (D1).
