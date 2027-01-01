# Terén – výšky, svahy a skoky

**version: 10** · data P0 (citypack, shodná v obou klientech) · fyzika P1 (±5 %, scénáře
`scenarios/terrain/`) · pohled shora s reliéfem P2 · plán `Prompts/02-METROPOLE_TERRAIN_PLAN.md`,
pod-plán `plans/M5_TEREN_PRIRODA.md` · parita F-070 (svahy a skoky), F-071 (reliéf shora),
F-074 (šikmý pohled, jen W)

## Účel
Město má skutečný reliéf: do kopce auto ztrácí, z kopce nabírá, přes hranu skočí, a hráč to
vidí. Výšky jsou data v citypacku (krok `elevation`, `specs/citypack.md`), fyzika je tato
specifikace, klient se liší jen tím, kolik reliéfu ukáže. Čísla jsou v `content/tuning.yaml` →
`terrain`, `slope_physics`, `camera.topdown`, `camera.chase`. Všechno je přídavné: balíček bez
`manifest.terrain_version` se jezdí naplocho jako dosud (z = 0 všude, žádná síla svahu, žádný
skok).

## Data v balíčku (návrh polí, `.proto` přibude s T0)
Všechny výšky jsou **herní** (po převýšení a omezení sklonu), v decimetrech, relativně k `z0`.

| Zpráva | Pole | Popis |
|---|---|---|
| `Manifest` | `terrain_version` (uint32), `z0_m` (float), `exaggeration` (float) | `terrain_version = 0` nebo chybí = bez výšek |
| `Chunk` | `terrain` (bytes, 33 × 33 × int16 LE, řádky od jihu) | mřížka po `terrain.grid_m` (8 m), okraje sdílené se sousedy |
| `Chunk` | `shade` (bytes, 33 × 33 × uint8) | stínování svahu 0–255 (128 = rovina), slunce az. 315°, výška 45°; sklony herního terénu násobené `terrain.pipeline.shade_strength` (v2: 3,0) |
| `Node` | `z_dm` (sint32) | výška uzlu |
| `Edge` | `z_dm` (repeated sint32, po vrcholech) | hrany s převýšením zhuštěné na úseky ≤ 16 m; `stairs` (bool) = schody, pro auta neprůjezdné |
| pás silnice | `z_dm` u vrcholů | pásy zhuštěné po 8 m |
| `Building` | `base_z_dm` | nejnižší bod terénu pod půdorysem |
| `Ground` (voda) | `z_dm` | hladina |
| `lod/{x}_{y}.pb` | hrubý terén 32 m + hmoty bloků, po 4 × 4 chuncích | jen šikmý pohled |

Převýšení je `terrain.exaggeration` z `tuning.yaml`; město ho smí přepsat v `city.yaml`
`terrain_exaggeration` (Hongkong 1,0: Peak má 550 m a silnice v Mid-Levels stoupají 15–20 %).
Klienti čtou jen `Manifest.exaggeration`, formát se nemění.

Záruky dat (v2–v6, `citypack validate`):
- Terén řídí jen pozemní hrany (ne most, ne tunel, vrstva 0 na obou koncích). Pod mostem, nájezdem
  a v tunelu má terén vlastní tvar, auto tam jede po povrchu hrany (`groundZ` výše). Most, který
  Overture vede ve vrstvě 0 (Mánesův most), je pořád most.
- Most, nájezd a estakáda (netunelová hrana mimo terén) mají spojitou desku: konec hrany má výšku
  svého uzlu, uvnitř hrany žádný skok nad 0,05 m. V jejich půdorysu na zemi neroste strom.
- Hrana na konstrukci u obou konců (vrstva ≥ 1, i bez příznaku mostu: nájezdy Nuselského mostu)
  má sklon `terrain.bridge.max_grade`. Uzel, kde se ponechaná silnice na konstrukci potká jen s
  vedlejšími silnicemi na zemi, zůstává na konstrukci (vedlejší silnice stoupá, deska neklesá).
- Pozemní hrana, která z uzlu mostu pokračuje ve vzduchu (nad terénem o víc než
  `elevated_flag.above_m` aspoň `run_m`), je most (v4; NYC West 38th Street).
