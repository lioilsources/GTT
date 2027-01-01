# Modely památek

**version: 10** · P2 (vzhled), data v citypacku · plán `Prompts/06-METROPOLE_LANDMARKS3D_PLAN.md` ·
pod-plán `plans/M7_PAMATKY.md` · parita F-085 · bez vektorů

## Účel
Hlavní památky (`hero: true`) mají skutečný tvar: věže, střechy, nádvoří. V pohledech za autem a
z kokpitu (W i F, v9) model, v pohledu shora (W i F) střešní plán. Tvar je jen obraz: kolize, trasy, pravidla a
uložení se nemění, auto dál naráží do půdorysů vrstvy 0 v chuncích. Čísla `content/tuning.yaml` →
`models`, barvy `design/tokens.json` → `color.model`, výběr a zdroj
`content/cities/<id>/models.yaml`.

## Stav (data, `models.pb`)
`Models.models[]`, jeden `Model` na památku (`tools/citypack/proto/citypack.proto`):
- `landmark_id` = `Landmarks.items[].id`; `source` (enum) → řádek atribuce v `Manifest.attribution`.
- `parts[]` = budovy zdroje, každá stojí na terénu sama (`ModelPart`):
  `anchor_x/y` (dm, těžiště půdorysu), `base_z_dm` (herní výška paty), `positions` (x, y, z po
  vrcholech; x, y dm od kotvy, z dm nad patou), `triangles` (CCW zvenku), `roles` (bajt `ModelRole`
  na trojúhelník: materiál), `surfaces` (v2, bajt `ModelSurface` na trojúhelník: třída plochy
  CityGML `WallSurface` → `SURFACE_WALL`, `RoofSurface` → `SURFACE_ROOF`; `GroundSurface` se nekreslí
  a do sítě nejde), `foot` (vrcholy na zemi zdroje), `source_id`.
- `replaces[]` = budovy balíčku (`chunk_x`, `chunk_y`, `index` do `Chunk.buildings`), které
  trojúhelníky modelu při pohledu shora zakrývají aspoň z `models.replace_share` (vzorky po ≤ 1 m),
  a vždy všechny budovy samotné památky (`Building.landmark`).
- `roof_plan[]` = `PlanPoly`: prstence jako `Building` (`points` dm absolutně, `ring_ends`, vnější
  CCW, díry CW), `triangles`, `height_m` (nejvyšší bod střechy nad patou), `shade` 0–3,
  `base_z_dm` části.
- `tris` = součet trojúhelníků.
`Manifest.models_version` = 2 (v1 bez `surfaces` a bez role `slate`); 0 nebo chybějící soubor =
žádné modely. Klient v1 čte balíček v2 dál (nové pole ignoruje, neznámou roli kreslí jako stěnu).
V3 formát nemění (`models_version` zůstává 2): mění pipeline (mosty, převod souřadnic, `towers`,
pořadí částí) a validate. V4 také ne (`models_version` 2): přidává jen `parts` v `models.yaml`.
V5 také ne (`models_version` 2): zdroj PLATEAU (Tokio), výběr LOD, `max_offset_m` a výběr jen
podle `include` (viz „Pipeline“). V6 také ne (`models_version` 2): zdroj `nyc_3d` (New York, výšky
ve stopách) a `drop` v `models.yaml` (viz „Pipeline“). V7 také ne (`models_version` 2): zdroj
`manual` (Moskva, ruční parametrické tvary, viz „Ruční modely“; enum `MODEL_SOURCE_MANUAL` už
v protobufu je) a pravidlo slučování střešního plánu (krok 5). V8 formát ani pipeline
nemění: jen limit `models.max_full` v šikmém pohledu W (3 → 8). V9 formát ani pipeline
nemění: modely kreslí i F ve 3D pohledech (za autem, kokpit; specs/camera.md v2 „Klient F (3D)“)
stejně jako W. Části jsou seřazené podle vzdálenosti kotvy od bodu památky (první je
nejblíž; klient staví sítě s chunkem první části). Část mostu má `source_id` = `bridge:<ID_BUD>`.
V10 (`models_version` 3): `Models.silhouettes[]` (vzdálená silueta, socha na Corcovadu) a
`Models.cableways[]` (lanovka jako kulisa, Cukrová homole), viz níže; `models[]` beze změny.
Klient v9 je ignoruje (nová pole protobufu), balíček v3 tedy čte dál.

