# Provoz a semafory

**version: 11** · P1 (jízda aut v reálném čase) · deterministické části testované v obou klientech
· plán: METROPOLE_PLAN 7.3, M1 bod 2 · parita F-016 (v3), v4 cizí auta Spolu F-087
(`specs/coop.md` v2, C5), v5 hustota `density` (dogfooding 2026-12), v6 pojistka skoku těla,
v7 tank (`specs/ram.md`: probuzení před dotykem, odpal, let, řetěz, mizení; parita F-168),
v8 vypínač provozu v Nastavení a uzavřená trať závodu (`Prompts/10-METROPOLE_RACES_PLAN.md`
kap. 11, Z5, Z12, K6; parita F-224), v9 výška auta z profilu jeho hrany,
v10 stejná výška i pro tramvaje, auta Spolu a jezdce závodu,
v11 vozidla na vyšší z překrytých silnic

## Účel

Město nemá být prázdné: AI auta jezdí po pruzích ponechaných silnic, drží odstup, stojí na
semaforech. Hráč do nich může narazit. Pozdější funkce (policie, chodci) čtou seznam aut a událost
„auto trefené hráčem“. Všechna čísla jsou v `content/tuning.yaml` (`traffic`), barvy v
`design/tokens.json` (`color.traffic`). Vypíná se `traffic.enabled` (při načtení města), za běhu
vypínačem provozu (v8, níže).

## Stav

- **Semafor** (jen při načtení města): uzel, poloha, posun fáze `offset` (ms), přístupy.
- **Přístup** k semaforu = hrana, po které se do uzlu smí přijet: skupina 0/1, vzdálenost stop čáry
  od uzlu, poloha návěstidla.
- **Auto:** hrana, směr (+1 from → to, −1 to → from), dráha `s` od začátku hrany ve směru jízdy (m),
  pruh, rychlost (m/s), vrstva, vlastní PRNG, časovač zastavení po nárazu, barva (index do
  `color.traffic.bodies`), poloha a natočení.
- **Výška (v9, jen kreslení):** auto stojí na povrchu své hrany (`edge.z` lineárně mezi vrcholy v místě
  auta), ne na terénu. Vozovka se kreslí ve výšce profilu, a most, nájezd nebo vjezd do tunelu ve
  vrstvě 0 se od terénu liší o metry: auto na terénu tam viselo nad vozovkou, nebo zapadlo pod ni.
  Uvolněné auto (krok 7) mimo koridor své hrany (`d > width/2`) stojí na terénu.
- **Výška podle polohy (v10, jen kreslení):** tramvaj, auto Spolu a jezdec počítače svou hranu neznají.
  Stojí na povrchu nejbližší hrany, v jejímž koridoru jsou (`d ≤ width/2`) a která má v tom místě
  jejich vrstvu; přednost mají hrany ve směru jízdy (`|cos| ≥ 0,7`), aby se u křížení v různých
  výškách nebrala ta druhá. Mimo koridory platí dosavadní výška terénu nebo hrany vrstvy.
- **Překryté silnice (v11, jen kreslení):** kde se pozemní silnice kreslí přes sebe a mají různou výšku
  (`specs/terrain.md` v7 je srovná jen do `max_grade`), je vidět ta **vyšší**. Vozidlo ve vrstvě 0 (provoz, hlídka,
  tramvaj, Spolu, jezdec, zaparkované i hráčovo auto s kamerou, když není ve vzduchu) se proto kreslí na výšce
  `z + max(0, (z_h − z) · clamp((šířka_h / 2 − d_h) / 1,5; 0; 1))` přes ponechané pozemní hrany `h` (ne most, tunel) s
  `z_h − z ≤ 1,5 m`. Zaparkované auto stojí na silnici pod sebou, ne na terénu. Klient F kreslí kusy silnic
  uvnitř vrstvy od nejnižšího, ve W rozhoduje hloubka.

## Deterministické funkce (oba klienti, stejné výsledky v testech)

### Semafory

- Uzel je semafor, když se v něm potkají aspoň `signal_min_edges` různých ponechaných hran
  (`kept`, bez smyček), aspoň `signal_min_main` z nich má třídu z `signal_classes`
  (index `RoadClass`) a všechny jsou v uzlu ve vrstvě 0 (`layer_from` u `from`, `layer_to` u `to`).