- `landmarks.yaml` `deck_height_m` je skutečná výška mostovky nad vodou v metrech; v herní výšce
  se převýší jako terén (v5: Bosporský most 64 m → 128 m, HUD nad úžinou 64 m). Mez platí jen
  tam, kam se mostovka dostane sklonem `terrain.bridge.max_grade` od portálu.
- Nájezd (hrana z vrstvy 0 na konstrukci), jehož pozemní polovina vede přes vodu, je rozdělený
  u břehu (první bod nad vodou, aspoň `terrain.pipeline.bridge_ramp_min_m` od pozemního uzlu):
  krátký nájezd a mostovka na konstrukci u obou konců (v5: Bosporský most, Galatský most).
  Klient tak nad vodou nikdy nejede ve vrstvě 0.
- Pozemní polovina nájezdu (vrstva 0 podle pravidla `t < 0,5`) ořezává budovy jako pozemní
  silnice (v5: strojově rozpoznaný půdorys pod asijským nájezdem Bosporského mostu).
- Pozemní hrana, která do uzlu mostu vede pod conformovaným terénem (terén nad profilem o víc než
  `elevated_flag.buried_m` aspoň `run_m`, typicky když se o buňky mřížky u paty dělí jiná silnice
  v jiné výšce), je také most: auto jede po jejím profilu až k patě, ne po terénu, a na mostovku
  nespadne (v5: Haydarpaşa Köprüsü, Tıbbiye Caddesi 13 m vedle a 10 m výš zvedala terén u paty
  o 2,1 m).
- Terén do poloviny šířky silnice + `trench.margin_m` (2 m) není nad silnicí víc než
  `trench.max_m` (0,3 m), kromě nejvýš `trench.share` vzorků, kde se o buňku mřížky dělí dvě
  silnice v různé výšce (v4).
- Na vozovce ponechané silnice ani v půdorysu mostu či nájezdu nestojí sloupky (`Chunk.barriers`, v4).
- Ve vodě neleží žádný bod mřížky nad hladinou. Výjimka: body, které nese pás pozemní silnice na
  břehu (buňka 8 m nemůže z vozovky spadnout k vodě; hladina je překryje).
- Na vozovce ponechané pozemní silnice čte bilineární terén profil silnice: odchylka ≤ 0,15 m
  aspoň u 99,5 % vzorků, nikde nad 1,0 m (`terrain.pipeline.road_strip`). Výjimky jsou ostré
  zatáčky serpentin, kde se profil ohne uvnitř jedné buňky. Vzorky, jejichž buňku sdílí jiná
  silnice (nebo jiné rameno téže) v jiné výšce, se nepočítají. Dorovnání mřížky k profilu
  (`conform_fit`) nechá být uzel, který sdílejí dvě ramena vracečky (vzorky dál od sebe po hraně
  než 4 úhlopříčky buňky a v jiné výšce): tahání k oběma výškám ho dřív odneslo o 50–76 m
  (v6: Magazine Gap Road nad Kennedy Road).
- Terén pod mostovkou nikdy nestojí nad ní (v6): v pásu mostu, nájezdu a estakády (ne tunelu)
  do poloviny šířky + `trench.margin_m` + úhlopříčky buňky je terén aspoň
  `terrain.pipeline.deck_gap_m` (3 m) pod mostovkou; od paty nájezdu na zemi (uzel s pozemní
  silnicí) ta mezera roste od 0 sklonem `terrain.bridge.max_grade`. Uzly mřížky, které patří
  pozemní silnici (ulice vedle mostovky nebo nad ní), zůstanou. Validate: na ose mostovky terén
  nikde víc než `trench.max_m` nad ní, mimo uzly pozemních silnic. Povrchový model nechává pod
  mostovkami estakády, stromy a opěrné zdi (Hongkong: 645 vzorků mostovek 2–25 m pod terénem,
  po v6 zbývá 549 u pozemních silnic, které uzly mřížky drží).
- Žádná hrana nekříží sama sebe (v6): spirálový nájezd, který Overture kreslí jako jeden segment
  (parkovací rampa v Hung Homu, smyčka pod Peakem, Viaduto Augusto Frederico Schmidt v Riu), se
  rozdělí na tři hrany v třetině a dvou třetinách smyčky mezi oběma průjezdy; prostřední uzly
  dostanou vrstvu konstrukce. Průmět na osu jedné hrany (`groundZ`) jinak skákal mezi průjezdy
  (schod 1,7 m vystřelil auto 250 m nad mostovku).
