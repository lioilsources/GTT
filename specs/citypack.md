# Citypack – formát balíčku města

**version: 7** · P0 · schéma `tools/citypack/proto/citypack.proto` (`format_version` 1)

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

## Hraniční případy
- Uzel s `border` = silnice opouští oblast, kreslí se uzavírka.
- Chunk z manifestu, který nejde načíst, nesmí zastavit hru (zkusí se znovu po `streaming.retry_s`).

## Vektory
P0 kontrola dekódování: oba klienti musí z `build/packs/nyc` dostat stejné počty uzlů, hran, chunků,
budov a stejný start (D1).