- **Skupina přístupu:** směr hrany z uzlu = vektor od uzlu k prvnímu odlišnému bodu polylinie,
  v celých decimetrech (`round(m · 10)`). Referenční směr má hrana s nejnižším indexem v uzlu.
  Skupina 0, když `|cross(ref, v)| < |dot(ref, v)|` (osy svírají méně než 45°), jinak 1.
  Počítá se v celých číslech, takže oba klienti rozdělí přístupy stejně.
- **Cyklus:** `cycle = 2 · (green_ms + amber_ms + all_red_ms)`.
- **Posun:** `offset = Prng((imul(node, 2654435761) + signal_seed) mod 2^32).nextInt(cycle)`
  (`specs/prng.md`; součin bere jen dolních 32 bitů).
- **Fáze** v čase `t` (ms, celé): `p = (t + offset) mod cycle`; pro skupinu 0 zelená při
  `p < green`, oranžová při `p < green + amber`, jinak červená; skupina 1 totéž s `p − cycle/2`
  (mod `cycle`). Výsledek: 0 zelená, 1 oranžová, 2 červená.
- **Hodiny:** `t = floor(krok · 1000 / drive.step_hz)`, kde krok je počet pevných kroků od spuštění.
- **Stop čára:** `max(width / 2)` ostatních ponechaných hran v uzlu + `stop_margin_m`.
- **Řetězy:** balíček dělí silnice v každém uzlu, takže přístupová hrana bývá kratší než stop čára.
  Proti směru jízdy se přístup přenáší na předchozí hrany přes uzly s právě dvěma ponechanými
  hranami (bez semaforu a zátarasu, jen když se po předchozí hraně do uzlu smí jet), dokud
  `vzdálenost konce hrany od semaforu − stop čára < look_ahead_m`. Hrana pak nese index přístupu
  a tuto vzdálenost (`extra`); vzdálenost auta ke stop čáře = `délka − s + extra − stop čára −
  poloviční délka auta`.
- **Návěstidlo:** na přístupové hraně ve vzdálenosti stop čáry od uzlu, napravo od směru jízdy do
  uzlu (při `drive_side = left` nalevo) na okraji vozovky + `light_side_m`.

### Pruhy

- Vozovka: `c = max(width − 2 · sidewalk_width_m, lane_width_m) / 2`, pruhů
  `L = max(1, round(2c / lane_width_m))` (stejně jako vodorovné značení).
- Obousměrná hrana: na každý směr `n = max(1, floor(L / 2))` pruhů, pruh `i` (0 = nejblíž středu)
  má odsazení `(i + 0.5) · c / n` napravo od směru jízdy.
- Jednosměrná hrana: `n = L`, odsazení `c − (i + 0.5) · 2c / L` napravo (0 = krajní pravý pruh).
- `drive_side = left`: odsazení se zrcadlí (nalevo). Při přechodu na další hranu se pruh omezí na
  `min(i, n − 1)`.

### Volba další hrany

Auto dojede do uzlu `n` po hraně `e`. Kandidáti = hrany `nodeEdges[n]` vzestupně podle indexu, bez
duplicit a smyček, `kept = true`, různé od `e`, a z uzlu `n` po nich lze vyjet (`oneway = 0`;
`1` jen když `from = n`; `−1` jen když `to = n`). Volba `kandidáti[prng.nextInt(počet)]`.
Bez kandidátů: otočka zpět po `e`, když z `n` po ní lze vyjet, jinak −1 (auto zmizí). Hraniční uzel
(`border`, zátaras) = auto zmizí. Uličky (`kept = false`) auto nikdy nepoužije.

## Krok auta (P1, pevný krok `drive.step_hz`)

1. **Překážka vpředu:** nejbližší z (a) hráče ve stejné vrstvě, (b) AI auta ve stejné vrstvě se
   směrem do ±60° od vlastního nebo článku tramvaje ve stejné vrstvě v jakémkoli směru (v3,
   `specs/trams.md`) nebo cizího auta Spolu ve stejné vrstvě v jakémkoli směru (v4, poloha
   z prokládání `specs/coop.md`, rozměr jeho auta · `car_scale`; čeká na něj i honící hlídka),
   (c) stop čáry na konci hrany, když je semafor červený nebo oranžový
   a auto je od čáry dál než `amber_commit_m` (při oranžové). Auto/hráč se počítá, když leží před
   autem do `look_ahead_m` a bočně do `corridor · (pološířka + pološířka)`; mezera = podélná
   vzdálenost minus poloviční délky.
