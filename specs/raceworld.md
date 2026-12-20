# Závod ve světě (klient)

**version: 5** · P1 (průběh, rošt, kontroly, mimo trať, protisměr, návrat, derby sám; scénáře
`scenarios/race/`) + P2 (kreslení, HUD, aplikace Závody, mapa, zvuk) · pravidla P0 `specs/race.md`
(modul `race`) · plán `Prompts/10-METROPOLE_RACES_PLAN.md` kap. 3, 6, 6a, 7, 8, 9 · pod-plán
`plans/M28_ZAVODY.md` · navazuje na `specs/citypack.md` v8 (`races.pb`), `specs/economy.md` v6
(`op: race`), `specs/save.md` v5 (`race`), `specs/traffic.md` v8 (vypínač, Z5), `specs/travel.md`
(střih), `specs/flow.md` (vyproštění) · parita F-226 (průběh), F-227 (HUD a výsledky), F-228
(aplikace Závody, mapa, Nastavení), F-229 (derby sám) · v2 (M28-R4): hostitel Spolu nad
`specs/coop.md` v8 (protokol 6), nabídka a pilulka cizího závodu, přihláška, derby mezi lidmi, konec
z `RaceEnd`, rekordy tratí · parita F-230 · v3 (M28-R5): pozvánka `INVITE_RACE` s tratí
(`specs/coop.md` v9, `THING_RACE`), odveta přes server · parita F-233

## Účel

Jak klient s pravidly P0 jede jeden závod ve městě: vypsání, nájezd, rošt, semafor, kontroly,
kola, pořadí, mimo trať, výsledky, odměny a uložení. Tato verze popisuje závod **bez sítě** (Z4):
sám proti počítači, i se srážkami (derby, kap. 6a). Závod Spolu (R4) dodá jen jiného
**hostitele** (níž), zbytek klienta zůstává.

Kde je auto, rozhoduje svět (fyzika `specs/drive.md`); P1 část níž počítá z polohy auta jen
události (kontrola, mimo trať, protisměr, usazení na rošt) a volá akce P0. Čísla jsou v
`content/tuning.yaml` → `race` (P1 a P2 klíče tabulka níž), texty `race*` v `i18n/`, barvy
`design/tokens.json` → `color.race`.

## Trať v klientu

Z `races.pb` (`specs/citypack.md` v8, zpráva `Race`) po načtení města (soubor chybí = město bez
tratí: aplikace Závody ukáže `raceNoTracks`, nic jiného se neděje):

- **P0 trať** `{pts, layers, cps, laps}` podle `specs/race.md` „Trať“ (`cps` =
  `checkpoints[].s_dm`). Bod shodný s předchozím (úsek nulové délky, v balíčcích R1 jsou) se zahodí
  i se svou vrstvou; délky a kontroly se tím nemění.
- **Geometrie v metrech** pro svět: lomená čára `points / 10` (uzavírací bod se zahodí), kumulovaná
  délka po úsecích (float), vrstva úseku = vrstva jeho počátečního bodu.
- **Bod kontroly** `c`: bod čáry v `cps[c] / 10` m; **poloviční šířka** `w_c` = polovina šířky
  nejbližší ponechané hrany grafu do `race.via_search_m` (žádná → `race.grid_width_m / 2`).
- **Průmět** polohy auta na čáru: nejbližší bod úseků se stejnou vrstvou skupiny (tunel −1 / ostatní,
  jako kreslení) v okně `±race.project_window_m` kolem posledního průmětu; po přesunu (střih, návrat)
  a na začátku se hledá po celé čáře. Výsledek: dráha v kole `s` (m), vzdálenost `dist`, vrstva a směr
  úseku. Okno drží průmět na správné větvi u křížení osmičky.
- **Rošt** = `grid[0..7]` (řada `i ÷ 2`, 0 vpředu; sloupec `i mod 2`), **nájezd** = `staging`.

## Hostitel

Závod drží **hostitel**: stav P0 (`Race`), hodiny `now` (ms) a akce `announce`, `ready`, `cp`,
`leave`, `damage`, `hit`. Klient volá akce jen přes hostitele a stav čte z něj.

