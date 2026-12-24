# METROPOLE_CITYLOOK_PLAN.md

**Stav:** nový milník **M29 – Tvář města**. Doplňuje plány 00–10; kde se liší, platí tento. Odpovědi Ol1na z 24. 12. jsou zapracované (kap. 13).
**Datum:** 2026-12-24
**Pro:** kódovací model (Opus, střední effort). **OVĚŘ** = ověř v kódu nebo měřením, než na tom postavíš kód. Kapitola 13: odpovědi Ol1na. Uzavřená rozhodnutí starších plánů neotvírej (hlavně styly A–W ze `specs/style.md`, R7, R9, R10 a pravidla výkonu); jedinou výjimku tvoří T10.

---

## 1. Zadání Ol1na (2026-12-24)

- Města jsou si podobná jako vejce vejci, hlavně proto, že všechny budovy mají stejné „panelákové“ textury.
- Nahradit je vzhledem typickým pro dané město: **textury budov, barvy a „barva ovzduší“**. Města v těch zemích mají úplně jiný pocit a má to být znát.
- Čím dalším odlišit Sydney od Bombaje a Jakartu od Miami a Havany?
- Připravit **rozdílový look pro všechna města, která jsou teď v appce** (22 měst z `metro.yaml` → `bundle_cities`).
- **Odpovědi Ol1na (2026-12-24):** fasády a střechy jako **malované obrázky z generátoru**, ne kreslené kódem; kvetoucí stromy ano; Moskva má místo deště padající sníh, bez sněhové pokrývky; neformální zástavba ke vzhledu patří; pilot na pěti městech, zbytek až po Ol1nově pohledu.

## 2. Co je dnes všude stejné (zjištěno v kódu)

| Věc | Dnes | Kde |
|---|---|---|
| Okna na stěnách | **jedna** procedurální textura pro všechny budovy všech měst: mřížka 4 × 4 stejných oken, buňka 4 × 3,2 m | `web/src/render/textures.ts`, `packages/world_engine/lib/src/textures.dart`, barvy `color.facade` |
| Barva stěny | `facades[wall_seed mod len]`: kterákoli barva palety na kterékoli budově (růžová omítka i na věži) | `specs/world.md` „Stěny“ |
| Střechy | plochá deska, jedna barva `roof` a světlý okraj; žádné sklony ani vybavení | `specs/style.md` v2 |
| Obloha a mlha v dálce | `color.world.sky` společné | `specs/terrain.md` „Mlha a obloha“ |
| Světlo | `light.day` společné (směr slunce, `ambient`, `roofLight`); délka stínu `style.shadow_ratio` společná | `design/tokens.json`, `content/tuning.yaml` |
| Noc | `color.world.night` a `color.facade.night*` společné, skin města se v noci nekreslí | `specs/world.md` „Den a noc“ |
| Počasí | stejné váhy jasno 6 / déšť 3 / mlha 2 a stejný vzhled ve všech městech | `content/tuning.yaml` → `weather` |
| Stromy | jeden tvar koruny a společné barvy `color.green` | `specs/nature.md`, `specs/camera.md` „Stromy v 3D pohledech“ |

Odlišné už je: paleta `color.city.<id>` (země, voda, silnice, 5–6 barev fasád, střecha, stíny), textury povrchů (`surface`), místní auta, tramvaje, modely památek. To zůstává a staví se na tom.

## 3. Rozhodnutí

| # | Rozhodnutí | Proč |
|---|---|---|
| T1 | **Stávající palety a styly A–W zůstávají základ.** Plán přidává vrstvy nad ně a plní sliby „vlastní efekt až s vyšší verzí“ ze `specs/style.md`. | Uzavřená rozhodnutí; palety prošly výběrem Ol1na. |
| T2 | **Fasády a střechy jsou malované obrázky z generátoru** (rozhodnutí Ol1na), vyráběné stejnou cestou jako dosavadní grafika (kap. 4.9). Oba klienti načítají tytéž soubory. Město nebo druh budovy bez obrázku má dnešní texturu oken. | Ol1n chce malovaný vzhled, ne plochý vzor z kódu. Stejné soubory = F a W se nemůžou rozejít. |
| T3 | **Formát map města (`citypack`) se nemění.** Druh budovy počítá klient čistou funkcí z výšky, plochy půdorysu, čtvrti a `wall_seed`. Obrázky jdou do balíčku města ke stažení stejně jako dnes povrchy (`specs/cities.md`), města tedy dostanou novou verzi balíčku. | Přepečení map 22 měst by blokovalo všechno ostatní; přidání obrázků do balíčku je zavedený postup. |
| T4 | **Pořadí podle toho, co je kde vidět** (kap. 4.1): shora dělají město střechy, stromy, stíny a ovzduší; stěny rozhodují Za autem a z Kokpitu. | Hlavní pohled je shora; stěny tam zabírají málo. |
| T5 | **Směr slunce se nemění.** Po městech se mění délka a barva stínů, kontrast a teplota světla. | Azimut 315° je upečený ve stínování terénu a střech modelů (`specs/terrain.md`, `specs/models.md`). |
| T6 | **Ovzduší = obloha a opar v dálce (3D), závoj a nádech (všechny pohledy), světlo.** Jeden průchod sdílený s počasím. | „Barva ovzduší“ ze zadání; shora dnes mlha ani obloha nejsou. |
| T7 | **Noc po městech:** společná noční paleta × nádech města, vlastní podíl a barvy svítících oken, barva lamp, neon. | Havana je v noci tmavá, Hongkong svítí. |
| T8 | **Podnebí beze změny pravidel P0:** druhy zůstávají `clear`, `rain`, `fog`; po městech se mění váhy (vstup `config`) a **vzhled druhu** (mrholení, lijavec, sníh; mořská mlha, smog, prach). Přilnavost a vektory se nemění. | `vectors/weather.json` zůstane platný. |
| T9 | **Stromy: tvar koruny a příměsi po městech** se losují z bitů stromu v balíčku; kolize a umístění se nemění. | Palma nebo pinie je shora poznat hned. |
| T10 | **Kvetoucí koruny** (růžová, fialová, žlutá, červená) smí mít nejvýš `look.blossom_max` (20 %) stromů města. Plochy parků zůstávají ve společné zelené. | Mění pravidlo `specs/nature.md`, že barvy zeleně jsou všude stejné; Ol1n souhlasil (kap. 13). |
| T11 | **Nejdřív pilot na pěti městech**, která Ol1n jmenoval: Sydney, Bombaj, Jakarta, Miami, Havana. Srovnávací tabule → Ol1nův style check → zbylých 17. Ovzduší (K1) jde hned pro všech 22, je levné. | Zavedený postup style checku; zadání obrázků se po pilotu změní. |
| T12 | **Každá vrstva jde vypnout** (`look.enabled`, `look.<vrstva>.cities.<id>`, úrovně `quality`). Vypnuto = přesně dnešní obraz. | Ladění, slabá zařízení, návrat při potížích. |
| T13 | **Žádné nápisy, číslice, loga ani značky** na ničem (R10). Cedule a tabule jsou jen barevné plochy. Žádné postavy na výzdobě, žádné napodobování domorodého umění, žádné náboženské symboly mimo modely památek, které ve hře už jsou. | R10 a poznámky u stylů T, W. |
| T14 | **Neformální zástavba je materiál a barva** (holá cihla, vlnitý plech, plachta), bez karikatury a bez lidí. | Patří k tváři města; Ol1n souhlasil (kap. 13). |
| T15 | Čísla v `content/tuning.yaml` → `look`, barvy v `design/tokens.json` → `color.city.<id>`, texty v `i18n/`, popis vzhledu města v `content/looks.yaml`, obrázky v `assets/cities/<id>/`. Kód až po `specs/citylook.md`. | Invarianty repa. |