- **Odbočka z mostu klesá, až když se oddělí (v9).** Nájezd opouští mostovku pod malým úhlem, takže
  auto na jeho ose je prvních pár desítek metrů ještě na vozovce mostu. Když se výšky rozejdou už
  tam, auto zůstane na povrchu mostu a zábradlí ho nepustí. Většina odboček je v pořádku, proto se
  pravidlo týká jen míst z `arteries.yaml` → `forks` (lon, lat), kde auto uvázlo při projetí všech
  ulic (`docs/citypack.md`), a uzlů do 350 m od nich. Dvě ponechané silnice, které vycházejí z uzlu
  do 45° od sebe a aspoň jedna je konstrukce (ne tunel): dokud osa jedné leží na vozovce druhé (do
  poloviny šířky), je nižší z nich nejvýš `terrain.pipeline.fork.tol_m` pod druhou, když se oddělí
  do `within_m`. Na zemi se zvedne jen dálnice nebo rychlostní silnice do
  `bridge.clear_road_m / bridge.max_grade` od paty mostu; nájezd, který na jinou ulici sjede ještě
  pod mostem, zůstane, jak je. Přednost má `max_grade`.
- **Silnice kreslené přes sebe mají jednu výšku (v7).** Silnice jsou v mapě rozšířené, takže se
  souběžné pozemní silnice (obě vozovky bulváru, obslužná ulice podél třídy) kreslí přes sebe.
  Každá měla výšku vyhlazenou jen po své ose: vyšší pak zakryla nižší i s autem (Teherán, Azadi
  Street: auto v 117,7 m pod sousední vozovkou ve 119,7 m). Vzorek pozemní hrany (ne most, tunel
  ani konstrukce), který leží na jiné pozemní hraně (do její poloviny šířky +
  `terrain.pipeline.parallel_roads.margin_m`), se s ní stáhne na společnou výšku s vůlí `tol_m`: dvě
  ponechané silnice napůl, vedlejší k ponechané z 85 %. Dvojice vzdálenější než `max_m` (nábřeží pod zdí,
  terasy na svahu) zůstanou. Poslední slovo má `max_grade`: co sklon nedovolí srovnat, zůstane a
  schody kvůli tomu nevzniknou. Země do `foot_m` od konce mostu, nájezdu nebo tunelu drží svou
  výšku a přizpůsobí se jí druhá silnice (pata rampy by jinak byla skok). Validate: podíl vzorků osy pozemní silnice víc než `over_m` pod
  jinou pozemní silnicí je nejvýš `share`.

Klient, který výšky nepodporuje, nová pole ignoruje (protobuf).

## Výška pod bodem
```
groundZ(x, y, surface):
  surface = terén   → bilineární interpolace v mřížce chunku (dm → m)
  surface = hrana E → průmět bodu na osu E, lineární interpolace mezi jejími vrcholy
```
Auto si drží `surface`. Na most, do tunelu a na estakádu přechází na nájezdu (hrana s přechodem
vrstvy, `specs/drive.md` krok 6) a jede po povrchu hrany, jinak po terénu. Kolizní vrstvy platí
beze změny (v3: viz „Konstrukce“). Mimo načtené chunky `groundZ` = výška nejbližšího uzlu.