- **Místní hostitel** (bez sítě, sám v místnosti, `?solo`): hodiny = herní čas závodu v ms (součet
  kroků světa od vypsání), akce se hned použijí na místní `Race`; `announce` s `alone = true`,
  `seed` náhodný, `tier` = třída licence hráče, `fp` z `races.pb`. **Pauza** (otevřený překryv,
  `specs/pause.md`) herní čas nezvětšuje, takže sám proti počítači pauza závod zastaví (kap. 6).
- **Hostitel Spolu** (v2, níž „Závod Spolu“): hodiny = čas serveru, akce = zprávy, stav ze
  zpráv serveru; pauza čas nezastaví.

Id hráče v závodě je `"me"` u místního hostitele (Spolu: `id` zařízení v hex, 32 malých znaků).

## Průběh (P1)

1. **Vypsání** (`raceAnnounce`, cesty z kap. 3): aplikace Závody (výběr trati a přepínač
   `raceCollisions`, výchozí vypnuto, K13), kontextová akce u startu trati (`race-announce`, auto do
   `race.marker_m` od startovní čáry ve vrstvě trati),
   ladicí panel a `?race=<id>` (jen s `?debug`). Vypsat nejde ve fázi P0 jiné než `none`
   (`raceBusy`), při hledanosti > 0 (`raceWantedBlock`), během minihry ani světové minihry.
   Kolo `laps` = `Race.laps` z balíčku. Odveta `raceRematch` vypíše stejnou trať se stejnou volbou
   srážek.
2. **Uzavřená trať** od vypsání do konce závodu: `TrafficSwitch.suppressed = true` (Z5); po konci
   (`done` nebo vzdání) zpět `false`. Telefon se zavře, běžící navigace se zruší.
3. **Nájezd:** cesta po silnici od auta ke startovní čáře (`specs/route.md`, jako navigace) delší
   než `race.stage_far_m`, nebo žádná → **střih** jako `specs/travel.md` „Přesun“ (karta s ikonou
   závodu a textem `raceStaging` po `travel.cut_s`, zdarma) na `staging`. Pak tichá navigace na start
   (`raceNavStart`). `?race=<id>` (F `--dart-define=RACE=<id>`) místo toho postaví auto rovnou
   na místo roštu 0 (bez nájezdu).
4. **Sběr** (`gather`): pilulka `raceToGrid` s odpočtem do `T0 − race.lights_s`.
5. **Usazení na rošt:** auto ve vrstvě trati do `race.grid_zone_m` od kteréhokoli místa roštu a
   pomaleji než `race.grid_stop_mps` → akce `ready`; P0 přidělí místo `grid`. Auto se **postaví** na
   to místo (nové tělo, rychlost 0, natočení místa) a **stojí**: vstup jízdy = plná brzda a ruční
   brzda, bez plynu a řízení (`hold`), kamera, rádio a klakson fungují. Text `raceOnGrid`.
6. **Semafor** (`lights`, od `T0 − lights_s·1000`): kdo nestojí, je postaven na své místo (P0 mu
   místo dá v `tick`). Světlo `i = 0…4` svítí od `T0 − lights_s·1000 + i·race.lights_step_ms`, každé
   s pípnutím (`race.beep_hz`, `race.beep_ms`).
7. **Start** v `T0`: světla zhasnou, tón `race.go_hz` po `race.go_ms`, `hold` skončí, běží čas.
   Předčasný start nejde (do `T0` drží `hold`).
8. **Jízda** (níž), **konec**, **výsledky**.

Navigace z kroku 3 končí příjezdem na rošt; během jízdy se navigace nepoužívá (čára trati).

## Jízda (P1)

Každý snímek světa (po kroku fyziky) s polohou auta `{x, y, heading, speed, layer}` a závodním
časem `ms = now − T0` (celé ms):

- **Kontrola:** očekávaná `next` (`cp + 1`, po poslední `0`). Projetí = auto ve vrstvě kontroly a
  vzdušně do `race.cp_radius_m + w_next` od bodu kontroly → akce `cp {lap, cp: next, ms}` (P0
  kontrolu posoudí). U `next = 0` je to konec kola (`lap + 1`); po `laps` kolech **cíl**.
- **Vynechaná kontrola:** auto na trati (ne mimo) má průmět `s` dál než `race.missed_cp_m` za bodem
  očekávané kontroly (ve směru jízdy, v témže kole) → stav **vynechal**: text `raceMissedCp`, šipka a
  čára k bodu kontroly. Skončí projetím té kontroly nebo návratem.