## 4. Vrstvy vzhledu

### 4.1 Kde je co vidět

| Vrstva | Shora (hlavní pohled) | Za autem, Kokpit |
|---|---|---|
| Střechy: materiál, sklon, vybavení | **hlavní** | málo |
| Stromy: tvar a barva | **hlavní** | ano |
| Ovzduší: závoj, nádech, stíny | **ano** | **hlavní** (obloha, opar) |
| Stěny: okna, přízemí, koruna | okraje vysokých domů | **hlavní** |
| Noc, počasí | ano | ano |
| Ptáci, pára, dráty, cedule | ano | ano |

### 4.2 Fasády

**Rodiny.** Dvanáct rodin stěn; město si vybere 3–5. Rodina je zadání pro obrázek (co má na stěně být), ne kód. Dnešní textura oken zůstává jako záloha pro město nebo druh budovy bez obrázku.

| id | Rodina | Hlavní prvky |
|---|---|---|
| `glass` | skleněná věž | mřížka příček, pásy parapetů, barva skla |
| `slab` | bytový dům s balkony | průběžné balkony nebo lodžie, klimatizace, prádlo, markýzy, rostliny |
| `panel` | panelový dům | spáry panelů, lodžie |
| `stucco` | štukový blok 4–7 pater | vysoká okna v šambránách, římsy, okenice, kované balkony, mansarda |
| `brick` | cihlový dům | vazba cihel, dělená okna, požární schodiště, arkýře |
| `shophouse` | úzký obchodní dům | úzká pole, přízemí s roletou a markýzou, klece, barevné tabule bez textu |
| `arcade` | dům s podloubím nebo verandou | sloupy či oblouky v přízemí, vysoké dveře s lamelami, balkony |
| `deco` | art deco | vodorovné pásy, „obočí“ nad okny, svislé ploutve, kruhová okna, stupňovitá atika |
| `plane` | hladké barevné stěny | velké plochy barvy, málo malých oken; varianty holá cihla a cihla ve skeletu |
| `timber` | dřevo a omítka | tmavé trámy, bílá omítka, arkýře, okap s taškami |
| `stone` | kámen s oblouky | kvádry, pruhy kamene, obloukové otvory, mřížované arkýře |
| `sheet` | plech a hala | vlnitý plech v barevných polích, vrata; i sklady a haly kdekoli |

**Tři pásy stěny.** Stěna stojící na zemi (`min_height = 0`) má **přízemí** (`ground_m`, výlohy, podloubí, rustika), **tělo** (pole `bay_m` × patro `storey_m`, opakuje se) a **korunu** (`crown_m`, římsa, atika, mansarda). Budova nižší než `ground_m + storey_m + crown_m` má jen tělo. Části budov nad zemí (`min_height > 0`) mají tělo a korunu. Každý archetyp má tři obrázky: `body` (opakuje se oběma směry; 4 pole × 4 patra, aby opakování nebilo do očí), `ground` a `crown` (opakují se jen vodorovně).

**Barva stěny.** Archetyp má jeden ze dvou režimů. `tint: none` (cihla, kámen, sklo, plech, dřevo): obrázek se kreslí ve vlastních barvách, jen × osvětlení stěny a jitter budovy. `tint: wall` (omítka): obrázek je namalovaný na neutrální světlé zdi a nástroj `tools/art/facade_layers.py` z něj udělá vrstvu `base` (jas zdi, násobí barvu z palety jako dnes) a vrstvu `accent` (okenice, rámy, markýzy a jiné barevné prvky s vlastní barvou a alfou, podle sytosti pixelu). Jeden obrázek tak slouží všem barvám fasád města. **OVĚŘ** na vzorku v K0, že dělení podle sytosti dává čisté masky; když ne, `tint: wall` se nepoužije a omítkový archetyp dostane 2–3 obrázky v barvách palety. V noci samostatný obrázek `body_night` (kap. 4.5).

**Výběr druhu budovy** (čistá funkce, stejná ve F i W, test se sdílenými příklady):

```
a      = plocha vnějšího prstence půdorysu (m²), h = height_m
třída  = hall, když a ≥ look.hall_area_m2 a h ≤ look.hall_max_h_m
         jinak low (h < look.low_m) | mid | high (h ≥ look.high_m)
okruh  = archetypy čtvrti, ve které leží střed půdorysu (manifest.districts), když je `looks.yaml` má;
         jinak archetypy města
výběr  = vážený los (`weight`) mezi archetypy okruhu s danou třídou, číslo (wall_seed >> 24) & 255
barva  = barvy archetypu [wall_seed mod počet]       (dnes: celá paleta `facades`)
```
Památky (`landmark > 0`) a modely se nemění. Jitter a posun `u` berou dál bity 8–23. **OVĚŘ**, že vzdálený prstenec `lod/` bere barvu stejnou funkcí (bez textur), jinak budovy při přiblížení změní barvu.

**Technika (doporučení; rozhodne měření v K0).**
- W (jedna síť budov pro všechny pohledy, dnes `StandardMaterial`): vlastní shader s polem textur nebo atlasem, index vrstvy ve vrcholu.
- F 3D (`packages/world_engine/shaders/world.frag`): totéž. **OVĚŘ**, jestli Flutter GPU umí pole textur; jinak atlas s ručním opakováním a okrajem proti prosakování.
- F shora (`canvas.drawVertices` s `ImageShader`, budovy řazené odzadu): jeden shader na tah. **OVĚŘ** `FragmentShader` na `drawVertices`. Záloha: shora jedna textura těla (nejčastější rodina města) bez pásů; pásy a víc rodin jen ve 3D.
- Nejmenší přijatelný výsledek: W vše; F 3D vše; F shora aspoň jedna textura těla na město a celé střechy.
- Obrázky se načítají z balíčku města. Dokud nejsou načtené nebo chybí v `assets/index.json`, kreslí se dnešní textura.

### 4.3 Střechy

**Materiály:** `tar` (asfaltový pás), `concrete` (světlý beton), `paint` (natřená: zelená, bílá, rudohnědá), `tile` (tašky: pálené, šedé, tmavé, glazované, břidlice), `seam` (falcovaný plech, zinek), `corrugated` (vlnitý plech: stříbrný, rezavý, barevný), záplaty `tarp` (plachty). Každý materiál je bezešvý obrázek shora v plných barvách (dnes je střecha barva palety × šedá mapa detailu); jitter budovy a `roofLight` se násobí dál. Materiál se losuje jako druh budovy (třída + váhy v `looks.yaml`).

**Sedlová střecha jako stínování.** Bez nové geometrie: `tile`, `seam` a `corrugated` dostanou na budově s jednoduchým půdorysem stínování přes hřeben, které se násobí na obrázek: strana ke slunci × `look.ridge_light`, odvrácená × `look.ridge_dark`. Podmínky: žádné dvory, plocha ÷ plocha opsaného orientovaného obdélníku ≥ `look.ridge_fill` (0,8), kratší strana ≤ `look.ridge_max_m` (16 m). UV střechy je pak orientované podle delší strany: `u` napříč (0 = okap, 0,5 = hřeben, 1 = okap), `v` podél v metrech. Ostatní budovy mají materiál bez hřebene ve světovém UV jako dnes.