## Konstrukce: most, nájezd, estakáda (v3, L-S11)
Dogfooding: přes most se nedalo přejet. Nájezd (`01`/`10`) má podle `specs/drive.md` krok 6
první polovinu ve vrstvě 0, a ta často leží nad řekou. Overture navíc vede řadu mostů celé ve
vrstvě 0. Auto na mostovce pak narazilo do budov, sloupků a stromů pod ní, spadlo do vody pod
ní a bez zábradlí sjelo z boku na terén. Pravidla v3 (`clear` =
`terrain.pipeline.bridge_min_clear_m`, `margin` = `layers.switch_margin_m`, `E` = sledovaná
hrana, `d` = vzdálenost středu auta od její osy):
- **Vrstva auta na konstrukci.** Když je `E` most nebo nájezd (ne pozemní hrana) a sledovaná
  vrstva je 0, auto je na `E` (`d ≤ width/2 + margin` a výška auta `z` není víc než `clear` pod
  `groundZ(E)`; u povrchu pod terénem nejvýš `clear` i nad ním), pak:
  `groundZ(E) > terén + clear` → vrstva +1, `groundZ(E) < terén − clear` → vrstva −1, jinak 0
  (u země, na křižovatce). Vrstva +1 znamená zábradlí, žádné budovy, sloupky, stromy, mobiliář
  ani vodu, jako na mostě. Balíček bez výšek: polovina nájezdu ve vrstvě 0 má vrstvu nájezdu
  (`max`, tunel −1), ale jen když auto na hranu přijelo po grafu (ze sousední hrany), nikdy
  z cesty pod ní.
- **Tunel drží auto (v8).** Dřív měl mělký tunel (povrch nejvýš `clear` pod terénem) a jeho vjezd
  vrstvu 0, takže auto uvnitř narazilo do budovy, která stojí nad tunelem (test jízdy: 51 míst ve
  22 městech). Když je `E` tunel, sledovaná vrstva je 0, auto na hranu přijelo po grafu a je na
  jejím povrchu (jako výše), má vrstvu −1 při `d ≤ width/2` a vzdálenosti aspoň
  `m = min(layers.tunnel_mouth_m, délka / 3)` od obou konců hrany; jednou nastavená vrstva −1 vydrží
  na tunelové hraně až do konce (`d ≤ width/2 + margin`).
- **Povrch jen ve výšce auta.** Z terénu na povrch hrany auto přejde, jen když není víc než
  `clear` pod ním. Na mostovku se tedy dostane jen nájezdem a cesta pod mostem projede ve vrstvě
  0. Pozemní hrana, jejíž profil se od terénu liší o víc než `clear` (chybí příznak mostu, schod
  v datech), se jede po profilu.
- **Sledování hrany s výškou.** Sousední hrana (`specs/drive.md` krok 6) má přednost, když je
  ve výšce auta: `|groundZ(hrana) − g| ≤ clear`, kde `g` je země pod autem. Když taková není,
  platí kterýkoli soused (graf je spojí, schod v datech je malý pád, nikdy zeď). Hrana mimo
  sousedy se bere jen ve výšce auta. Když auto opustí vozovku své hrany (`d > width/2 − margin`)
  a stojí na vozovce jiné hrany ve své výšce, převezme ji: souběžné vozovky a rozvětvení na
  mostovce, bez neviditelné zdi zábradlí.
- **Voda a stromy.** Pád do vody (`specs/nature.md`) ani zásah stromu (`specs/flow.md`)
  nenastane, když auto jede po povrchu hrany (most, nájezd, tunel). Strom se počítá, jen když
  terén u jeho kmene je nejvýš `clear` od země pod autem. Na vozovce mostu nebo nájezdu
  (`d ≤ width/2`) auto nenarazí do sloupků zón (`specs/zones.md`: silnice je průjezdná celou
  šířkou).
- **Vyproštění.** Návrat po stopě na mostovce zůstane na mostovce: hrana pod bodem stopy ve výšce
  auta (`clear`) má přednost před nejbližší pozemní. Přesun na silnici dál hledá jen vrstvu 0.

Testy W: `web/test/bridges.test.ts` (čisté funkce `structureLayer`, `flatStructureLayer`,
`onSurface`, `tunnelHolds`; přejezdy všech mostů všech balíčků z břehu na břeh, cesty pod mosty a sjezd z břehu
do vody na skutečných balíčcích). F: parita F-070 (todo do vystřelení, L3).

## Svah (krok jízdy, po kroku 5 „Pneumatiky“ ve `specs/drive.md`)
Na zemi (`airborne = false`):
```
grad   = (groundZ(x+1, y) − groundZ(x−1, y), groundZ(x, y+1) − groundZ(x, y−1)) / 2   (m/m)
k      = 1 / sqrt(1 + |grad|²)
a_svah = −slope_physics.gravity · slope_physics.slope_force_scale · grad · k     (m/s², vektor)
grip   = grip · k
```
- Síla `m · a_svah` působí v těžišti. Pod `drive.stop_speed_mps` (0,5 m/s) bez plynu se
  neuplatní: stojící auto na svahu drží.