- **Mimo trať** (Z15): `dist > race.off_track_m`, nebo skupina vrstvy auta ≠ skupina úseku průmětu
  (nájezd na most se s vrstvou čáry nemusí krýt metr po metru) → hned
  text `raceOffTrack` a šipka zpět k průmětu. Trvá-li to déle než `race.off_track_s` (herní čas),
  **návrat**.
- **Protisměr:** úhel mezi natočením auta a směrem úseku průmětu větší než `race.wrong_way_rad` při
  rychlosti aspoň `race.wrong_way_min_mps`, déle než `race.wrong_way_s` → text `raceWrongWay`
  (dokud trvá).
- **Návrat na trať:** tlačítko `raceToTrack` (kontextová akce `race-track`, jen v `run`), vyproštění
  (`specs/flow.md`: místo „Na silnici“ a automatického vyproštění) a pád do vody (místo odtahu,
  bez poplatku) postaví auto na **poslední projetou kontrolu** `cp` v jejím bodě, natočené po
  trati, rychlost 0. Před první kontrolou je to startovní čára. Čas běží dál, poškození zůstává.
- **Pořadí za jízdy:** `standings(now, s)`, kde `s = {me: průmět · 10}` jen když je hráč na trati
  (jinak bez `s`). Jezdci počítače z `aiPos`.
- **Mezičas** na kontrole (pilulka): vedoucí jiný než hráč → rozdíl `ms` hráče a `cpMs` vedoucího
  na téže kontrole (`raceSplitLeader`); hráč vede a má osobní rekord trati `r` → rozdíl proti
  `r.ms · d ÷ (laps · len)`, kde `d` je ujetá dráha závodu k té kontrole (`raceSplitBest`).
- **Nejrychlejší kolo** závodu: nové minimum `best` v řádcích → toast `raceFastestLap`.
- **Cíl hráče:** toast `raceFinish` s místem. Pak jede auto volně (bez `hold`), závod běží do `done`.

### Konec

- Fáze P0 `done` → výsledky. **Sám proti počítači** se na `done` nečeká: když hráč dojede, vzdá nebo
  je zničený, klient spočítá konec předem: `end = min(T0 + time_cap_s·1000, T0 + poslední dojetí jezdců
  počítače)`, nejméně dojetí hráče (v4: okno po vítězi sám neplatí, `specs/race.md` v2) (časy dojetí z `aiPos.finish`,
  zničení se nemění), stav posune `tick(end)` a výsledek je `standings(end)`. Jezdci počítače, kteří
  do `end` nedojeli, se řadí podle postupu v `end`.
- Jinak (hráč jede, vedoucí dojel) a v poli jsou aspoň dva lidé: pilulka ukazuje odpočet
  `raceFinishWindow` do `T0 + first + okno(first)` (`specs/race.md` „tick“). Sám proti počítači
  odpočet není, hráč dojede vždy (do stropu).
- **Vzdání** `raceGiveUp` (v telefonu, který je pauza: akce na domovské obrazovce a v aplikaci
  Závody) → akce `leave {why: gaveup}` a konec jako výš.
- Po výsledcích (`raceDone` i `raceRematch`) se stav hostitele zavře (`close`), trať se otevře.

### Výsledky a odměny

1. **Pódium** (P2): na `race.podium_s` scéna kreslená kódem: tři auta (barva auta, u počítače
   `color.race.ai`) na stupních 2-1-3 v barvách `color.race.silver|gold|bronze`, konfety
   `color.race.confetti`. Klepnutí přeskočí.
2. **Tabulka:** místo, jméno (hráč `raceYou`, počítač jméno `aiName` + štítek `raceAiTag`), čas
   nebo `raceOut*`, nejlepší kolo, se srážkami sestřely. Tlačítka `raceRematch` a `raceDone`.
3. **Odměny** (jednou za závod, při zobrazení výsledků): `award {place, finished, pts}`
   (`pts` = součet `race.pts` všech uložení měst, `specs/save.md` v5) → `racePoints`, při `up` karta
   `raceLicenseUp`; hotovost `economy op race {place, finished, solo: true, takedowns, day}`
   (den UTC, stav dne ve W v `localStorage` `metropole:raceEco`, v F v `game_settings.json` klíč `raceEco`) → `raceReward`.