**Vybavení.** Malované obrázky shora s průhledným pozadím (jako sprity aut), ležící na střeše, společný atlas `assets/roofs/items/`: `tank` (nádrž: dřevěná, černá, modrá, oranžová, žlutá), `ac`, `dish` (satelit), `cooler` (chladič vzduchu), `solar`, `pool`, `chimney` (řada komínků), `antenna`, `plants`, `laundry`, `loft` (holubník), `skylight`. Umístění seedem budovy uvnitř půdorysu zmenšeného o `look.roof_inset_m`, počet podle plochy, strop `look.roof_items_building` a `look.roof_items_chunk`. Památky a modely nic nedostanou.

### 4.4 Ovzduší a světlo

Barvy `color.city.<id>.{skyZenith, skyHorizon, haze, tint, sun}`, čísla `look.air.<id>`.
- **Obloha (3D):** přechod `skyHorizon` → `skyZenith` místo `color.world.sky`.
- **Opar (3D):** mlha barvou `haze` nejen na prstenci, ale i na blízkém světě: začátek `lerp(500, 120, haze_k)` m, plná v `lerp(1500, 600, haze_k)` m, nejvýš `look.haze_max` (0,85). `haze_k = 0` dá dnešní obraz. **OVĚŘ** cenu mlhy na blízkých sítích v obou klientech.
- **Závoj a nádech (všechny pohledy):** přes svět a auta, pod HUD. Závoj barvou `haze`: uprostřed 0, na okraji `veil` (nejvýš 0,25), průběh jako mlha počasí. Nádech: násobení barvou `tint` silou `tint_k` (nejvýš 0,10, aby voda a parky zůstaly poznat). Kreslí se v témže průchodu jako mlha počasí; ta jde přes něj.
- **Světlo:** `ambient` a `shadow_ratio` po městech; barva slunce `sun` násobí osvětlenou složku: `barva × (ambient + (1 − ambient) · lit · sun)`, střechy `roofLight · sun`. Barvy stínů (`shadow`, `castShadow`) už po městech jsou.
- Risograf (Praha) se počítá až z výsledku jako dnes.

### 4.5 Noc

`color.city.<id>.{nightTint, nightLitA, nightLitB, nightLamp, neon[]}`, čísla `look.night.<id>`.
- Noční paleta = `color.world.night` × `nightTint` (jemně: modrá, jantarová, zelenošedá).
- Okna: noční obrázek archetypu `body_night` (tatáž fasáda v noci; podíl svítících oken `lit` a barvy `nightLitA…B` jsou zadání pro obrázek). Pro budovy bez obrázku platí `lit` a barvy v dnešní noční textuře (dnes 0,45 všude).
- Lampy: záře barvou `nightLamp` (sodíková oranžová, zlatá, bílá).
- Neon: `neon_share` budov třídy `low` a `mid` dostane svítící linku na koruně nebo svítící tabule v barvách `neon[]`. Bez textu.

### 4.6 Podnebí

- `weather.weights.<id>: [jasno, déšť, mlha]` místo společných vah (kap. 7).
- Vzhled deště `rain_skin`: `drizzle` (méně kratších kapek), `rain` (dnes), `downpour` (víc kapek, strmější, silnější ztmavení vozovky, kaluže z `assets/weather/puddles.png`), `snow` (pomalé bílé vločky, vozovka se neztmaví).
- Vzhled mlhy `fog_skin`: `fog` (dnes), `sea` (bílomodrá), `smog` (hnědožlutá), `dust` (pískově béžová), `haze` (vlhká bílá). Barvy `color.weather.<skin>`.
- Texty a ikona HUD podle vzhledu: nové klíče `weatherSnow`, `weatherDrizzle`, `weatherDownpour`, `weatherSmog`, `weatherDust`.

### 4.7 Zeleň

Tvary koruny: `round` (dnes), `palm` (shora hvězda listů, ve 3D tenký kmen a vějíř), `umbrella` (pinie: plochý široký deštník na vysokém holém kmeni), `column` (cypřiš, topol: úzký sloup), `conifer` (kužel), `wide` (banyán, fíkovník: velmi široká nízká koruna). Město má podíly tvarů, barvu kmene (bříza bílá, blahovičník světlý) a podíl a barvu kvetoucích korun (T10). Tvar se losuje z bitů barevného jitteru stromu v balíčku. Poloměr pro hru (`crown_r`, průhlednost koruny, náraz) se nemění, mění se jen kresba.

### 4.8 Život ve vzduchu a detaily ulice

Jedna levná vrstva instancí jako kapky deště, jen za jasna: ptáci (`glide` plachtí, `circle` krouží, `flock` hejno), plátky květů v parcích, pára z kanálů, sprška vln na silnici u moře (**OVĚŘ**, že klient zná třídu vody `sea` u hrany), třpyt na mořské hladině.

Detaily ulice (poslední fáze, jen z dat, která klient má): dráty na sloupech podél úzkých ulic, tabule bez textu vyložené nad chodník, šňůry praporků přes ulici, markýzy a slunečníky nad chodníkem, barvy oblečení chodců (masky spritů už jsou).

### 4.9 Výroba obrázků

Cesta je stejná jako u dosavadní grafiky: `tools/art/make_<dávka>.py` vypíše zadání (JSONL), `tools/art/run_board.py` je pošle do ComfyUI (Qwen-Image), skript `post_…` obrázky zpracuje. Model, prompty a seedy zapiš do `assets/LICENSES.md`. GPU na SPARKu jen přes broker (skill `spark-job`, `sparkctl`); adresa stroje do repa nepatří (`COMFY_BASE` z prostředí).

- **Styl:** každé město ve svém stylu ze `specs/style.md` (řetězce stylů A, C, D a E už jsou v `make_tex1.py` a `make_cities2.py`; ostatní odvoď z popisu stylu). Barvy palety města jmenuj v promptu hex kódy jako `make_tex1.py`.
- **Fasáda:** čelní pohled bez perspektivy, rovné ploché světlo, bez oblohy, země, lidí, aut a stromů, bezešvá. `body` 1024² → 512², `ground` a `crown` 1024 × 256 → 512 × 128. Noční `body_night` ze stejného zadání a seedu s dovětkem o noci a svítících oknech.
- **Střecha:** pohled kolmo shora, bezešvá, 1024² → 512², jako dnešní `roof.png`.
- **Vybavení střech:** jeden předmět shora na jednobarevném pozadí, pozadí pryč přes `run_rmbg.py`, výsledek 128².
- **Bez textu:** v promptu i negativním promptu jako v `make_cities2.py` (žádné nápisy, písmena, číslice, znaky, loga, vlajky). Každý hotový obrázek prohlédni; s čímkoli, co vypadá jako písmo nebo značka, ho vyhoď a vygeneruj znovu.
- **Výběr:** dva až tři seedy na obrázek, vybraný zapiš do `tools/art/<dávka>_pick.json` (vzor `havana_pick.json`).
- **Bezešvost:** zpracování jako `seamless()` v `post_fix2.py`, kontrola náhledem 2 × 2. U fasád musí mřížka oken sedět na okraj dlaždice, jinak se okno na švu rozpůlí.
- **Velikost:** PNG s paletou 256 barev; město nejvýš `look.bundle_max_mb` (kap. 11).
- **Nejdřív vzorek:** jeden archetyp a jedna střecha (K0), ukázat Ol1novi, teprve pak dávky.
- R9 se netýká: obrázky jsou hotové soubory, za běhu se nic negeneruje.