- Automatický plyn (`specs/drive.md` v2 krok 2, „Držení tempa“) bere `a_svah` z tohoto kroku a z kopce
  jeho složku ve směru jízdy ruší (do `drive.cruise_hold_mps2`), takže bez vstupu auto drží
  `speed_mps.cruise`. Síla svahu se tím nemění, mění se jen síla motoru.
- Provoz a hlídky (AI) sílu svahu nepočítají; sledují výšku a do kopce s `grad > 0,08` jedou
  rychlostí × 0,8.

## Skok
Stav auta navíc: `z`, `vz`, `airborne`, `g_prev`. Každý krok **po** vodorovném pohybu:
```
g  = groundZ(poloha, surface)
vg = (g − g_prev) / dt
vz = vz − gravity·dt;  z = z + vz·dt          # karoserie padá volně
když z ≤ g:
    když airborne: dopad = vg − vz             # rychlost dopadu (m/s, kladná)
    z = g;  vz = vg
mezera   = z − g
airborne = mezera > slope_physics.suspension_travel
g_prev   = g
```
- `airborne`: nepůsobí pneumatiky, plyn, brzda, řízení ani síla svahu, jen odpor vzduchu
  (`drive.drag_*`). Úhlová rychlost se zachová.
- Dopad nad `slope_physics.hard_landing` (10 m/s): rychlost × 0,85, otřes kamery 0,3 s. Auto se
  nepoškodí (K4).
- `mezera` řídí oddělení a zmenšení stínu auta (`stín = 1 / (1 + mezera / 4)`).
- Vozidla AI neskáčou (drží `z = g`).
- `dopad` se hlásí při prvním dotyku (`z ≤ g`) poté, co auto bylo `airborne`: příznak `airborne`
  spadne už při `mezera ≤ suspension_travel`, tedy o krok či několik dřív než samotný dotyk.
- Pod `drive.stop_speed_mps` „bez plynu“ (síla svahu se neuplatní) = motor v tom kroku nedává
  žádnou sílu (zrychlení z kroku 2 `drive.md` je 0: ruční brzda na místě, vstup `coast`).
- Při přechodu na jiný `surface` (nájezd) se `g_prev` přepočítá na novém povrchu, aby přechod
  nevytvořil falešné `vg`.
- **Schod mezi povrchy (v8).** Na zemi se při změně povrchu (i po načtení terénu) o
  `δ = g − g_prev`, `|δ| ≤ slope_physics.step_blend_max_m`, posune i `z` o `δ` (žádný pád ani
  `airborne`) a zobrazená výška se vyrovná plynule: `lift −= δ`, každý krok
  `lift = lift · e^(−dt / slope_physics.step_blend_s)`, pod 5 mm 0. Karoserie i kamera se kreslí ve
  výšce `z + lift`; pravidla dál počítají se `z`. Dokud je `|lift| > 0,1 m`, auto na zemi se od ní
  neodlepí (`z = g`, `vz = 0`): strmý terén u paty konstrukce by ho jinak vymrštil. Větší schod dolů je skutečný pád nebo hrana, nahoru se vyrovná každý (v10). Teleport
  dává `lift = 0`.
- **Silnice nad terénem (v10).** Pozemní silnice se kreslí ve své výšce, kdežto mřížka terénu po 8 m pod
  ní může ležet níž (buňku sdílí jiná silnice, svah, zářez). Auto na ní (do poloviny šířky +
  `layers.switch_margin_m`) proto jede po povrchu hrany, jakmile je hrana nad terénem víc než
  `slope_physics.road_follow_m`, a vrátí se na terén pod polovinou té hodnoty. Silnice pod terénem má
  vlastní povrch až od `bridge_min_clear_m`: do té doby auto drží výš kreslená silnice přes ni. Dřív platilo
  `bridge_min_clear_m` oběma směry a auto na rychlostních silnicích poskakovalo o 1,6–2 m.