4. **Uložení** (`save.race` města, hned): `pts`; `starts + 1`; dojel → `finishes + 1`; 1. místo
   `wins + 1`; 1.–3. `podiums + 1`; nejrychlejší kolo závodu je hráčovo → `fastest + 1`;
   `takedowns + td`; vítězství se srážkami a poškozením pod `race.derby.clean_max` → `clean + 1`;
   `records[track id]` = menší `ms` a menší `lap` (jen po dojetí; nový rekord → toast
   `racePersonalBest`); `cups[track id]` = lepší (menší) z dosavadního a místa 1–3.

## Během závodu (P1)

Od vypsání do výsledků je závod světová minihra smyčky (`loop.inWorldGame`): minihra, Foťák,
garáž, obchod a bar, budka, taxi, metro a zkušební jízda nejdou (`specs/loop.md`). Skok a boost
fungují. Policie stojí s provozem (Z5; vypsat jde jen bez hledanosti, takže po závodě je hledanost
stejná jako před ním). Nabídky (`raceSettingOffers`) se týkají jen cizích závodů (R4).

## Derby sám (P1, kap. 6a)

Jen se srážkami (`collisions`):

- **Jezdec počítače** je ve fázích `run` a `done` kinematické těleso (obdélník `traffic.car_length_m`
  × `traffic.car_width_m` × `car_scale`) v poloze `aiPos`, srážkové jen ve vrstvě hráče (jinak
  bez masky), jako tramvaj: hráče odrazí, nic ho neposune. Do `T0 + race.derby.grace_s` nemá masku.
- **Náraz hráče do jezdce** (začátek kontaktu): `dv` = rychlost sbližování podél normály
  kontaktu v dm/s (zaokrouhleno). Útočník = ten, kdo se do normály pohybuje rychleji. Hráč útočník →
  `damage {kind: car, by: ""}` a `hit {k, ms, dv, by: me}`; jinak `damage {kind: side}` a `hit {k, ms,
  dv, by: ""}`. Dva nárazy téhož jezdce blíž než `race.derby.hit_gap_ms` se počítají jednou.
- **Náraz do zdi a budovy** (kontakt s budovou, zábradlí mostu nebo tunelu) rychlostí do zdi aspoň
  `dv_min` → `damage {kind: wall}`.
- **Zpomalení:** nejvyšší rychlost auta × `1 − (1 − slow_pm/1000) · clamp((hp − slow_from) / (derby.hp −
  slow_from), 0, 1)` (`slow_from`, `slow_pm` z `race.derby`).
- **Zničení hráče** (`out = wrecked`): auto stojí (`hold`), toast `raceWrecked`, konec jako výš.
  **Zničený jezdec počítače** stojí na místě a zmizí po `race.derby.wreck_hide_s`; jeho zničení
  hráčem (`by = me`) → toast `raceTakedown`.
- HUD: pruh poškození u pilulky (`color.race.damage` na `damageBg`), ve věži přeškrtnutí zničených.

## Kreslení a HUD (P2)

- **Čára trati** na overlay (jako čára navigace, `specs/phone.md`) jen úseky ve skupině vrstvy hráče
  (tunel / ostatní): pás `race.line_width_m` v `color.race.line`, šipky `color.race.chevron` po
  `race.chevron_m` ve směru jízdy. Plně dalších `race.line_ahead_m` od průmětu hráče, zbytek kola
  `color.race.lineFar`. Před `run` celá čára slabě, od startu.