## 5. Rozdílový look: 22 měst

Karta města je zároveň zadání pro obrázky (kap. 4.9). Barvy vycházejí z palety města; nové odstíny přidej do `color.city.<id>`. Čísla ovzduší, noci, počasí a zeleně jsou v kap. 7. U čtvrtí **OVĚŘ** jména v `content/cities/<id>/districts.yaml`.

### New York (A)
- **Fasády:** `brick` (cihlové činžáky, požární schodiště přes okna, římsa nahoře, schody ke vchodu), `deco` (předválečné věže: svislé kamenné pilíře, ustupující patra), `glass`, `sheet` (sklady).
- **Střechy:** `tar` se světlou atikou, dřevěné nádrže na nožkách, klimatizace, světlíky.
- **Vzduch a noc:** ostrý chladný modrý den, dlouhé modré stíny v kaňonech ulic; v noci hodně oken teple i studeně.
- **Zeleň a ulice:** kulaté koruny; pára z kanálů.
- **Tři znamení:** požární schodiště · dřevěné nádrže · pára.

### Praha (C)
- **Fasády:** `stucco` (4–5 pater, pastelová omítka, bílé šambrány, kordonová římsa, rustika v přízemí; varianta s arkýři), `arcade` (loubí ve Starém Městě).
- **Střechy:** `tile` pálená červená se sedlovým stínováním, vikýře, komíny.
- **Vzduch a noc:** měkké zlatavé světlo, opar nad Vltavou; v noci málo oken a teplé lampy. Risograf zůstává.
- **Zeleň a ulice:** lípy a kaštany, pár topolů.
- **Tři znamení:** moře červených sedlových střech · šambrány · risograf.

### Tokio (D)
- **Fasády:** `shophouse` (úzké domy s kachlíkovým obkladem, venkovním schodištěm a svislými barevnými tabulemi), `slab` (balkony s tyčemi na prádlo a klimatizacemi), `glass`, `timber` (nízké domky).
- **Střechy:** `concrete` s klimatizacemi a nádržemi, `tile` šedomodrá na domcích.
- **Vzduch a noc:** čistý bledě modrý, lehce vlhký; v noci spolu s Hongkongem nejvíc neonu (purpurová, azurová, bílá).
- **Zeleň a ulice:** pětina korun růžová (sakury), borovice; plátky květů v parcích; změť drátů v úzkých ulicích.
- **Tři znamení:** svislé tabule · dráty · růžové koruny.

### Moskva (E)
- **Fasády:** `stucco` (stalinský empír: rustika do druhého patra, mohutná korunní římsa, okr a krém), `panel` (tady je panel správně: spáry, lodžie zasklené každá jinak), `plane` (konstruktivismus: pásová okna), `glass`.
- **Střechy:** `seam` šedý plech s nízkým sklonem, `tar` na panelech.
- **Vzduch a noc:** chladné bledé světlo, nejdelší stíny ze všech měst, šedomodrý opar; déšť se kreslí jako sníh; v noci oranžové lampy.
- **Zeleň a ulice:** břízy (bílý kmen, světlá koruna), topoly, smrky.
- **Tři znamení:** stalinské římsy vedle paneláků · sníh · dlouhé stíny.

### Istanbul (F)
- **Fasády:** `timber` (dřevěné domy s arkýři cumba v barvách Balatu), `slab` (betonové činžáky s markýzami na balkonech), `stone` (hany: pruhy kamene a cihel, oblouky), `stucco` (evropské bloky Pery).
- **Střechy:** `tile` terakota se sedlovým stínováním, satelity.
- **Vzduch a noc:** vlhký opar od Bosporu, zlatavý obzor, mlha mořská; noc teplá, skoro bez neonu.
- **Zeleň a ulice:** cypřiše, pinie, purpurové koruny (jidášovec); racci nad vodou.
- **Tři znamení:** arkýře · červené střechy s racky · cypřiše.

### Rio (G)
- **Fasády:** `slab` (modernistické domy s lamelami proti slunci a průběžnými balkony), `arcade` (centro: vysoké dveře, kované balkony, pastel), `plane` varianta holá cihla (zástavba na svazích), `glass`.
- **Střechy:** `tile`, `corrugated`, modré nádrže.
- **Vzduch a noc:** jasné tropické světlo, sytě modrá obloha, kopce v modrém oparu; krátké lijáky; v noci tečky teplých světel na svazích.
- **Zeleň a ulice:** palmy, husté tmavé široké koruny; vlnitý vzor dlažby na promenádě u pláže (slib ze stylu G).
- **Tři znamení:** vlnitá promenáda · modré nádrže na holé cihle · palmy.

### Hongkong (H)
- **Fasády:** `slab` (štíhlé obytné věže: arkýřová okna, tečka klimatizace pod každým), `shophouse` (klece a sušáky před okny, přízemí s roletami), `glass`; 4 % budov zabalených do zelené sítě lešení (vlastní archetyp).
- **Střechy:** `paint` rudohnědá a zelená, klimatizace.
- **Vzduch a noc:** bílý vlhký opar, nízký kontrast, obzor mizí brzy; v noci nejvíc neonu (purpurová, červená, azurová, zelená) a stěny rozsvícených oken.
- **Zeleň a ulice:** banyány; tabule bez textu vyložené nad ulici, vidět i shora.
- **Tři znamení:** tečky klimatizací na věžích · tabule nad ulicí · zelená síť lešení.

### Havana (I)
- **Fasády:** `arcade` (podloubí se sloupy, vysoké dveře s lamelovými okenicemi a barevným půlkruhem nadsvětlíku, kované balkony), `deco`, `stucco`; všude oprýskaná omítka (skvrny holé cihly, šedé stopy) a vybledlé barvy.
- **Střechy:** `concrete` s nádržemi, prádlem a rostlinami, `tile` na nízkých.
- **Vzduch a noc:** ostré karibské slunce, sytě modrá obloha, krátké stíny, slaný opar u moře; **nejtmavší noc** (svítí pětina oken, lampy řídké a jantarové).
- **Zeleň a ulice:** královské palmy, pětina korun ohnivě červená; sprška vln přes zeď Malecónu.
- **Tři znamení:** podloubí · oprýskaný pastel · sprška na Malecónu.

### Paříž (J)
- **Fasády:** `stucco` (krémový vápenec, šest pater, průběžné kované balkony ve druhém a pátém patře, koruna = zinková mansarda s vikýři, přízemí = výlohy s markýzami), `glass` jen výjimečně.
- **Střechy:** `seam` modrošedý zinek se sedlovým stínováním, řady terakotových komínků.
- **Vzduch a noc:** perleťové rozptýlené světlo, málo kontrastu, mrholení; v noci husté řady teplých zlatých lamp.
- **Zeleň a ulice:** platany v řadách; markýzy kaváren nad chodníkem.
- **Tři znamení:** zinkové mansardy s komínky · linky balkonů · markýzy.