2. **Cílová rychlost:** `min(class_speed_mps[třída], max(0, g − min_gap_m) / headway_s,
   sqrt(2 · brake_mps2 · max(0, g − min_gap_m)))`, kde `g` je mezera k překážce; rychlost se k cíli
   blíží nejvýš `accel_mps2` nahoru a `brake_mps2` dolů.
3. **Posun:** `s += v · dt`; na konci hrany volba další hrany (výše).
4. **Poloha:** bod pruhu v `s`; skutečná poloha a natočení se k němu blíží exponenciálně
   (`follow_rate`, 1/s), což zaoblí zatáčky a přeskoky mezi pruhy.
5. **Tělo:** kinematické těleso (planck ve W, forge2d ve F) o rozměrech `car_length_m × car_width_m
   × car_scale`, hustota `mass_kg / plocha`; rychlost těla = (nová poloha − stará) / dt, takže hráč
   do auta narazí a odrazí se. **Skok (v6):** je-li tato rychlost větší než `max_body_mps` (návrat
   volného auta do pruhu, přeskok pruhu na křižovatce, otočka na slepé hraně), těleso se na novou
   polohu přesune přímo (teleport, bez úhlové rychlosti) a jeho rychlost je `v` ve směru natočení.
   Kinematické těleso by jinak takovou rychlost kontaktem předalo hráči (iPhone 12 mini 2026-12-05:
   hráč stojící vedle auta po vyproštění vyletěl 199 m/s). Kategorie `CAT_TRAFFIC`; koliduje s hráčem ve stejné vrstvě a ve
   vrstvě 0 se zaparkovanými auty (`CAT_PARKED`, kinematické auto je odsune). AI auta se navzájem
   nesrážejí (na křižovatkách bez semaforu se mohou krátce překrýt – vědomé zjednodušení M1).
6. **Náraz:** po kroku fyziky test překryvu obdélníků hráče a auta (SAT, rezerva `hit_margin_m`).
   Začátek překryvu při relativní rychlosti ≥ `hit_min_mps` = událost „auto trefené hráčem“
   (auto, rychlost nárazu); auto stojí `hit_stop_s`, pak pokračuje.
7. **Odstrčení (v2):** každý krok s překryvem (při jakékoli rychlosti) nastaví `push_hold_s`.
   Auto je **volné**, dokud běží `hit_stop_s` nebo `push_hold_s`: těleso je dynamické (útlum
   `push_linear_damping`, `push_angular_damping`), hráč ho odtlačí, ve vrstvě 0 navíc koliduje
   s budovami (`CAT_BUILDINGS`); poloha a natočení se čtou z tělesa, rychlost v pruhu je 0.
   Po skončení je těleso zase kinematické, `s` = průmět polohy na vlastní hranu (nejbližší úsek)
   a auto se do pruhu vrátí přes `follow_rate`. Hráč obklíčený auty se tak vždy vytlačí ven.
8. **Objíždění zaparkovaných aut (v2):** v kroku 4 se cílový bod pruhu posune bočně o `shift`.
   Pro každé zaparkované auto ve vrstvě 0: `lx` = vzdálenost před skutečnou polohou auta (ta se za
   bodem pruhu opožďuje), `ly` = vzdálenost doprava od bodu pruhu, obojí ve směru jízdy; boční přesah `ext = phl · |sin Δ| + phw · |cos Δ|` (Δ = rozdíl natočení), potřeba
   `need = pološířka + ext + swerve_margin_m`. Počítá se, když `−(hl + phl) ≤ lx ≤ swerve_ahead_m
   + hl + phl` a `|ly| < need`: vpravo (`ly ≥ 0`) posun `ly − need` (doleva), vlevo `ly + need`.
   `shift` = posun s největší absolutní hodnotou; je-li větší než `swerve_max_m`, `shift = 0`
   (auto se neobjíždí a odsune ho těleso). Funkce `swerveShift` je čistá a testovaná v obou klientech.

9. **Tank (v7, `specs/ram.md`):** auto před rychle jedoucím hráčem (nebo letícím autem) se
   probudí ještě před dotykem (dynamické těleso, jede dál po pruhu), náraz od `ram.launch_min_mps`
   ho odpálí (stav `fly`, kategorie `CAT_FLYING`, sráží se i s auty provozu), po dopadu stojí
   `hit_stop_s` jako po nárazu a vrátí se do pruhu krokem 7, nebo zmizí (`stray`). Pod
   `ram.launch_min_mps` platí kroky 6 a 7 beze změny. Událost „auto trefené hráčem“ chodí dál,
   u letícího auta už ne.