- **Odbočky** (v5): na křižovatkách je vždy vidět, kudy trať vede.
  - **Křižovatka** = uzel grafu na trati s aspoň jedním **špatným výjezdem**: hrana od uzlu (bez
    schodů, ve skupině vrstvy trati), jejíž směr v `race.turn_probe_m` se od trati (zpět i vpřed) liší
    aspoň o `turn_same_rad` a po které se jde od uzlu (dál po nejrovnější hraně), až je
    `barrier_gap_m` za okrajem silnice trati. Výjezd, který dojde zpět na uzel trati nebo je
    po `barrier_walk_m` pořád vedle ní, špatný není (spojky uvnitř křižovatky, souběžné pásy). Uzly
    do `turn_merge_m` od sebe po trati jsou jedna křižovatka, zábrany blíž než 4 m jedna zábrana.
  - **Směr** = rozdíl směru trati `turn_span_m` za křižovatkou a před ní: pod `turn_slight_rad` rovně,
    pod `turn_sharp_rad` mírně vlevo / vpravo, od `turn_uturn_rad` otočka, jinak vlevo / vpravo.
  - **Šipka v HUD** pod pilulkou závodu (jen v `run`, do cíle hráče, ne mimo trať ani po vynechané
    kontrole): nejbližší odbočka, která není rovně, do `turn_show_m` a před cílem závodu, s textem
    `raceTurnDist` (po 10 m, k začátku křižovatky); jinak šipka rovně bez vzdálenosti. Barva `color.race.turn`.
  - **Zábrana** přes každý špatný výjezd křižovatek do `barrier_ahead_m` před hráčem a té, na které
    je: pruh přes celou šířku silnice (na šikmém výjezdu jen po okraj silnice trati) hluboký `barrier_depth_m`, pruhy po `barrier_stripe_m`
    v `color.race.barrier|barrierAlt`. Jen kresba, auto projede (mimo trať řeší návrat).
- **Kontrola:** příčný pruh přes silnici (`2 · w_c`) v `color.race.checkpoint` u další kontroly.
- **Start a cíl:** šachovnicový pruh přes silnici (`color.race.start|startDark`), místa roštu jako
  obdélníky, brána: příčka nad startem s pěti světly (`lightOn|lightOff`); stejných pět světel velce
  v HUD nahoře během `lights`.
- **Jezdci počítače** jako cizí auta Spolu (`specs/coop.md` „Kreslení“) bez kroužku, auto
  `carIds[(3k + 1) mod N]` (pořadí `content/cars/`), lak `k mod 6 + 1`, bez srážek průsvitně
  `race.ai_alpha`; jméno se štítkem `raceAiTag` nad autem do `race.label_m`.
- **Jméno jezdce** `k`: `raceAiName` (`specs/race.md`), přídavné jméno `coopAdj_i` a podstatné
  `coopNoun_j`. Když už `i` má jezdec s menším `k`, bere se první volné `(i + 1) mod A`, … (A =
  počet přídavných jmen) – jména v jednom závodě se neopakují.
- **Věž pořadí** u levého okraje: pozice, barevná tečka (hráč `color.race.me`, počítač
  `color.race.ai`), jméno, odstup na poslední společné kontrole (`+1.2 s`, kolo navíc `+1 kolo`; záporný se
  nezobrazuje). Na
  výšku první tři a hráč se sousedy, nejvýš `race.tower_rows_portrait` řádků; na šířku všech 8.
- **Pilulka závodu:** pozice `racePos`, kolo `raceLap`, čas; mezičas a poškození pod ní.
- **Šipky na okraji** k nejbližšímu jezdci před hráčem a za ním (jako šipky k lidem Spolu).
- **Zvuk** (P2): pípnutí a tón startu syntézou (sinus s krátkým náběhem a doběhem), bez nahrávek;
  rádio hraje dál.
- Bezpečné okraje (`env(safe-area-inset-*)`), na výšku i na šířku; vše se vejde od 320 × 568 px.

## Aplikace Závody, mapa, Nastavení (P2)

- **Závody** (`app_races`): licence `raceLicense` (třída `raceTier0…4`, body), tři tratě města
  (`race_<id>_title`, druh `raceKind_<kind>`, `raceTrackInfo`, osobní rekord, pohár), u každé
  `raceAnnounce` a přepínač `raceCollisions`. Když závod běží: jeho trať, `raceBusy` a
  `raceGiveUp`. Bez tratí `raceNoTracks`.
- **Mapa:** obrysy tratí (`color.race.lineFar`, další závod `color.race.line`) a body startů
  (`raceMapStart`); klepnutí do `race.map_tap_px` od startu = tichá navigace na start.
- **Nastavení:** `raceSettingOffers` (výchozí zapnuto), W `localStorage` `metropole:raceOffers`
  (≠ `0`), F `game_settings.json` klíč `raceOffers`; vypnuto = žádné karty ani pilulka cizích
  závodů (R4), vlastní tlačítko funguje.
- **Ovladač:** tlačítka výsledků a aplikace jsou fokusovatelná (`specs/gamepad.md`); kontextové
  akce `race-announce` a `race-track` jsou v pořadí X / Y před `loop-play`.

## Závod Spolu (v2, M28-R4)