### Londýn (K)
- **Fasády:** `brick` (žlutošedá a červená cihla, bílá dělená okna, bílé štukové přízemí s černým zábradlím, arkýře), `stucco` (bílé řadové domy), `stone` (portlandský kámen), `glass`.
- **Střechy:** `tile` tmavá břidlice, řady komínových hlav.
- **Vzduch a noc:** zatažená světle šedá obloha, nejměkčí světlo a nejslabší stíny, mrholení a mlha; v noci oranžovobílé lampy.
- **Zeleň a ulice:** velké platany; žlutá čára u obrubníku (styl K ji uvádí jako chybějící token).
- **Tři znamení:** cihla s bílými okny · komínky · šedé nebe.

### Berlín (L)
- **Fasády:** `stucco` (Altbau: pět pater, štuk, vysoká okna), `panel` (barevné balkonové panely), `plane` (bílá omítka, pásová okna), `glass`; 3 % budov třídy `mid` má hladkou stěnu s velkou abstraktní barevnou malbou bez textu (vlastní archetyp rodiny `plane`).
- **Střechy:** `tar` šedá se světlíky, `tile` červená na Altbau, pár zelených střech.
- **Vzduch a noc:** chladné neutrální světlo, čistý vzduch; noc střídmá, pár zelených a růžových neonů.
- **Zeleň a ulice:** lípy v řadách (světlejší zeleň).
- **Tři znamení:** štuk vedle panelu · barevné štíty · lipové aleje.

### Řím (M)
- **Fasády:** `stucco` (okrová a sienová omítka, travertinové rámy, zelené a hnědé okenice, rustika), `stone` (travertin, oblouky).
- **Střechy:** `tile` terakota s nízkým sklonem, terasy s rostlinami, les antén.
- **Vzduch a noc:** teplé zlaté světlo, medový opar, sytá modrá v zenitu; v noci jantarové lampy na okru.
- **Zeleň a ulice:** pinie (deštník na vysokém kmeni), cypřiše.
- **Tři znamení:** okr s okenicemi · terakota s anténami · pinie.

### Teherán (N)
- **Fasády:** `brick` (žlutošedá cihla s vyskládaným vzorem), `slab` (betonový rám s kamenným obkladem), `stone` (oblouk íwánu v přízemí, vlys tyrkysových dlaždic s geometrickým vzorem), `glass`.
- **Střechy:** `concrete` s chladiči vzduchu skoro na každé, nádrže, satelity.
- **Vzduch a noc:** hnědožlutý smog (mlha se kreslí jako smog), bledá obloha, ostré horské slunce; v noci studené zářivky a zelené akcenty.
- **Zeleň a ulice:** platany v řadách, topoly; úzký vodní kanálek mezi chodníkem a vozovkou na hlavních třídách.
- **Tři znamení:** cihla s tyrkysovým pásem · chladiče na střechách · hnědý opar.

### Jakarta (O)
- **Fasády:** `shophouse` (2–4 patra, rolety, markýzy, vybledlé pastely), `arcade` (Kota Tua: bílá omítka, okenice), `glass` (modrozelené věže Thamrinu a Semanggi), `plane` (nízké domky).
- **Střechy:** `tile` červenooranžová (moře tašek hned pod věžemi), `corrugated`, oranžové a modré nádrže.
- **Vzduch a noc:** mléčně bílá obloha, vlhký šedobílý opar, rovníkové slunce = **skoro žádné stíny**; časté lijáky; v noci studené zářivky.
- **Zeleň a ulice:** banyány, kokosové palmy; změť drátů, slunečníky pojízdných stánků.
- **Tři znamení:** červené tašky pod skleněnými věžemi · mléčné nebe bez stínů · lijáky.

### Buenos Aires (P)
- **Fasády:** `stucco` (pařížské bloky, balkony s rostlinami), `slab` (činžáky se zelenou nebo pruhovanou markýzou na každém balkoně), `sheet` jen v La Boca (vlnitý plech natřený po polích kobaltem, červení, žlutí a zelení), `glass` (Puerto Madero).
- **Střechy:** `concrete` terasy s nádržemi a rostlinami, `seam` břidlicové mansardy.
- **Vzduch a noc:** čistá světle modrá obloha, mírné světlo; v noci teplá okna a žluté lampy.
- **Zeleň a ulice:** pětina korun fialová (jakarandy), platany.
- **Tři znamení:** markýzy na balkonech · fialové koruny · barevný plech v La Boca.

### Mexico City (R)
- **Fasády:** `stone` (Centro: rudý tezontle s šedými kamennými rámy, kované balkony), `plane` (hladké stěny v růžové, žluté a kobaltu, málo oken), `slab`, `glass`.
- **Střechy:** `concrete` s černými nádržemi a prádlem.
- **Vzduch a noc:** sytě modrý zenit, béžový pás smogu u obzoru, ostré vysokohorské slunce (nejtvrdší kontrast); odpolední bouřky; v noci oranžové lampy.
- **Zeleň a ulice:** jasany, pár palem a fialových korun; šňůry barevných praporků přes úzké ulice (slib ze stylu R).
- **Tři znamení:** rudý kámen · růžové a žluté stěny · praporky přes ulici.

### Bangkok (W)
- **Fasády:** `shophouse` (čtyři patra, skládací mříž v přízemí, balkony s klecemi a rostlinami), `timber` (týkové domy u khlongů), `slab`, `glass`.
- **Střechy:** `corrugated`, `tile` oranžová a zelená glazura, nádrže.
- **Vzduch a noc:** horký zlatožlutý opar, vysoké slunce a krátké stíny; monzunové lijáky; v noci střední neon a zlatě svítící chrámy (modely).
- **Zeleň a ulice:** široké koruny, palmy, desetina korun žlutá; tlusté svazky kabelů na sloupech, barevné slunečníky stánků.
- **Tři znamení:** svazky kabelů · slunečníky · zlato.

### Bombaj (Q)
- **Fasády:** `deco` (Marine Lines, Churchgate: zaoblená nároží, „obočí“ nad okny, krémová a mátová, pod parapety tmavé monzunové stopy), `stone` (Fort: čedič a buvolí kámen), `slab` (Girgaon, Kalbadevi: dlouhé pavlače s dřevěným zábradlím), `glass`.
- **Střechy:** `corrugated`, záplaty modrých plachet na nízkých střechách, černé nádrže.
- **Vzduch a noc:** těžký šedozelený mořský opar, nízký kontrast; **nejvíc deště** (lijáky, kaluže); v noci žluté sodíkové lampy.
- **Zeleň a ulice:** banyány, kokosové palmy, desetina korun červená; káně kroužící nad městem.
- **Tři znamení:** art deco s monzunovými stopami · modré plachty · déšť a káně.

### Sydney (T)
- **Fasády:** `arcade` varianta veranda (Surry Hills, Darlinghurst, Potts Point: řadové domy s litinovou „krajkou“ ve dvou patrech), `stone` (The Rocks, CBD: medový pískovec, kvádry, oblouky), `glass`, `sheet` (přístavní sklady).
- **Střechy:** `corrugated` stříbrná a červená, `tile` terakota, solární panely skoro na každé nízké střeše.
- **Vzduch a noc:** nejčistší vzduch, sytě modrá obloha, tvrdé jasné světlo a vysoký kontrast; třpyt na hladině přístavu (slib ze stylu T); v noci čistá bílá okna věží.
- **Zeleň a ulice:** blahovičníky (řídká šedozelená koruna, světlý kmen), fíkovníky s obří korunou, kužely borovic u vody; bílí ptáci.
- **Tři znamení:** pískovec a litinová krajka · stříbrné střechy se solárními panely · tvrdé modré světlo.