## Pravidla
**Pata.** Terén je převýšený (`Manifest.exaggeration`), zdroj ne. Pipeline proto zvedne každý
vrchol části o (`exaggeration` − 1) × výšku roviny proložené zemí zdroje nad patou: reliéf pod
částí je převýšený jako terén, výšky nad zemí zůstávají skutečné. `base_z_dm` = medián
(terén − pata) přes vrcholy země zdroje; vrcholy `foot`, pod kterými je terén níž, se pak sníží
až na terén (z může být záporné), takže žádná stěna nevisí a do svahu se zahrabe jen horní strana.
Bez terénu `base_z_dm` = 0 a pata zůstane rovná.
V4: plocha `GroundSurface`, jejíž nejnižší bod je víc než `models.ground_float_m` nad nejnižší zemí
budovy, je podhled (kabiny Žižkovské věže 70–130 m nad zemí), ne pata: nedává kotvu, rovinu země
ani vrcholy `foot`. Dřív věž stála 58 m pod terénem.

**Výška vrcholu (oba klienti):** `z = base_z + displayHeight(extrusionScale(z_v))` jako u střech
budov, pro `z_v ≤ 0` přímo `base_z + z_v` (`specs/terrain.md` „Jednotná zobrazená výška“).

**Role a barvy (v2).** Každá role má barvu `color.model.<day|night>.<role>` (`wall` omítka,
`roof` taška, `copper` měděná patina, `stone` tmavý pískovec, `glass`, `gold`, `slate` břidlice
nebo olovo), přepis `color.city.<id>.model<Role>` (jen den). V5 první přepisy: Tokio `modelWall`
cihla (nádraží), `modelCopper` rumělka (Sensō-ji), `modelGold` mezinárodní oranžová (Tokijská věž),
`modelGlass` bílá ocel (Skytree); v6 New York `modelWall` indianský vápenec (Empire State, 30 Rockefeller
Plaza, Grand Central), `modelStone` bílý mramor (sv. Patrik), `modelGold` krémová glazovaná terakota
(175 Fifth Avenue), `modelGlass` stříbřitě modré sklo a nerez (One World Trade Center, koruna
Chrysleru); v7 Moskva `modelWall` kremelská červená cihla (Kreml, Vasil Blažený, Historické muzeum),
`modelStone` bílý vápenec a mramor (chrám Krista Spasitele, kokošníky, sloupy Velkého divadla),
`modelCopper` zelené stanové střechy a kupole, `modelGold` zlacené kupole, `modelGlass` krémová
omítka (Velké divadlo, GUM); Istanbul (M9, ruční modely jako Moskva) `modelWall` slonovinový vápenec,
`modelStone` světlý kámen minaretů, `modelCopper` olověná šeď kupolí a kuželů, `modelGold` zlacené
špice, `modelGlass` íznický tyrkys; Rio (M10, ruční modely) `modelWall` bílé vápno a beton, `modelStone` světlý
vápenec lioz, `modelCopper` zelená patina kupole divadla, `modelGold` zlacené koruny, `modelGlass`
modré vitráže katedrály; Hongkong (M11, ruční modely) `modelWall` světlá omítka, `modelStone` světlá žula
(Hodinová věž, stožáry), `modelCopper` zelené kupolky, `modelGold` šampaňské sklo Central Plaza, `modelGlass`
modrošedá skleněná fasáda (věž s trojúhelníkovou fasádou), cihla Hodinové věže a dlaždice Kulturního centra roli `roof`; `roof` se nepřepisuje (barva střešního plánu obou klientů). V4: `wall` teplá světlá omítka
(#EBD6B0) a `copper` sytější patina (#5FA083), aby omítka nebyla bílá a kopule z ní vystoupila. V1 kreslila `wall` barvou `landmark`
palety města, celý model pak byl zelený.
Světlo po trojúhelnících jako u budov: svislá plocha `ambient + (1 − ambient) × max(0, n · slunce)`,
vodorovná `roofLight`, mezi nimi podle sklonu (váha |n_z|).

**Role v pipeline (v2), po pořadí, pozdější vyhrává.** Stěna (`WallSurface`): `wall` → `models.yaml`
`walls` podle id budovy zdroje → `walls` podle id části. Střecha (`RoofSurface`): `roof` →
`roles` podle id budovy → `copper`, je-li část věž („vyznacna vez na strese“, IPR) nebo štíhlá
a vysoká, a místo mědi `towers` podle id budovy (v3: břidlicové špice Týna, mostecké věže; části
IPR nemají `gml:id`) → `roles` podle id části (jen id různé od budovy) → v4 `parts`. Štíhlá a vysoká část: ne instalace
(`BuildingInstallation`), vrchol aspoň `models.copper_min_top_m` nad patou budovy a delší strana
obálky půdorysu části nejvýš `models.copper_slender` × výška části (vrchol − nejnižší bod části).
Stěny věží zůstávají stěnami své budovy (kámen katedrály), měď dostanou jen střechy a špice.

**Části bez id (v4).** Části IPR nemají `gml:id`, proto `models.yaml` `parts: [{at: [lon, lat],
walls: <role>, roof: <role>}]`: položka vybere skupinu (budova nebo část, ne instalace) s nejmenší
obálkou půdorysu, která bod obsahuje, a její stěny dostanou `walls`, střechy `roof` (prázdné =
beze změny); vyhrává nad vším výše. IPR odvozuje stěny od okapů a často je vede pod celou budovou,
proto přepis platí i pro plochy jiných skupin (ne instalací), které celé leží v obálce vybrané
skupiny rozšířené o `models.part_box_slack_m`. Bod mimo všechny skupiny = varování. Použití: Prašná brána jako část
Obecního domu (kámen, břidlice), věž Staroměstské radnice, kopule Národního muzea (měď; na
pravidlo štíhlosti je široká).

**Fasáda (W v2, F v9).** Bez fotografií, procedurálně v enginu (dynamická textura, kreslí se násobením
barvy vrcholu, bílá = beze změny, barvy `color.modelFacade.<day|night>`):
- Stěny `stone`: pole `models.facade_bay_m` široké, `models.facade_storey_m` vysoké; na levém
  okraji pole opěrák (`buttress`), uprostřed lomené (gotické) okno (`window`, kružba `tracery`,
  v noci část oken `lit`), dole římsa (`course`). Souřadnice: u = (x, y) · t / bay, t vodorovná
  tečna stěny (−n_y, n_x)/|n_xy|, v = (z − base_z) / storey (zobrazená výška).
- Stěny ostatních rolí: okenní textura budov (`specs/style.md`), u = (x, y) · t, v = z − base_z
  v metrech jako zdi budov.
- Střechy (každá role): svislé pruhy po spádnici (plechové nebo tašková drážka, `seam`) po
  `models.roof_seam_m`; u = (x, y) · t / (4 × roof_seam_m), pro vodorovnou střechu u = x / (4 ×
  roof_seam_m).
Tři sítě na model (okenní stěny, kamenné stěny, střechy), všechny s materiálem budov (průhlednost
před autem, hloubkový průchod risografu, tunel). Rozpočet: čas snímku p99 v šikmém pohledu na Hrad
nejvýš +10 % proti pohledu bez modelu.

**Šikmý pohled (W; F v9 v pohledech za autem a z kokpitu).** Model se kreslí, když je auto blíž než `models.near_m` k nejbližšímu bodu
střešního plánu; zpátky na půdorysy až za `near_m + hysteresis_m` (bez probliknutí). Naráz nejvýš
`models.max_full` modelů, vyhrají nejbližší. V8: limit 8 místo 3 (v7 nechala na Rudém náměstí
Vasila Blaženého krabicí za GUM, Kremlem a muzeem; na Staroměstském náměstí je do `near_m` sedm
modelů, nejvíc v Praze osm); trojúhelníky hlídá `max_tris` na model, rozpočet času snímku platí dál. Při kresleném modelu se budovy z `replaces` nekreslí
(kolize zůstávají) a nevrhají stín (W; F stíny budov ve 3D nemá); stín vrhají polygony střešního plánu jako hranoly do `height_m`
(stejný postup jako budovy, `specs/style.md` „Vržené stíny“). Síť se staví, když je načtený chunk
s kotvou první části, a uvolní se s ním. Model má materiál budov: zprůhledňuje se mezi kamerou a
autem a jde do hloubkového průchodu risografu jako ony.

**F (v9).** Stejné rozdělení trojúhelníků do tří sítí, souřadnice textur, barvy rolí a světlo jako
W (`modelTriangles` v čisté části `world_engine`, test proti počtům trojúhelníků W na balíčcích);
sítě s hloubkou jako budovy (zprůhlednění mezi kamerou a autem), textury kamene a spár kreslené
procedurálně jako ve W. Síť modelu se staví při vstupu do výběru (nejvýš jedna za snímek, do té
doby budovy z `replaces`) a uvolní se za `near_m + hysteresis_m` + 200 m. Za `near_m` (a v tunelu)
stojí budovy z `replaces` jako půdorysy; střešní plán zůstává jen pohledu shora.

**Pohled shora (W; F po bráně L).** Místo budov z `replaces` se kreslí střešní plán: každý polygon
jako hranol od `base_z` do zobrazené výšky `height_m`, střecha v barvě `roof` × odstín
`0,7 + 0,1 × shade`, stěny `landmark` (beze změny ve v2). Pořadí podle `height_m` (2D klient).

**Odstín** (`shade`): normála střechy `n` proti pevnému světlu (azimut 315°, výška 45°),
`d = n · l`: `d < 0,25` → 0, `< 0,55` → 1, `< 0,85` → 2, jinak 3.

## Pipeline (`citypack models`, po `landmarks`, `pack` doplní `replaces`)
1. Výběr: budovy zdroje, jejichž těžiště země leží v `select.area` (lon, lat) nebo v půdorysu
   budovy památky / do `select.buffer_m` od něj; `include`, `exclude` podle `gml:id`. V5: památka
   bez budovy a bez `select.area` (náměstí, Kaminarimon) smí vybírat jen přes `include`; zdroj se
   čte do `max_offset_m` od bodu památky.
2. Čtení CityGML (Building, BuildingPart, BuildingInstallation; Roof/Wall/GroundSurface; LOD2 i
   LOD3; solidy jsou odkazy a přeskočí se). Souřadnice zdroje → místní metry kvadratickým
   polynomem proloženým PROJ (DuckDB `ST_Transform`) na mřížce 5 × 5 přes obálku souboru
   (reziduum nad 5 cm = chyba). V3: zdroj → EPSG:4326 a pak projekce balíčku (`origin`) jako
   u Overture. V2 převáděla přímo do sférické projekce města: PROJ bez datumu vynechal posun
   S-JTSK → WGS84 a modely Prahy ležely ~117 m na severovýchod (Hrad v balíčku do v3).
   V5 PLATEAU (`source: plateau`): EPSG:6697, JGD2011 zeměpisná **šířka, délka** (v tomto pořadí)
   a výška T.P.; JGD2011 ≈ WGS84 (centimetry), vrcholy se promítají přímo projekcí balíčku, bez
   PROJ a polynomu. Budova nese plochy ve více LOD (PLATEAU: LOD2 všude, LOD3 u několika): zdroj
   určuje jednu (`plateau` LOD2, není-li, nejvyšší; IPR beze změny všechny, má jen LOD3).
   `OuterCeilingSurface` (podhledy střech a bran) se čte jako střecha (`SURFACE_ROOF`; míří dolů,
   do střešního plánu nejde).
   V6 New York (`source: nyc_3d`): NYC OTI (dřív DoITT) 3-D Building Model, CityGML 1.0 LOD2 po
   dodacích oblastech, NAD83 / New York Long Island **ftUS** (EPSG:2263), výšky NAVD88 v **amerických
   stopách**. x, y převádí PROJ jako u IPR (přes EPSG:4326, polynom, jednotka je v definici EPSG:2263);
   z se násobí 1200/3937 (US survey foot → m), jinak by modely byly 3,28× vyšší. Výška NAVD88 se
   bere jen relativně (pata), datum nevadí. Jedna budova na BIN, bez částí (`BuildingPart`).
   V6 `drop` (`models.yaml`, prstence lon, lat): polygon zdroje, jehož průměr vrcholů leží v prstenci,
   vypadne (před čištěním). Budova NYC je jeden objekt bez částí, takže `exclude` nestačí: One World
   Trade Center nese pod týmž BIN 10m stavební objekt ze snímkování 2014. Zeď sdílená s ponechanou
   budovou leží na okraji prstence (průměr vrcholů mimo) a zůstává. U ručního modelu (`manual`) stačí
   jediný vrchol v prstenci: prstence tam drží jen vzdálená protizávaží šikmých tvarů.
3. Čištění: bez podlah a plochy na úrovni paty, svaření na `weld_m`, bez kolineárních vrcholů,
   skupiny (část, instalace) menší než `min_detail_m` pryč.
4. Rozpočet: nad `max_tris` (`models.yaml` výjimka do `max_tris_exception`) zvedá `min_detail_m`
   po `detail_step_m` do `max_detail_m`, pak chyba s počtem navíc.
5. Střešní plán: střechy s normálou nahoru, sloučené po části a odstínu; slučují se jen polygony se
   společnou hranou (ta se zruší, T-spoje se rozdělí), překryvy v jiné výšce zůstanou zvlášť
   (v7: společná hrana musí mít v obou polygonech opačný směr; stejný směr znamená, že jeden leží
   nad druhým – štít sedlové střechy nad fasádou nižšího bloku – a sloučení by dalo rozbitý prstenec); zjednodušené na `plan_simplify_m`; přes `roof_plan_max_polys` hrubší
   odstíny (páry, pak jeden), pak největší polygony.
6. Výstup `models.pb`, náhled `preview/models/<id>.png` (plán shora, šikmo z jihozápadu).

## Ruční modely (v7, `source: manual`)
Pro město bez otevřeného 3D modelu (Moskva: data.mos.ru ani jiný úřední zdroj ho nevydává) popisuje
`models.yaml` památku parametrickými low-poly tvary. Pipeline z nich udělá polygony stejného druhu,
jaké dává čtečka CityGML (`GroundSurface`, `WallSurface`, `RoofSurface` po tvaru), a dál jde
beze změny: svaření, triangulace, pata na terénu, rozpočet, střešní plán, `replaces`, validate.
Klienti se nemění. Nekopírují se cizí 3D modely; rozměry jsou veřejně známé, polohy, půdorysy a
výšky změřené na částech budov OSM v Overture (ODbL jako budovy balíčku, `NOTICE`).
- `manual: {origin: [lon, lat], rot, parts: [{id, shapes: [...]}]}`. Souřadnice tvaru jsou metry
  od `origin` (x na východ, y na sever) v rámu otočeném o `rot` stupňů proti směru hodinových
  ručiček. Každá položka `parts` = jedna `ModelPart` (stojí na terénu sama, „Pata“); tvar nad
  `z` = 0 musí stát na jiném tvaru své části (nic nevisí).
- Půdorys tvaru (jedno z): `from` (id budovy nebo části Overture: vnější prstenec největšího
  polygonu, `simplify` tolerance Douglas–Peucker v m, u hranolu s `holes: true` i dvory), `ring`
  (metry), `size: [w, d]` s `rot` (obdélník), `sides` + `r` s `rot` (pravidelný n-úhelník, první
  vrchol v `rot`); `at` střed, `scale` zmenšení kolem těžiště. Výška od `z` do `z + h` nad patou části.
- Druhy (`kind`): `prism` (svislé stěny, rovná střecha; `top` = komolý), `pyramid` (stanová
  střecha, jehlan, špice; `top` = useknutý), `lathe` (rotační profil po stranách půdorysu: `profile`
  `onion` cibule, `dome` kopule, `helmet` přilba, nebo vlastní `prof` [měřítko, podíl výšky]),
  `gable` a `hip` (obdélník, sedlová a valbová střecha `ridge` m nad `z + h`, hřeben podél delší
  strany, s `across` podél kratší: štít portiku).
- Plochy: stěny `prism`, `gable`, `hip` a štíty → `SURFACE_WALL`; střechy, svahy jehlanu a celý
  `lathe` → `SURFACE_ROOF`; dno tvaru na `z` = 0 → země (pata, kotva, `foot`).
- Role: `walls` (výchozí `wall`), `roof` (výchozí `roof`), `stripes: [role, …]` (jehlan a `lathe`:
  role se střídají po stranách – pruhované kupole Vasila Blaženého). Role tvaru vyhrává nad všemi
  pravidly výše (měď štíhlých částí, `roles`, `walls`, `towers`, `parts`).
- Atribuce: „3D model: hand-built shapes after public dimensions; footprints © OpenStreetMap
  contributors (ODbL) via Overture Maps“.
- Chyby (krok selže): neznámý druh, role nebo profil, chybějící půdorys, `h` ≤ 0, `gable`/`hip`
  bez obdélníku, id `from` mimo surové vrstvy Overture, památka mimo `landmarks.yaml`.

## Vzdálená silueta (v10, `silhouettes`)
Dominanta, která má být vidět z dálky, ne zblízka: socha Krista Spasitele na Corcovadu (Rio,
`plans/M10_RIO.md` X7: „Skutečná, ale jen v dálce“). Věrné proporce (podstavec, roucho, rozpažené
paže, hlava), jedna barva mastku, málo trojúhelníků; žádný detail zblízka, pohlednice zůstává hora.
Kreslí se jen v pohledech za autem a z kokpitu (oba klienti), ne shora a ne v tunelu.
- **Obsah:** `models.yaml` u položky `silhouette: true` a `massif_r_m`; tvar jako ruční model
  (`manual`, jedna část; v10 `bottom: true` u tvaru nad patou přidá jeho spodní plochu, ať jsou
  paže zespodu zavřené). Pipeline ji staví stejně (svaření, triangulace, pata na terénu), ale
  zapíše ji do `Models.silhouettes[]` (`Silhouette`: `landmark_id`, `part` = `ModelPart`, role se
  nečtou), ne do `models[]`: žádný střešní plán, `replaces`, model zblízka ani rozpočet města.
- **Masiv:** mřížka herních výšek terénu (dm) `massif_n × massif_n` s krokem `massif_step_dm`,
  střed v kotvě části, řádky od jihu, ve řádku od západu; `massif_n` = 2 · round(`massif_r_m` /
  `models.silhouette.massif_step_m`) + 1. Krajní vzorky se sníží na nejnižší výšku mřížky (sukně,
  žádná visící hrana). Dva trojúhelníky na buňku (úhlopříčka z jihozápadu na severovýchod).
- **Kdy:** socha vždy (v 3D pohledu, mimo tunel); masiv jen, když je auto vodorovně dál než
  `models.silhouette.massif_min_m` od kotvy (bližší hora je v terénu chunků a vzdáleného prstence).
- **Vtažení (obraz se nemění):** oko `E`, kotva `A` = (anchor_x, anchor_y, base_z) v m,
  `d = |A − E|`, `r` = poloměr masivu k rohu (`√2 · (massif_n − 1) / 2 · massif_step`, 0 když se
  masiv nekreslí), `k = min(1, draw_m / (d + r))` (`models.silhouette.draw_m`, před oblohou W (1 900 m)
  a vzdálenou rovinou obou klientů (W 2 280 m, F 2 400 m): ani zadní okraj masivu za ni nesahá). Každý vrchol `P` sochy i masivu se kreslí v
  `E + (P − E) · k`: stejnolehlost se středem v oku nemění průmět, jen hloubku, takže socha
  i hora 3–5 km daleko se vejdou před vzdálenou rovinu. Výška vrcholu sochy `base_z + z`
  (skutečné metry, bez zobrazovací škály budov), masivu přímo z mřížky.
- **Zvětšení v dálce:** skutečná socha (38 m) je ze 3 km jen pár pixelů; dominanta je ve skutečnosti
  vidět díky bílé barvě proti nebi. Socha se proto zvětší kolem kotvy (x, y i z, proporce stejné)
  o `s = clamp(d / statue_scale_ref_m, 1, statue_scale_max)` (`models.silhouette`), až potom vtažení.
  Zblízka (d ≤ ref) skutečná velikost.
- **Barva:** socha `color.silhouette.<day|night>.statue` (v noci nasvícená), masiv
  `color.silhouette.<day|night>.massif`; světlo po trojúhelnících jako modely. Opar místo mlhy
  scény (ta by ji za `FOG_END` celou zakryla): `h = min(haze_max, fog(d))`, `fog` = mlha šikmého
  pohledu (((d − 500) / 1000)², 0–1), barva = mix(osvětlená, obzor, h); masiv s `massif_haze_max`.
  Hloubkový test i zápis jako budovy, bez zprůhlednění u auta.
- **Rozpočet:** socha nejvýš `models.silhouette.max_tris`, masiv nejvýš 2 · (`massif_n` − 1)²
  (validate: `massif_n` ≤ 41). Jedno vykreslení na siluetu (sloučená síť).
- **Validate:** landmark existuje, `massif_n` liché 3–41, kotva do `max_offset_m` od bodu památky
  (`models.yaml` `max_offset_m` u siluety bez stropu `near_m`: Cukrová homole stojí ~1 km od pohlednice u dolní stanice),
  pata sochy na terénu (`foot_tolerance_m`).
- **Rio:** socha na Corcovadu a Cukrová homole (malá bouda horní stanice lanovky na vrcholu, hlavně
  masiv, aby lanovka z dálky nekončila v prázdném nebi).
- **Viditelnost (Rio, převýšení 2):** socha stojí ~1,4 km nad mořem herně, z Copacabany a Botafoga
  (3–4 km) 20–25° nad obzorem: v kokpitu je v záběru, v pohledu za autem (sklon ~27° dolů, na výšku
  horní okraj ~12° nad obzorem) jen z větší dálky nebo při pohledu z kopce.

## Lanovka (v10, `cableways`)
Kulisa bez nástupu a přesunu: lanovka na Cukrovou homoli (Praia Vermelha → Morro da Urca →
Pão de Açúcar, `plans/M10_RIO.md` X9: „Kulisa teď“). Bez kolizí, bez minimapy, jen 3D pohledy
(za autem, kokpit; shora a v tunelu ne).
- **Obsah:** `models.yaml` `cableways: [{id, stations: [{at: [lon, lat], h}]}]`; pipeline:
  `Cableway` (`id`, `stations` = x, y, z po stanicích v dm, z = herní výška terénu + `h` metrů:
  kotva lana). Úsek = dvě po sobě jdoucí stanice.
- **Lano:** na úseku délky `L` (vodorovně, m) a parametru `u` ∈ [0, 1]: bod = lerp(stanice a, b, u),
  `z(u) = lerp(z_a, z_b, u) − sag_frac · L · 4u(1 − u)`; dvě lana ve vzdálenosti
  `models.cableway.gauge_m` (vlevo a vpravo od směru a → b), každé `segments` hranolů průřezu
  `cable_m` × `cable_m` (kreslí se silnější než skutečné, ať jsou vidět z dálky).
- **Kabinky (deterministicky v čase, stejně v obou klientech):** na úseku `i` (pořadí přes všechny
  lanovky a jejich úseky) dvě kabinky. `run = L / speed_mps`, `w = dwell_s`, `T = 2 · (run + w)`,
  `φ = frac(i · 0,618034) · T`, `τ = (t + φ) mod T` (t = herní čas světa v s jako lodě):
  `τ < w` → `u = 0`; `τ < w + run` → `u = (τ − w) / run`; `τ < 2w + run` → `u = 1`; jinak
  `u = 1 − (τ − 2w − run) / run`. Kabinka A jede po levém laně v `u`, kabinka B po pravém v
  `1 − u` (kyvadlová lanovka: míjejí se uprostřed). Kabinka = kvádr `cabin_length_m` ×
  `cabin_width_m` × `cabin_height_m` delší stranou podél úseku, horní stěna `hanger_m` pod lanem,
  závěs jako tenký hranol `cable_m` k lanu.
- **Stanice:** hranol `station_m` × `station_m` od terénu pod stanicí do kotvy lana.
- **Zvětšení v dálce:** lano 0,6 m a kabinka 5 m jsou ze 2 km pod pixelem. Na úseku s kotvou ve
  vzdálenosti `d` od oka se průřez lana a závěsu a rozměry kabinky násobí
  `s = clamp(d / scale_ref_m, 1, scale_max)` (`models.cableway`); poloha na laně ani rozchod se nemění.
- **Barvy:** `color.cableway.cable`, `cabin`, `station`; světlo po stěnách jako lodě.
- **Výběr:** kreslí se, když je auto vodorovně do `models.cableway.view_m` od nejbližší stanice;
  mimo mlhu scény platí opar jako u siluety (`haze_max`), takže je lanovka vidět i za koncem mlhy,
  vtažení jako u siluety (kotva = první stanice úseku, `r` = vodorovná délka úseku).
- **Validate:** aspoň dvě stanice, každá nad terénem, úsek delší než 50 m, lano (s průvěsem a
  kabinkou) v celé délce nad terénem.

## Mosty (v3)
Most je dopravní stavba, ale model je jen obraz: graf, zóny, kolize a hladina se nemění (Karlův
most zůstává pěší zónou, auto na něj nesmí). Zdroj IPR „Mosty 3D“ (`mosty_shp`, polygonZ v
S-JTSK, jeden řádek na plochu, `ID_BUD` na most; CC BY 4.0 jako 3D model budov, stejná
atribuce), `models.yaml` `bridges: {file, ids}` u památky; věže mostu jsou budovy CityGML
(`include`). Pipeline:
- Plochy bez spolehlivé orientace: vodorovné (|n_z| > 0,9) otočené nahoru a jednou, ostatní
  z obou stran (dva trojúhelníky). Plochy menší než `min_detail_m` ve všech rozměrech pryč.
- Výšky skutečné, bez zobrazovací škály: z = 0 je vrchol mostu, vše ostatní z < 0. Mostovka na
  každém konci (vodorovné plochy do `models.bridge_end_m` od konce podél hlavní osy, nejvýš 2 m
  pod nejvyšší z nich) sedí v mediánu na terénu; mezi konci se posun mění lineárně (smyk, protože
  převýšené břehy se liší). `base_z` = vyšší konec.
- Všechny plochy mostu mají `SURFACE_ROOF` (textura spár, ne okna) a role `walls` / `roles` podle
  `bridge:<ID_BUD>`. Střešní plán z vodorovných ploch.
- `pack`: trojúhelník mostu, pod kterým je vzorek silnice (osa a oba okraje po 1 m, každá hrana
  grafu mimo tunely) v rozsahu od `models.bridge_below_m` pod povrchem silnice do
  `models.bridge_clear_m` nad ním, se zahodí: silnice vyhraje (konec mostovky na ulici, pata
  oblouku nad úzkou uličkou).

**Validate:** rozpočty (památka, město, `city_max_bytes` po gzipu), `roof_plan_max_polys`, indexy a
role v rozsahu, žádný vrchol `foot` nad terénem víc než `foot_tolerance_m` (skutečné metry);
zahrabání (medián) nad toleranci je jen varování, těžiště modelu do
`max_offset_m` od bodu památky (v3: model s mostem nejbližší kotvou části, most je delší; v5
`models.yaml` `max_offset_m` u památky, nejvýš `near_m`: chrámový areál podél osy, Sensō-ji od
brány k hlavní síni 400 m),
atribuce zdroje v manifestu, `replaces` ukazují na budovy. V3: žádný trojúhelník mostu nad
silnicí v rozsahu `bridge_below_m` … `bridge_clear_m` (zakrytí, boj o hloubku).

## Hraniční případy
- Balíček bez `models.pb` nebo `models.enabled: false`: kreslí se půdorysy jako dosud.
- Chunk s budovou z `replaces` ještě není načtený: model se kreslí, skrytí doběhne s chunkem.
- Plochý balíček: `base_z_dm` = 0, pata bez převýšení.
- Teleport: přepnutí model ↔ půdorys proběhne v dalším snímku podle nové polohy.

## Scénář
Tabulka kabinek (v10, `run` = 100 s, `w` = 20 s, `T` = 240 s): úsek 0 (φ = 0): t = 0 → u = 0;
t = 70 → 0,5; t = 125 → 1; t = 180 → 0,6; t = 240 → 0. Úsek 1 (φ = frac(0,618034) · 240 =
148,328 16 s): t = 0 → u = 0,916 718 4 (τ = 148,328 16, zpáteční jízda).
Žádné vektory (P2, vzhled bez pravidel; vektory `vectors/` jsou jen P0). Pravidla rolí a
štíhlosti hlídají tabulkové testy `tools/citypack` (`TestSurfaceRole`, v3 `TestSurfaceRoleTowers`,
mosty `TestBuildBridgePart`, `TestClipBridgeRoads`, v4 `TestBuildPartPartRoles`, `TestBuildPartFloatingGround`), UV a barvy testy W
(`web/test/models.test.ts`). V5: čtečka `TestReadLOD` (výběr LOD, podhled jako střecha). V6: `TestDropPolys`, `TestUSFoot`. V7: `TestManualShapes`, `TestManualGableHip`, `TestManualHoles`,
`TestManualErrors`, `TestRoofPlanOverlapEdge`. V10: `TestSilhouetteMassif`, `TestCablewayStations` (citypack); poloha kabinek
`cabinU` proti tabulce níže v testech obou klientů (W `web/test/cableway.test.ts`, F
`packages/world_engine/test/cableway_test.dart`), vtažení siluety (`k`, průmět beze změny). Ruční kontrola (`plans/verify.yaml`): u Hradu v šikmém pohledu je model,
1 km od něj půdorys, přepnutí bez probliknutí; shora střešní plán.