Spolu je připojené (`specs/coop.md` „Klient“) a server hlásí protokol 6 a víc (`Welcome.protocol`):
vypsání jde přes server (`RaceNew`), jinak místní hostitel jako dosud (bez sítě, `?solo`, starší
server). Je-li hráč v místnosti sám, server nabídku přeskočí (`alone`) a průběh je stejný jako sám,
jen s časem serveru.

**Zrcadlo stavu.** Hostitel Spolu drží P0 `Race` **s tratí** (jezdci počítače z `aiPos`, Z3) a plní ho
ze zpráv:
- `RaceOpen` (vlastní závod): `t0 = start_ms`, trať, kola, srážky, `fp`; fáze jen dopředu (ne `done`).
  `phase RACE_NONE` (závod skončil bez `RaceEnd`, restart serveru) = konec bez výsledků.
- `RaceField`: `entries` znovu = lidé v pořadí `racers` (P0 id = `id` v hex, `tier`, `grid`; postup se
  zachová) a za nimi `ai` jezdců počítače `k = 0…ai−1` s `tier = level − 1`, `grid = lidí + k`; `seed`,
  `level`, `t0`, `laps`. S `ai > 0` je fáze aspoň `gather` (vlastní `tick` už pole nedoplní).
- `RaceState`: řádky lidí (`lap`, `cp`, `cpMs`, `ms`, `best`, `out`, `hp`, `td`, `wCps`, `wMs`). Vlastní řádek jen když
  není pozadu za zrcadlem (vlastní kontroly se do zrcadla zapíšou hned) nebo má `out` (meze serveru).
- `RaceHit`: `hits` zrcadla = nárazy serveru v pořadí příchodu (`by` = id závodníka `by − 1`, 0 = `""`)
  a za nimi vlastní nárazy, které ještě nepřišly zpátky (ozvěna se shodou `k, ms, dv` je nahradí).
  Limit `ai_hits_max` tak u všech rozhoduje stejné pořadí.
- Hodiny: `now()` = čas serveru (`Welcome`/`Pong`). Vlastní `tick` zrcadla posouvá fáze časem, ale
  **`done` jen z `RaceEnd`**: pak `end_ms` je čas výsledků a `standings(end_ms)` dává u všech klientů
  stejné řádky (lidé z posledního `RaceState`, počítač z `aiPos`), takže stejné pořadí.

**Akce:** `announce` → `RaceNew{track, laps, collisions, fp, tier, ncp, len_dm}` (`ncp`, `len_dm` z P0
trati) a zrcadlo `announce` s `alone = false`, `seed 0` do příchodu `RaceOpen`/`RaceField`;
`ready` → `RaceReady` nejvýš jednou za sekundu, dokud `RaceField` nedá místo; `cp` → do zrcadla a
`RaceCp` (jen přijatá); `leave` → `RaceLeave`; `damage` → do zrcadla a `RaceDmg{hp}` nejvýš jednou za
`race.derby.dmg_rate_s` (zbytek v dalším kroku); `hit` → do zrcadla (čeká na ozvěnu) a `RaceHit{by: 1}` jako útočník, jinak `by: 0`; `close` po
`RaceEnd` → `RaceLeave` (hráč zavřel výsledky). `RaceRefuse` během vypsání: `BUSY` → toast `raceBusy`
a ukáže se běžící závod (nabídka nebo pilulka), `FULL` → `raceFull`, `PACK` → `raceUpdateCity`,
`CLOSED` → `raceBusy`; vlastní závod pak končí bez výsledků.

**Cizí závod** (`RaceOpen` od jiného hráče, fáze `open`, hráč není v poli, nabídky zapnuté
`raceSettingOffers`, hráč nejede vlastní závod):
- **Karta** `raceOfferTitle` (`track`) a `raceOfferBody` (`km`, `laps`, `time` do `T0`), ikona srážek
  (`raceCollisions`), tlačítka `raceGo` a `raceNotNow`; jednou za závod. Počká, dokud hráč hraje
  minihru, je v zápase nebo má otevřený překryv; po `T0 − gather_s` (fáze už není `open`) se neukáže.