### Miami (S)
- **Fasády:** `deco` (Flamingo / Lummus, South of Fifth: souměrná průčelí, „obočí“, svislé ploutve, kruhová okna, stupňovitá atika, pastel s bílou), `slab` a `glass` (bílé pásy balkonů a modré sklo), `stucco` (Little Havana).
- **Střechy:** `paint` bílá, bazény na věžích, oranžové tašky.
- **Vzduch a noc:** čistý oceánský vzduch, sytá obloha s broskvovým obzorem (slib ze stylu S), fialové stíny; krátké bouřky; v noci neonové linky růžová, azurová a fialová na atikách.
- **Zeleň a ulice:** královské palmy v řadách (nejvíc palem ze všech měst), banyány; třpyt na laguně.
- **Tři znamení:** bílé art deco s obočím · bazény na střechách · neonové obrysy.

### Káhira (V)
- **Fasády:** `plane` varianta cihla ve skeletu (šedý betonový rám vyplněný červenou cihlou, bez omítky), `stucco` (Downtown: zaprášený okr, okenice), `stone` (Al-Gamaliya, Al-Darb al-Ahmar: pruhy světlého a tmavého kamene, dřevěné mřížované arkýře), `slab`.
- **Střechy:** `concrete` plné satelitů (nejvíc ze všech měst), holubníky, nádrže.
- **Vzduch a noc:** hustý pískově béžový prach, vybledlá obloha, měkké teplé světlo; neprší, místo mlhy prach; v noci teplé žárovky a zelená světla.
- **Zeleň a ulice:** datlové palmy, řídké koruny; hejna holubů nad střechami.
- **Tři znamení:** cihla v betonovém skeletu · satelity · béžový prach.

### Soul (U)
- **Fasády:** `slab` (sídliště: řady stejných desek se zasklenými lodžiemi přes celou šířku a barevným svislým pruhem na štítu), `brick` (čtyř- a pětipatrové domy z červené cihly), `timber` (Bukchon, Ikseon-dong, Seochon: bílá omítka, světlé dřevo, tmavé tašky), `shophouse` (Myeongdong, Euljiro: barevné tabule přes celá patra), `glass`.
- **Střechy:** `paint` zelená (zelený nátěr = Soul shora), žluté a modré nádrže, `tile` tmavá.
- **Vzduch a noc:** chladný čistý vzduch s lehkým bílým oparem; v noci nejvíc svítících oken, bílomodré světlo, tabule.
- **Zeleň a ulice:** borovice, pětina korun žlutá (jinany).
- **Tři znamení:** zelené střechy · řady desek s pruhem · tmavé tašky hanoků.

## 6. Skupiny, které se pletou

Města ve stejné skupině se musí lišit aspoň ve **třech** sloupcích. `metro validate` to hlídá na `content/looks.yaml` (rodiny fasád, hlavní materiál střech, tvar stromů, vzhled deště a mlhy) a hlídá i odstup barev `skyHorizon` a `haze` uvnitř skupiny (`look.min_air_delta`).

| Skupina | Město | Stěny | Střechy shora | Vzduch | Navíc |
|---|---|---|---|---|---|
| Tropy u moře | Havana | podloubí, oprýskaný pastel | beton s prádlem | sytě modrá, ostrá | tmavá noc, sprška, červené koruny |
| | Miami | bílé art deco | bílé, bazény | sytá, broskvový obzor | neonové obrysy, řady palem |
| | Rio | lamely, holá cihla | tašky, modré nádrže | modrá, kopce v oparu | vlnitá promenáda |
| | Jakarta | úzké obchodní domy, sklo | červené tašky | mléčná, bez stínů | lijáky, dráty |
| | Bangkok | obchodní domy, týk | plech, glazura | zlatožlutý opar | kabely, slunečníky, žluté koruny |
| | Bombaj | art deco se stopami, pavlače | plech, modré plachty | šedozelený opar | nejvíc deště, káně |
| Sucho a prach | Káhira | cihla ve skeletu, pruhy kamene | satelity, holubníky | béžový prach | neprší, holubi |
| | Teherán | cihla s tyrkysem | chladiče | hnědý smog | platany, kanálky |
| | Mexico City | rudý kámen, barevné plochy | černé nádrže | modrý zenit, béžový obzor | praporky, tvrdé stíny |
| | Istanbul | arkýře, kamenné pruhy | terakota | mořský opar | racci, cypřiše |
| Evropa a kámen | Paříž | vápenec, balkony | zinek, komínky | perleťová | mrholení, markýzy |
| | Buenos Aires | bloky s markýzami | terasy | světle modrá | fialové koruny, La Boca |
| | Praha | pastelový štuk | červené sedlové | zlatavá | risograf |
| | Řím | okr, okenice | terakota, antény | medová | pinie |
| | Berlín | štuk a panel | šedá, světlíky | chladná čistá | malby na štítech |
| | Londýn | cihla, bílá okna | břidlice, komínky | šedá zatažená | mrholení, mlha |
| | Moskva | stalinské římsy, panel | šedý plech | bledá studená | sníh, břízy |
| Východní Asie | Tokio | kachlík, svislé tabule | beton, šedé tašky | bledě modrá | růžové koruny, dráty |
| | Soul | desky s pruhem, hanoky | zelený nátěr | chladná čistá | žluté koruny |
| | Hongkong | štíhlé věže s klimatizacemi | rudohnědý nátěr | bílý opar | tabule nad ulicí, lešení |
| Přístavy | New York | cihla, požární schodiště | asfalt, dřevěné nádrže | ostrá chladná | pára |
| | Sydney | pískovec, litinové verandy | stříbrný plech, solární panely | nejčistší, tvrdé světlo | blahovičníky, třpyt |

## 7. Čísla (výchozí, k doladění na tabuli)

**Ovzduší a světlo.** Dnes: zenit `#8DB8DF`, obzor `#DCE5EC`, `ambient` 0,62, `shadow_ratio` 0,6.