## Hustota a vznik

- Cílový počet `round(max_cars · density · (noc ? night_factor : 1))` (v8 navíc profil kvality
  a vypínač, kap. Vypínač provozu), nikdy víc než `max_cars`
  (strop dynamických těles provozu, METROPOLE_PLAN 7.3). `density` (v5) ubírá aut jen ve vzniku;
  `addCar` (policie, zátaras) dál smí až do `max_cars`, takže pod hustotou zbývá místo pro hlídky.
- Každých `spawn_interval_s` nejvýš `spawn_tries` pokusů: náhodný bod v mezikruží
  `spawn_min_m … spawn_max_m` kolem hráče, nejbližší ponechaná hrana do `search_m`, přijetí
  s pravděpodobností `class_weight[třída]`, ve volném místě (`spawn_clear_m` od jiného auta),
  náhodný povolený směr a pruh. Po startu a po přesunu hráče se mezikruží začíná už na
  `initial_min_m` a plní se najednou.
- Auto dál než `despawn_m` od hráče zmizí. Náhoda pro vznik i pro volbu hran je ze sdíleného PRNG
  (`seed`); fyzika a čas rámců dělají z celku P1, ne P0.

## Vypínač provozu (v8)

Hráč si v Nastavení (oddíl `settingGameTitle`, přepínač `settingTraffic`, výchozí zapnuto) vypne
**auta provozu, tramvaje i policii** najednou (K6). Platí hned, bez přenačtení města. Zůstávají
zaparkovaná auta, chodci, semafory (kulisa, auta na ně nečekají, žádná nejsou) a cizí lidé ze
Spolu.

- **Uložení:** W `localStorage` klíč `metropole:trafficOn`, hodnota `1` / `0`; zapnuto je vše
  kromě `0` (chybějící klíč = zapnuto). F soubor `game_settings.json` v dokumentech aplikace
  (`{"traffic": true}`, jako `gamepad.json`), nečitelný soubor nebo pole = zapnuto.
- **Čistý vypínač** (oba klienti, testovaný): `trafficLive(userOn, suppressed, ignoreUser) =
  !suppressed && (userOn || ignoreUser)`.
  - `userOn` – volba hráče.
  - `suppressed` – závod uzavřel trať (Z5): provoz, tramvaje i policie jsou pryč bez ohledu na
    volbu; po závodě se vrátí podle `userOn`. Nastavuje ho jen závod (fáze R2), dnes vždy `false`.
  - `ignoreUser` – měření a demo (W `?bench`, `?route`, `?demo`; F `--dart-define=BENCH=true`) volbu
    hráče nečtou: snímky a časy musí mít provoz vždy stejný. Uzavřenou trať ale respektují.
  - Klient drží jeden objekt `TrafficSwitch` (`userOn`, `suppressed`, `ignoreUser`, `live`,
    posluchač změny `live`) a jeho `live` předává provozu, tramvajím (`specs/trams.md` v7)
    a policii (`specs/police.md` v2, `specs/roadblock.md` v2).
- **Provoz s `live = false`:**
  - Uživatelský násobek hustoty je 0: cílový počet je
    `round(max_cars · density · (noc ? night_factor : 1) · min(1, quality) · (live ? 1 : 0))`,
    kde `quality` je podíl profilu kvality (`specs/quality.md`, `quality.<úroveň>.traffic`). Nová
    auta nevznikají a `addCar` vrací „nic“ (žádné hlídky ani zátaras).
  - Auta, která už jedou, jezdí dál podle kroku auta a **zmizí mimo záběr**: v kroku, kdy je auto
    od hráče dál než `spawn_min_m` (mezikruží vzniku je mimo záběr), nebo nejpozději za
    `off_clear_s` od vypnutí (auto stojící v záběru, např. na červené vedle hráče). Platí to pro
    všechna auta provozu včetně hlídek a letících aut tanku (`specs/ram.md`).
  - Po zapnutí (`live` zpět `true`) se auta doplňují jen běžným vznikem v mezikruží
    `spawn_min_m … spawn_max_m` (ne naráz od `initial_min_m`), takže se neobjeví v záběru.