- **Pilulka** `racePill` (`track`, `time` do `T0`) v HUD, dokud je fáze `open`; klepnutí = přihláška.
- **Přihláška** (`raceGo`, pilulka): hostitel Spolu pošle `RaceJoin{race, fp, tier}`; jakmile přijde
  `RaceField` s vlastním `id`, běží průběh od kroku 2 (uzavřená trať, nájezd, střih). Odmítnutí jako
  u vypsání.
- Aplikace Závody ukazuje závod místnosti: ve fázi `open` přihlášku (`raceGo`), jinak `raceLive` a
  `raceBusy`; tlačítko `raceAnnounce` je pak skryté.

**Během závodu Spolu:** pauza čas nezastaví (`shared`); konec čeká na `RaceEnd` (žádný předpočet).
Ostatní lidé v poli jsou cizí auta Spolu (kroužek, jmenovka); server je posílá plnou četností.
Ve věži a výsledcích mají jméno z `RaceField` (`coopName`, barva `color.race.me` jen hráč, ostatní
lidé barvou svého kroužku `color.coop.rings`), počítač dál se štítkem `raceAiTag`.

**Derby mezi lidmi** (kap. 6a, se srážkami): každý klient řeší srážky jen svého auta. Soupeř z pole je
kinematické těleso (obdélník auta, kategorie tramvaje jako jezdec počítače) v poloze **poslední přijaté
polohy** posunuté o `rychlost · min(stáří, race.derby.extrap_ms)` ve směru jízdy, srážkové jen ve
vrstvě hráče a od `T0 + race.derby.grace_s`; poloha starší než `race.derby.stale_ms` = bez masky (duch,
žádný náraz od teleportu). Náraz do soupeře = vlastní `damage {kind: car | side, by: ""}` jako u
jezdce počítače (útočník podle rychlosti do normály); soupeř si svůj náraz spočítá sám. Sestřely mezi
lidmi se ve verzi 2 nepočítají (server dostává jen `hp`; přiznaná mez, sestřely počítače platí).

**Výsledky Spolu:** odměny jako sám (`solo: false`). `RaceEnd.record` s vlastním `id` a vlastním časem
→ toast `raceRecordAll` (rekord trati), jinak u rekordu dne `raceRecordDay`. Aplikace Závody ukazuje u
trati `raceRecordLine` (`time`, `name`) rekordu trati z `Board.races` (ptá se `BoardGet` při otevření).

**Výpadek spojení** během závodu: hostitel přepne na místní dojetí (`shared = false`): konec se spočítá
jako sám proti počítači a výsledek je místní (server mezitím hráče po `race.away_s` vyřadí).

## Pozvánka na závod (v3, M28-R5)

Plán kap. 3 cesta 2: pozvánka v kole signálů dělá totéž co tlačítko `raceAnnounce` a nese trať.
Platí, jen když závody jdou přes server (Spolu připojené, server protokolu 6); jinak kolo signálů
zve jako dosud na památku (`coopSig_inviteRace`, `THING_LANDMARK`).

- **Věc pozvánky** = trať `THING_RACE` (index v `races.yaml` města): je-li v místnosti závod ve fázi
  `open` (cizí nebo vlastní), jeho trať; jinak trať, jejíž start je autu nejblíž (vzdušně). Město bez
  tratí: tlačítko je neaktivní. Text tlačítka, toastu i karty `coopSig_inviteRaceTrack` (`track` = jméno
  trati), na kartě jako u ostatních pozvánek `coopInviteFrom`.
- **Odeslání:** nejdřív akce jako `raceAnnounce` na té trati (se srážkami podle posledního přepínače
  aplikace Závody): bez závodu v místnosti vypsání (`RaceNew`), s otevřeným cizím přihláška, s vlastním
  nic. Když to nejde (`raceBusy`, `raceWantedBlock`, závod místnosti už jede), pozvánka se nepošle a
  ukáže se důvod. Pak `Signal{INVITE_RACE, to, thing: THING_RACE}` (komu i komu kolem jako ostatní
  pozvánky).
- **Příjem:** karta pozvánky (`coopGo`, `coopNotNow`) jako u ostatních pozvánek; trať mimo seznam města
  = pozvánka se zahodí. Karta nabídky (`raceOfferTitle`) téhož závodu se po ní už neukáže (jedna karta;
  pozvánka přijde po `RaceOpen` téhož vypsání). `coopGo` → `ACCEPT` a přihláška do otevřeného závodu místnosti na té trati
  (jako `raceGo`); když už otevřený není, toast `raceBusy` a tichá navigace na start té trati. Pozvánka
  bez závodu nedává žádnou výhodu: pole, rošt i odměny jsou stejné jako z nabídky.