- **Skok průmětu v zatáčce (v10).** Na vnitřní straně zatáčky přeskočí průmět na osu (`groundZ`) lom, ve
  vlásence rovnou na druhé rameno silnice. Když se výška téže hrany za krok změní o víc než
  `v · dt · slope_physics.edge_max_grade + 2 cm`, platí pravidlo pro schod mezi povrchy (`g_prev` na nové
  výšce), ne rychlost země: auto to dřív vymrštilo až na 6 s do vzduchu.

### Kontrolní hodnoty (akceptace, krok 1/60 s, `gravity` 20, `suspension_travel` 0,5)
| Situace | Výsledek |
|---|---|
| 30 m/s, hrana ze stoupání 15 % do klesání 15 % | 0,77 s a 23 m ve vzduchu, dopad 8,7 m/s |
| 40 m/s, hrana 20 % / 20 % | 1,53 s a 61 m, dopad 15,7 m/s (tvrdý) |
| 15 m/s, hrana 5 % / 5 % | žádný skok (mezera 0,04 m) |
| 30 m/s, schod dolů 5 cm | žádný skok |
| 30 m/s, zvlněná silnice ±0,3 m s periodou 19 m | žádný skok |

Tabulka platí pro čistý model skoku (vodorovná rychlost konstantní, bez odporu). Klient ji
ověřuje unit testem nad samotnou funkcí kroku skoku s tolerancí ±2 %.

## Scénáře P1 (`scenarios/terrain/`, tolerance ±5 %, auto `sedan_regent`)
Plán uvádí `sedan_01`; v repu takové auto není, referenční sedan je `sedan_regent`.
Scénáře běží na syntetické trati (rovina, rampy, hrana), kterou klient postaví z popisu níže,
ne na balíčku města.
1. `downhill_coast` – sjezd 200 m při 10 % bez plynu z 0 m/s: rychlost na konci.
2. `uphill_launch` – rozjezd do kopce 15 % s plným plynem a boostem (v3; 20 m/s je nad `cruise`): čas na 20 m/s.
3. `jump_30_15` a `jump_40_20` – skoky z tabulky: doba letu, délka letu, rychlost dopadu.
4. `hold_20` – stání na svahu 20 % bez plynu 5 s: posun 0 (tolerance 0,05 m).
5. `bridge_7` – přejezd mostu s nájezdy 7 % automatickým plynem do `cruise` (start v `cruise`, v3): rychlost
   na vrcholu a za mostem; z nájezdu dolů ji drží „Držení tempa“.
6. `climb_33` – rozjezd z klidu do kopce 33 % (strop `max_grade.alley`, strmé ulice Ria, `plans/M10_RIO.md`
   bod 11) s plným plynem bez boostu: čas na 10 m/s a rychlost po 20 s (auto vyjede nejprudší úsek).
7. `hold_33` – stání na svahu 33 % bez plynu 5 s: posun 0 (tolerance 0,05 m), auto nesjede z kopce.

**Syntetická trať:** balíček s `terrain_version` 1, `chunk_m` 256, `exaggeration` 1, `z0` 0;
silnice podél osy x (y = 0), `primary`, 2 pruhy, obousměrná, `kept`, šířka 20 m. Terén všech
chunků x −3…2, y −1…0 je profil `z(x)` (stejný pro každé y, vzorky po 8 m). Hrany mají body po
16 m a výšky lineárně mezi uzly. Pozemní trať: uzly po 64 m od −512 do 512 m ve výšce profilu,
všechny ve vrstvě 0. Bez budov, mobiliáře a provozu (`solid = false`), krok `drive.step_hz`.
Start = (x, 0), natočení 0 (na východ), rychlost ve směru jízdy; vstupy podle souboru scénáře
(`throttle`, `steer`, `brake`, `boost` a `coast` od času `t`; `coast` = motor vypnutý: žádný automatický
plyn ani brzdění motorem). Testy W: `web/test/terrainScenarios.test.ts`.