- **Ladicí přepínač** `traffic` (`specs/diag.md` v2, `?perf_off=traffic`) zůstává beze změny a je
  na vypínači nezávislý: vypne provoz okamžitě (`reset`), i během měření. Obojí se násobí:
  auta jsou, jen když je zapnutý ladicí přepínač i `live`.
- **Co čte provoz, tramvaje nebo policii** (ověřeno v obou klientech, 2026-12-19):
  - Přestupky policie: náraz (`onHit` provozu, i do hlídky), ujetí, chodník, cizí auto. Přestupek
    na červenou ve hře není. S `live = false` se nepočítá žádný (`specs/police.md` v2).
  - Taxi (`specs/minigames/taxi.md`): `onHit` s cestujícím ubírá spropitné. Sprint a Drift
    (`specs/minigames/sprint.md`, `drift.md`): náraz do auta provozu je `hit` (trest, konec
    smyku). Bez provozu se do auta narazit nedá; budovy a zábradlí dál ano.
  - Tank (`specs/ram.md`): probouzí a odpaluje auta provozu a hlídky, sklouzne po tramvaji. Bez
    provozu odpaluje jen zaparkovaná auta.
  - Spolu (`specs/coop.md`): cizí auta jsou překážkou provozu (`peers`); bez provozu se nic
    nemění, cizí lidé jezdí dál.
  - Hledanost blokuje rychlý přesun, budky a foťák (`wanted > 0`); s vypnutou policií je 0.
  - Měření a demo (`specs/bench.md`, `?bench`, `?demo`): volbu hráče ignorují (`ignoreUser`).
  - Profil kvality: `quality.<úroveň>.traffic` se násobí s vypínačem (vzorec výše).
  - Odměny a rekordy: provoz sám nic neplatí ani nebere (pokuty jen přes policii). Bez provozu se
    v Taxi, Sprintu a Driftu nedá narazit do auta, rekordy se ale nerozlišují (vědomé
    zjednodušení; provoz tam byl překážkou navíc, ne pravidlem minihry).
- **Akceptace (oba klienti, test):** `live = false` → po `off_clear_s` (a kroku navíc) 0 aut
  provozu, 0 tramvají, 0 hlídek a hledanost 0; `live = true` → po doplnění tolik aut, kolik
  dává cílový počet, tramvaje a hlídky jako dřív.

## Kreslení (P2)

Auta shora jako auto hráče, barva karoserie z `color.traffic.bodies`, brzdová světla při brzdění.
U každého přístupu k semaforu v dohledu malé návěstidlo (`lightHousing` + `lightRed/Amber/Green`),
nejvýš `light_draw_max`. Auta v tunelu jsou vidět jen v tunelu. Bez alokací v kroku a v rámci.

## API pro další funkce

`traffic.cars` (poloha, natočení, rychlost, vrstva), `traffic.onHit(fn)` (auto, rychlost nárazu),
`traffic.hits` (počet), `traffic.night`, `traffic.addCar(hrana, směr, s, pruh)` (např. policie).
`traffic.peers` (v4): cizí auta Spolu (`x`, `y`, `heading`, `layer`, `halfLength`, `halfWidth`),
plní je klient Spolu každý snímek; nejsou to tělesa, nenarážejí, neodstrkují a provoz je neobjíždí
(jen za nimi čeká). Bez Spolu je seznam prázdný a provoz jede jako ve v3.
`traffic.live` (v8): `false` = cíl 0, `addCar` nic, jedoucí auta odjedou (Vypínač provozu).
`traffic.solid = false` udělá z hráče ducha (žádné srážky, nárazy ani čekání za ním); nastavuje ho
autopilot měření D1 (`specs/bench.md`), který auta neobjíždí.

## Hraniční případy

- Hrana s nulovou délkou: auto ji projede v jednom kroku.
- Semafor s jedinou skupinou (všechny přístupy v ose): skupina 1 nemá přístupy, auta čekají jen svou
  červenou.
- Hráč stojí v pruhu: auto za ním zastaví a čeká (hráče neobjíždí); hráč ho může odtlačit (krok 7).
- Cizí auto stojí v pruhu (v4): auto za ním čeká, dokud neodjede; odtlačit ho nejde. Cizí auto
  vjede do auta provozu: nic se nestane (duch), auto provozu jede dál, jen před sebou ho vidí jako
  překážku.