- **Zvoucí po `ACCEPT`:** jen toast `coopInviteGoing` (do závodu už je přihlášený, navigace se nemění).
- **Odveta** `raceRematch` (výsledky) je `raceAnnounce` téže trati se stejnou volbou srážek: se Spolu
  tedy `RaceNew`, který ve fázi `done` závod místnosti nahradí (`specs/coop.md` v8); ostatním přijde
  nabídka jako u každého vypsání.

## Čísla (`race`, P1 a P2)

| klíč | význam | default |
|---|---|---|
| `grid_zone_m` | dosah místa roštu pro usazení | 10.0 |
| `project_window_m` | okno průmětu kolem posledního | 150.0 |
| `missed_cp_m` | průmět za očekávanou kontrolou = vynechaná | 40.0 |
| `wrong_way_rad` | úhel proti trati | 1.9 |
| `wrong_way_min_mps` | protisměr jen v pohybu | 1.0 |
| `marker_m` | kontextová akce u startu | 25.0 |
| `tower_rows_portrait` | řádky věže na výšku | 5 |
| `podium_s` | scéna pódia | 5.0 |
| `beep_hz`, `beep_ms`, `go_hz`, `go_ms` | zvuk semaforu | 660.0, 160, 1320.0, 450 |
| `ai_alpha` | jezdec počítače bez srážek | 0.7 |
| `label_m` | jméno nad jezdcem do | 120.0 |
| `map_tap_px` | klepnutí na start v mapě | 24.0 |
| `derby.hit_gap_ms` | nejkratší odstup nárazů téhož jezdce | 300 |
| `derby.wreck_hide_s` | zničený jezdec počítače zmizí po | 3.0 |

## Scénáře (`scenarios/race/`)

Syntetická trať v prvním vstupu scénáře (`track_m` uzavřená čára v m, `cps_m`, `grid_m`,
`half_width_m`, `laps`, `seed`, `level`) bez světa a fyziky: auto je bod, který plní příkazy
`op` (`along` jede po čáře rychlostí `speed_mps` s bočním posunem `lane_m`; `reverse` jede po čáře
proti směru; `stop`; `jump` přeskočí na dráhu `s_m`; `to_track` stiskne `raceToTrack`; `contact`
náraz `{kind, dv_dms, k}`) po krocích `1/60 s`; `hold` klientu zastaví bod. Měří se události klientu.
Hodnoty nahrává W (vedoucí klient), F je přehraje.

| scénář | co ověřuje |
|---|---|
| `grid_hold` | usazení na místo 0, světla od `T0 − 5 s`, uvolnění v `T0` |
| `off_track_cut` | mimo trať hned, návrat po `off_track_s` na poslední kontrolu, rychlost 0 |
| `wrong_way` | protisměr po `wrong_way_s` |
| `missed_cp` | vynechaná kontrola se nezapočítá, návrat na start |
| `solo_laps` | dvě kola, cíl, čas a místo proti počítači |
| `derby_wreck` | nárazy do zničení, místo za jedoucími |

## Verze

- 1 – závod sám proti počítači (W vede): hostitel, průběh, rošt, semafor, kontroly, mimo trať,
  protisměr, návrat, konec a výsledky, odměny a uložení, derby sám, kreslení, aplikace, mapa.
- 2 – závod Spolu (M28-R4, W vede): hostitel Spolu (zrcadlo, `done` z `RaceEnd`), nabídka a pilulka
  cizího závodu, přihláška, odmítnutí, derby mezi lidmi, rekordy tratí, výpadek spojení.
- 3 – pozvánka na závod (M28-R5): `INVITE_RACE` s tratí (`THING_RACE`, `specs/coop.md` v9) vypíše
  nebo přihlásí jako `raceAnnounce`, karta pozvánky přihlásí do závodu místnosti; odveta přes server.
- 4 – ladění (M28-R6): sám proti počítači bez okna po vítězi (hráč vždy dojede do stropu), Spolu
  okno úměrné času vítěze (`specs/race.md` v2).
- 5 – odbočky (dogfooding 2026-12-20): šipka další odbočky v HUD a zábrany přes špatné výjezdy křižovatek.