| scénář | profil `z(x)` / trať | start x, rychlost | délka | metriky |
|---|---|---|---|---|
| `downhill_coast` | −0,1·x | −100, 0,5 m/s (= `stop_speed`, z klidu by auto drželo) | do x = 100 | `end_speed_mps`, `time_s` při x ≥ 100 |
| `uphill_launch` | 0,15·x | −100, 0 | 30 s | `t_20_mps_s` = čas, kdy rychlost ≥ 20 |
| `jump_30_15` | 0,15·x pro x < 0, jinak −0,15·x | −2, 30,3 m/s | 3 s | `takeoff_mps` (rychlost v 1. kroku `airborne`), `air_s` (součet kroků `airborne`), `air_m` (dráha v nich), `landing_mps` (`dopad`) |
| `jump_40_20` | 0,2 / −0,2 | −2, 40,4 m/s | 3 s | jako výše + `after_mps` (rychlost na konci) |
| `hold_20` | 0,2·x | 0, 0 | 5 s | `drift_m` = vzdálenost od startu |
| `climb_33` | 0,33·x | −150, 0 | 20 s | `t_10_mps_s` = čas, kdy rychlost ≥ 10; `v_end_mps` = rychlost na konci |
| `hold_33` | 0,33·x | 0, 0 | 5 s | `drift_m` = vzdálenost od startu |
| `bridge_7` | terén 0; uzly (−400, 0) (−100, 0) (0, 7) (100, 7) (200, 0) (500, 0), hrany ve vrstvách 0→0, 0→1 most, 1→1 most, 1→0 most, 0→0 | −300, `speed_mps.cruise` | 50 s (v3; 30 s nestačí na x = 300 v městském tempu) | `v_at_m100_mps`, `v_at_0_mps`, `v_at_100_mps`, `v_at_200_mps`, `v_at_300_mps` = rychlost při prvním x ≥ −100, 0, 100, 200, 300 |

Kontrolní tabulka skoků platí pro čistý model; skutečné auto ve scénářích ztrácí ve vzduchu
rychlost odporem (`drag_*`), proto je let o několik procent kratší (40 m/s: délka −10 %).

Hodnoty nahraje vedoucí klient (web), druhý je musí trefit (DUALSTACK 5.5).

## Jednotná zobrazená výška a kamera shora
Každý bod světa má zobrazenou výšku `z`: terén svou herní výšku, střecha `base_z + zobrazená výška
budovy`. Kamera shora je kolmo nad autem ve výšce `z_ref + H`, `z_ref` = výška země pod autem
vyhlazená exponenciálně (rate 2/s), `H = camera.topdown.height_m`.
- **W** staví sítě ve skutečné zobrazené výšce.
- **F** promítá každý bod: `s = H / (H − (z − z_ref))`, `p' = VP + (p − VP) · s`, kde `VP` je
  bod pod kamerou; `z − z_ref` se ořízne na `[−2H, 0,8H]`. Pro budovu na rovině dává vzorec
  totéž co dosavadní extruze.
- Kontrola: kopec o 30 m výš ve vzdálenosti 100 m se posune o 13,6 m od středu (H = 250).

### Nápovědy reliéfu shora (oba klienti)
- stínování z `shade` násobí barvu terénu i silnic (`c × (0,75 + 0,5 × shade / 255)`)
- šipky na vozovce u úseků se sklonem nad 8 %, mířící do kopce (barva `marking`, každých 24 m)
- stín auta se při skoku oddělí a zmenší (viz Skok)
- HUD: sklon v % (zaokrouhlený, jen nad 2 %) a nadmořská výška `z0 + z / exaggeration` v m
- krátké oddálení kamery (× 1,15 na 0,4 s) na hraně (začátek `airborne`) a při tvrdém dopadu

## Šikmý pohled (jen W, P2)
Kamera `camera.chase`: `distance_m` za autem, `height_m` nad ním, míří `look_ahead_m` před auto,
`fov_deg`. Plynulé dotáčení za autem, budovy mezi kamerou a autem zprůhlední (alfa 0,3). Vzdálený
prstenec do 1,5 km z `lod/`, mlha, obloha, slunce shodné se stínováním. Přepínač v nastavení a
gestem (dvojí klepnutí dvěma prsty); výchozí je pohled shora (K1 = A). Rozpočet navíc nejvýš
40 draw calls a 60 tisíc trojúhelníků.