| Město | zenit | obzor | opar | `haze_k` | `ambient` | slunce | `shadow_ratio` |
|---|---|---|---|---|---|---|---|
| nyc | #6FA3D8 | #D5E3EE | #C9D6E2 | 0,25 | 0,58 | #FFF4E0 | 0,70 |
| prague | #9DBBD6 | #EADFC8 | #E6DCC6 | 0,35 | 0,64 | #FFE9C2 | 0,70 |
| tokyo | #9CC3E4 | #E6EEF2 | #DDE6EA | 0,35 | 0,66 | #FFFFFF | 0,50 |
| moscow | #A9BCCB | #E3E6E8 | #D8DDE2 | 0,40 | 0,72 | #F1F4FF | 0,90 |
| istanbul | #7FB0DA | #F0DFC4 | #E9DCC8 | 0,40 | 0,60 | #FFE7BE | 0,65 |
| rio | #3F9BE0 | #CFEAF2 | #CFE6EA | 0,30 | 0,55 | #FFF6DC | 0,40 |
| hongkong | #A7BFCB | #DCE4E2 | #D3DDDA | 0,60 | 0,72 | #F4F7F2 | 0,45 |
| havana | #3C93DC | #D8EEF5 | #DDEFF2 | 0,25 | 0,52 | #FFF3D0 | 0,40 |
| paris | #A9BFD6 | #EDE6DA | #E4E0D8 | 0,40 | 0,70 | #FFF0DC | 0,70 |
| london | #B4BEC8 | #E4E4E0 | #D9DAD6 | 0,50 | 0,78 | #F4F2EC | 0,60 |
| berlin | #94B4D4 | #E2E6EA | #D9DEE4 | 0,30 | 0,66 | #F8F8FF | 0,75 |
| rome | #5E9FDB | #F3E2BE | #EFDDB8 | 0,35 | 0,56 | #FFE2AE | 0,75 |
| tehran | #8FB2CF | #E3D2B4 | #D9C4A0 | 0,60 | 0,60 | #FFEFD2 | 0,55 |
| jakarta | #B9C7CE | #E6E4DA | #DAD9CE | 0,65 | 0,74 | #FFF8E8 | 0,25 |
| buenosaires | #6EB1E6 | #DDECF4 | #D5E4EC | 0,25 | 0,60 | #FFF4DE | 0,60 |
| mexicocity | #3E86D6 | #E2D3BE | #D8C7B4 | 0,45 | 0,50 | #FFF6E4 | 0,50 |
| bangkok | #9FC0D9 | #F0E2B8 | #EBDDB0 | 0,55 | 0,68 | #FFE9B0 | 0,30 |
| mumbai | #A8BCC0 | #DCE0D4 | #CFD6CB | 0,60 | 0,74 | #F6F2E2 | 0,35 |
| sydney | #2F8FE3 | #CDE6F7 | #D2E6F4 | 0,15 | 0,50 | #FFFBEA | 0,55 |
| miami | #2E9BE6 | #FFD9C2 | #F6DCD2 | 0,20 | 0,56 | #FFF1E0 | 0,50 |
| cairo | #B9C4C6 | #EAD9B6 | #E3CFA6 | 0,70 | 0,70 | #FFE6B4 | 0,50 |
| seoul | #8FB8E2 | #E4ECF2 | #DCE4EA | 0,35 | 0,62 | #FBFCFF | 0,65 |

`veil = 0,25 × haze_k`, `tint` = barva oparu, `tint_k = 0,10 × haze_k`.

**Podnebí, noc a zeleň.** Dnes: váhy 6 / 3 / 2, svítí 0,45 oken, všechny koruny `round`.

| Město | váhy j / d / m | déšť | mlha | svítí | lampy | neon | stromy (podíly v %) |
|---|---|---|---|---|---|---|---|
| nyc | 6 / 3 / 1 | rain | fog | 0,55 | bílá | 0,05 | round 100 |
| prague | 5 / 3 / 2 | rain | fog | 0,30 | zlatá | 0 | round 85, column 10, conifer 5 |
| tokyo | 5 / 4 / 1 | rain | haze | 0,60 | bílá | 0,30 | round 70, conifer 10; růžová 20 |
| moscow | 4 / 4 / 2 | snow | fog | 0,50 | oranžová | 0,03 | round 60 (čtvrtina s bílým kmenem), column 25, conifer 15 |
| istanbul | 5 / 3 / 2 | rain | sea | 0,40 | zlatá | 0,03 | round 55, column 20, umbrella 10; purpurová 15 |
| rio | 6 / 3 / 1 | downpour | haze | 0,40 | zlatá | 0,05 | round 40, palm 30, wide 30 |
| hongkong | 4 / 4 / 3 | downpour | haze | 0,65 | bílá | 0,35 | round 45, wide 40, palm 15 |
| havana | 7 / 2 / 0 | downpour | – | 0,20 | jantarová | 0 | palm 40, round 40; červená 20 |
| paris | 4 / 4 / 1 | drizzle | fog | 0,40 | zlatá | 0 | round 100 |
| london | 3 / 5 / 2 | drizzle | fog | 0,40 | oranžová | 0,03 | round 100 |
| berlin | 5 / 3 / 1 | rain | fog | 0,35 | bílá | 0,06 | round 90, conifer 10 |
| rome | 8 / 2 / 0 | rain | – | 0,30 | jantarová | 0 | round 45, umbrella 35, column 20 |
| tehran | 7 / 1 / 2 | rain | smog | 0,45 | bílá | 0,08 | round 80, column 15, conifer 5 |
| jakarta | 4 / 5 / 1 | downpour | haze | 0,45 | bílá | 0,08 | round 35, wide 35, palm 30 |
| buenosaires | 7 / 3 / 0 | rain | – | 0,45 | zlatá | 0,06 | round 75, palm 5; fialová 20 |
| mexicocity | 6 / 3 / 1 | rain | smog | 0,45 | oranžová | 0,08 | round 70, palm 10, conifer 10; fialová 10 |
| bangkok | 5 / 4 / 1 | downpour | haze | 0,50 | zlatá | 0,15 | wide 35, palm 30, round 25; žlutá 10 |
| mumbai | 3 / 6 / 1 | downpour | haze | 0,45 | oranžová | 0,04 | wide 35, palm 35, round 20; červená 10 |
| sydney | 8 / 2 / 0 | rain | – | 0,50 | bílá | 0,04 | round 60 (šedozelená, světlý kmen), wide 20, conifer 10, palm 10 |
| miami | 7 / 3 / 0 | downpour | – | 0,45 | zlatá | 0,25 | palm 60, wide 20, round 20 |
| cairo | 8 / 0 / 3 | – | dust | 0,40 | oranžová | 0,06 | palm 45, round 40; červená 15 |
| seoul | 6 / 3 / 1 | rain | fog | 0,65 | bílá | 0,25 | round 55, conifer 25; žlutá 20 |

**Společná čísla `look`:** `low_m` 12, `high_m` 45, `hall_area_m2` 1500, `hall_max_h_m` 14, `ridge_fill` 0,8, `ridge_max_m` 16, `roof_inset_m` 1,5, `roof_items_building` 6, `roof_items_chunk` 300, `haze_max` 0,85, `blossom_max` 0,20, `min_air_delta` (určí K1 podle tabule), `fx_max` 60 instancí vzdušné vrstvy, `tex_px` 512 (256 na slabém zařízení), `ridge_light` 1,08, `ridge_dark` 0,88, `bundle_max_mb` 3.

## 8. Data a místa v repu

- **`specs/citylook.md`** (nová, v1): vše z kap. 4; `specs/style.md` v4 na ni odkáže a změní větu o barvě fasády; `specs/world.md` (stěny, noc), `specs/weather.md` v2 (váhy po městech, vzhledy; P0 beze změny), `specs/nature.md` a `specs/camera.md` (tvary korun), `specs/terrain.md` (obloha, mlha), `specs/quality.md` (nové klíče úrovní).
- **`content/looks.yaml`**: jeden blok na město (archetypy fasád, střechy, vybavení, stromy, vzdušná vrstva, detaily ulice). Archetyp: rodina, třídy, váha, čtvrti, režim barvy, barvy z palety a rozměry v metrech (`tile_w_m`, `tile_h_m`, `ground_m`, `crown_m`). Barvy jen odkazem na token. **OVĚŘ**, jak je do `metro gen` a `metro validate` zapojený `content/car_shapes.yaml`, a udělej to stejně.
- **Obrázky:** `assets/cities/<id>/facade/<archetyp>/{body,ground,crown}.png` a `body_night.png`, u `tint: wall` po zpracování `…_base.png` a `…_accent.png`; `assets/cities/<id>/roof/<materiál>.png`; `assets/roofs/items/<druh>_<n>.png`. Zapiš je do `assets/index.json`, do seznamu souborů balíčku města (`specs/cities.md`) a do `assets/LICENSES.md`. Nové verze balíčků: `metro bundles publish` a `city_bundles.lock`.
- **`design/tokens.json`** → `color.city.<id>`: nové klíče z kap. 4.4, 4.5 a akcenty fasád a střech; `color.weather.<skin>`. **OVĚŘ** pravidla `metro validate` pro klíče `color.city.*` a rozsahy odstínů vody a zeleně; nové klíče tam doplň.
- **`content/tuning.yaml`** → `look` (společná čísla, přepínače po městech a vrstvách), `weather.weights`, `quality.*`.
- **`i18n/`**: nové texty počasí. **`parity.yaml`**: nové položky od F-238, jedna na fázi.
- **`plans/M29_TVAR_MESTA.md`** a položky `M29-K0…K9` v `plans/progress.yaml` (pravidla `plans/PROGRESS.md`).
- Větve a PR jako vždy: `shared/…` (specifikace, data, generovaný kód), pak `flutter/…` a `web/…`, pak parita.