### Upřesnění T2 (klient W, F-074)
- **Kamera:** směr za autem se vyhlazuje jako shora (`camera.heading_follow_rate`, při couvání se
  nedotáčí); kamera stojí `distance_m` za autem ve výšce `z_ref + height_m` (nejméně 4 m nad zemí
  pod sebou), cíl je `look_ahead_m` před autem ve výšce `z_ref`. `fov_deg` platí pro kratší stranu
  obrazovky (na výšku vodorovně); na šířku platí hodnoty `*_landscape_*` (`specs/camera.md` v5). Oddálení na hraně a při tvrdém dopadu násobí `distance_m` i
  `height_m`, třes posouvá kameru i cíl.
- **Blízko a daleko:** načtený chunk se zblízka (terén, zem, budovy, silnice) kreslí jen do 300 m od
  auta (nejbližší bod chunku); dál ho kreslí prstenec. Provoz a chodci se drží do 300 m, popisky a
  ikony nad světem (ulice, stanice, budky, trasa GPS) se kreslí jen do 300 m od auta.
- **Zprůhlednění:** fragment budovy, mostovky, koruny nebo kmene, který je blíž kameře než auto,
  nejvýš 6 m od úsečky kamera–auto (auto = 1 m nad svou základnou) a výš než polovina auta, se kreslí
  rastrem 4 × 4 s pokrytím 0,3 (alfa 0,3 bez řazení průhledných ploch); stejně i v hloubkovém
  průchodu risografu, aby auto bylo vidět. Mostovka pod autem zůstává plná.
- **Prstenec:** dlaždice `lod/`, jejichž obdélník zasahuje do 1,5 km od auta, jedna síť a jeden
  draw call na dlaždici; maska chunků v shaderu ji skryje pod chunky kreslenými zblízka. Terén z
  mřížky 33 × 33 v barvě `land` × stínování ze sklonu mřížky se sluncem jako `shade` (az. 315°, výška
  45°); hmoty bloků od `base_z` do zobrazené výšky budovy (`extrusion`) v barvách fasád; `wood` a
  `parkland` jako zelené hmoty `color.green.wood` / `color.green.parkland` do zobrazené `height_m`;
  voda jako jedna plocha v barvě třídy ve výšce `z_dm` + 0,3 m, vzorky mřížky pod vodou nejvýš
  hladina − `terrain.pipeline.underwater_m` (jako zblízka).
- **Stromy:** kmeny se v šikmém pohledu kreslí jako sloupky od země ke koruně do 150 m od auta
  (tvar kmene a koruny a stromy u oka: `specs/camera.md` v3 „Stromy v 3D pohledech“).
- **Mlha a obloha:** mlha jen na prstenci a vodní ploše, podíl `((d − 0,5 km) / 1 km)²` oříznutý
  do 0–1, barva `color.world.sky.horizon` (v noci `nightHorizon`); obloha přechodem od horizontu k
  `color.world.sky.zenith` (`nightZenith`). Shora mlha ani obloha nejsou. **Ve dne ve městech
  s vlastním ovzduším platí `specs/citylook.md`** (barvy města, opar přes celý svět, závoj i shora).
- **Přepínač:** kulaté tlačítko v HUD, dvojí klepnutí dvěma prsty (druhé do 0,35 s)
  a aplikace Nastavení v telefonu (`cameraTopdown` / `cameraChase`). Přepnutí za jízdy je okamžité,
  dlaždice prstence se načítají na pozadí a staví po jedné za snímek. Volba se pamatuje jen ve W v
  `localStorage` (`metro:camera`); uložení hry (`specs/save.md`, P0) se nemění. Ladění `?camera=chase`.
  Během záběru Foťáku (`specs/photo.md`) se kreslí shora.
  Další pohledy (výš, z kokpitu) a jejich cyklus přepínání popisuje `specs/camera.md`.

## Hraniční případy
- Balíček bez výšek: `groundZ = 0`, `grad = 0`, nikdy `airborne`; vše jako před v1 kromě vrstvy
  na nájezdu (v3, „Konstrukce“).
- Hrana `stairs`: pro auta zeď (jako budova ve vrstvě 0), chodci po ní chodí.
- Teleport (metro, vyproštění, přesun města): `z = g`, `vz = 0`, `airborne = false`.
- Chunk se načte pod letícím autem: `g` skočí, auto dosedne podle pravidla `z ≤ g`.
- Ruční brzda ve vzduchu nemá účinek.