## 9. Fáze

| Fáze | Co | Města | Hotovo, když |
|---|---|---|---|
| K0 | `specs/citylook.md`, schéma `looks.yaml`, validace, generování. Zkouška techniky fasád (tři pásy, oba režimy barvy, víc rodin) na Havaně v obou klientech a všech pohledech, s měřením. **Vzorek obrázků:** jeden archetyp Havany (`arcade`: `body`, `ground`, `crown`) a jeden materiál střechy, poslat Ol1novi. | Havana | Technika je vybraná a zapsaná v `plans/M29_TVAR_MESTA.md` s naměřenými časy snímku. Vzorek má Ol1n; do jeho slova se další obrázky nevyrábějí, K1 běží dál. |
| K1 | Ovzduší a světlo (4.4). | všech 22 | Tabule „vzduch“: stejný záběr Za autem a shora ve 22 městech; přepínač vrací dnešní obraz. |
| K2 | Střechy (4.3) včetně obrázků materiálů a vybavení. | pilot 5 | Shora je pět pilotních měst rozeznat bez památek. |
| K3 | Fasády (4.2) včetně obrázků. | pilot 5 | Za autem a z Kokpitu má každé pilotní město 3–5 rodin se třemi pásy. |
| — | **Style check:** tabule pilotu (kap. 10) Ol1novi. Mezitím pokračuj K4–K6, na tabuli nezávisí. | | Ol1n tabuli viděl; změny zapsané v `looks.yaml` a v zadání obrázků. |
| K4 | Noc po městech (4.5). | všech 22 | Noční tabule: Havana nejtmavší, Hongkong a Tokio nejsvítivější. |
| K5 | Podnebí (4.6). | všech 22 | `vectors/weather.json` beze změny prochází; nové vzhledy a texty v obou klientech. |
| K6 | Zeleň (4.7) a vzdušná vrstva (4.8, první odstavec). | všech 22 | Tvary korun shora i ve 3D; ptáci, plátky, pára, sprška, třpyt podle karet. |
| K7 | Střechy a fasády pro zbylých 17 měst podle karet a výsledku style checku; obrázky po skupinách z kap. 6, jedna dávka na skupinu. | 17 | Všech 22 měst má popis a obrázky; `metro validate` hlídá skupiny z kap. 6. |
| K8 | Detaily ulice (4.8, druhý odstavec): dráty, tabule, praporky, markýzy, slunečníky, oblečení chodců, žlutá čára u obrubníku, kanálky, promenáda. | podle karet | Každý detail má přepínač a drží rozpočet. |
| K9 | Akceptace (kap. 10), `docs/citylook.md` s tabulí, build testerům. | | Kap. 10 splněná. |

Po K1 a po K3 vydej build testerům (bez dotazu, `~/.claude/shared/stores.md`).

## 10. Akceptace

1. **Tabule.** Skript ve W (vzor `web/scripts/showcase.ts`) vyfotí každé město ze tří pohledů (shora, Za autem, Kokpit) ve dne a v noci na jeho startu a jednou za deště a mlhy; složí přehled po skupinách z kap. 6. Výstup `docs/citylook/`. Ve F totéž ověří MacBook (simulátory na M2 nejsou): handoff `Prompts/NN-SCREENSHOTS_HANDOFF.md`.
2. **Poznávačka.** 22 výřezů shora bez památek a bez popisků, bez HUD. Ol1n pozná aspoň 18. Stejně 22 výřezů Za autem.
3. **Tři znamení** z každé karty jsou na tabuli vidět (seznam s odkazem na obrázek v `docs/citylook.md`).
4. **Skupiny:** `metro validate` prochází pravidlem tří rozdílů a odstupem barev vzduchu.
5. **Výkon:** kap. 11.
6. **Vypnutí:** `look.enabled: false` dá obraz shodný s dneškem (porovnání snímků před a po ve W).
7. Gate repa zelená, parita F-238+ hotová v obou klientech.
8. **Obrázky:** žádný nemá text, číslice ani logo; dlaždice navazují (náhled 2 × 2); balíček města přibral nejvýš `look.bundle_max_mb`.

## 11. Výkon a vypínání

- Rozpočet jako u textur povrchů (`specs/style.md` v3): čas snímku p99 na referenčních telefonech nejvýš o 10 % horší než s `look.enabled: false`, 60 fps drží, 120 Hz tam, kde držel dřív. Měř stávajícím benchem (`specs/bench.md`).
- Žádný nový průchod přes celou obrazovku kromě závoje a nádechu, a ten sdílí průchod s počasím.
- Obrázky fasád a střech se načítají s městem, noční sada až při prvním přepnutí na noc. Paměť GPU nejvýš 32 MB na město při `tex_px` 512 a 8 MB při 256. Jiné město = staré textury se uvolní.
- Na disku nejvýš 3 MB na město (`look.bundle_max_mb`), všech 22 měst do 60 MB.
- Vybavení střech a vzdušná vrstva jsou instance se stropy z kap. 7; nic se nealokuje za snímek.
- Úrovně `quality`: `low` vypíná vybavení střech, vzdušnou vrstvu, vrstvu `accent` a detaily ulice a bere `tex_px` 256; `medium` vypíná detaily ulice; pojistka CPU vypíná i opar na blízkém světě.

## 12. Mimo tento plán (náměty na později)

- **Zvuk města:** racci, cikády, klaksony, zvonky tramvají jako tichý podkres po městech.
- **Sněhová pokrývka** v Moskvě (bílé střechy a parky), roční doby, soumrak jako třetí denní doba.
- **Skutečné sedlové střechy** jako geometrie a nová data budov v balíčku (druh, materiál střechy z Overture).
- Hustota provozu, podíl skútrů a troubení po městech; tvary lamp a mobiliáře.

## 13. Odpovědi Ol1na (2026-12-24)

| # | Otázka | Odpověď |
|---|---|---|
| 1 | Fasády a střechy kreslené kódem, nebo malované obrázky z generátoru? | **Obrázky z generátoru** (T2, kap. 4.9). |
| 2 | Smí mít část stromů barvu květů? | **Ano** (T10). |
| 3 | Moskva: déšť kreslený jako sníh? | **Jen padající vločky.** Sněhová pokrývka ne (kap. 12). |
| 4 | Neformální zástavba jako součást vzhledu? | **Ano** (T14). |
| 5 | Pilot na pěti městech a zbytek až po Ol1nově pohledu? | **Ano** (T11). |

Na Ol1na čekají už jen dvě věci z fází: vzorek obrázků z K0 a style check po K3.
