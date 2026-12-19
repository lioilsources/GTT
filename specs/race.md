# Závody: pravidla, pořadí, jezdci počítače, derby

**version: 2** · P0 · vektory `vectors/race.json` (zapisuje Go reference `server/coop/internal/race`
přes `coopvectors`) · plán: `Prompts/10-METROPOLE_RACES_PLAN.md` kap. 3, 5, 6, 6a, 8, 9
(Z1–Z15) · pod-plán `plans/M28_ZAVODY.md` · parita F-225

## Účel

Jeden závod ve městě (Z14) jako čistý stavový automat a dotazy nad ním: fáze, přihlášky, rošt,
kontroly, kola, pořadí za jízdy a výsledné, meze serveru, body licence, hvězdy, jezdci počítače
na kolejích (`aiPos`, Z3) a poškození v derby (kap. 6a). Stejná funkce běží v klientu bez sítě,
v klientu se Spolu (kreslení, jezdci počítače) i na serveru (Z6: fáze, pole, meze, pořadí lidí).
Kde je auto, rozhoduje svět (P1); tento modul jen počítá.

Jen celá čísla a řetězce. `÷` je celočíselné dělení **useknuté k nule** (Go `/`, Dart `~/`,
TS `Math.trunc(a / b)`); všechny mezivýsledky jsou pod 2^52. `isqrt(n) = floor(sqrt(n))` v IEEE
double jako ve `specs/route.md`. `mod` je nezáporný zbytek (`((a % n) + n) % n`). PRNG ze
`specs/prng.md`. Čas je v ms: `now` = hodiny místnosti (server: čas serveru, bez sítě místní
hodiny), závodní čas `ms` = `now − t0`.

## Trať (vstup)

Z `races.pb` (`specs/citypack.md`, zpráva `Race`) beze ztrát:

```
track: {
  pts:    [x0, y0, x1, y1, …],  // lomená čára jednoho kola v dm, od startovní čáry ve směru jízdy;
                                // je-li poslední bod roven prvnímu, zahodí se (čára je uzavřená)
  layers: [l0, l1, …],          // vrstva každého bodu (−1 tunel, 0 zem, +1 most); úsek i má vrstvu bodu i
  cps:    [0, s1, s2, …],       // kontroly: vzdálenost od startovní čáry v dm (Checkpoint.s_dm), vzestupně, cps[0] = 0
  laps:   int ≥ 1
}
```

- `n` = počet bodů (po zahození duplicitního konce), úsek `i` vede z bodu `i` do `(i+1) mod n`.
  Délka úseku `seg[i] = isqrt(dx² + dy²)`, každý úsek musí mít `seg ≥ 1` (jinak je trať neplatná).
- `cum[0] = 0`, `cum[i+1] = cum[i] + seg[i]`, **délka kola** `len = cum[n]` (P0 počítá vlastní
  celočíselnou délku; `length_dm` z balíčku je jen pro zobrazení).
- `ncp` = počet kontrol; kontrola `c ≥ 1` s `cps[c] ≥ len` se ořízne na `len − 1`.
- **Bod na čáře** `pointAt(s)` pro `0 ≤ s < len`: úsek `i` s `cum[i] ≤ s < cum[i+1]` (binární
  hledání), `t = s − cum[i]`, `x = x_i + (x_{i+1} − x_i)·t ÷ seg[i]`, totéž `y`; směr `(dx, dy)` úseku,
  vrstva `layers[i]`. Jiné `s` se nejdřív vezme `mod len`.

Server balíčky nemá (Z6, kap. 4.3): bez `track` dostane jen `ncp` a `lenDm` ze seznamu tratí
(`metro gen` → `server/coop/internal/shared`) a jezdce počítače nepočítá (níž „Bez trati“).

## Config

```
{field, offerS, gatherS, lightsS, finishWindowS, finishWindowPm, timeCapS, clockTolMs, maxDms, graceS,
 points: [8 int], license: [5 int], gridRowDm,
 ai: {sampleDm, laneDm, topDms: [5], latDms2: [5], accDms2: [5], brakeDms2: [5], paceSpreadPm,
      reactMs: [lo, hi], slips, slipMs: [lo, hi], slipDm},
 derby: {hp, dvMin, dmgPerDms, sidePm, wallPm, dmgRateS, aiHitsMax, aiHitMsPerDms, aiHitMaxMs},
 ncp, lenDm, track?}
```

Z `content/tuning.yaml` → `race` (camelCase, metry × 10 na dm a zaokrouhlit): `field`, `offer_s`,
`gather_s`, `lights_s`, `finish_window_s`, `finish_window_pm` (v2; chybí-li, je 0), `time_cap_s`, `clock_tol_ms`, `points`, `license`,
`grid_row_m`, `ai.*`, `derby.*`, `graceS = derby.grace_s`; `maxDms = round(coop.max_speed_mps × 10)`.
`ncp`, `lenDm` z trati (s `track` se `lenDm` a `ncp` berou z ní).

## Stav

```
{
  phase: "none" | "open" | "gather" | "lights" | "run" | "done",
  t0: int,            // ms hodin místnosti, kdy zhasne semafor; 0 ve fázi none
  track: int,         // index trati ve městě (pořadí races.yaml), −1 ve fázi none
  laps: int, collisions: bool, fp: int, seed: int, level: int,  // level 1–5 jezdců počítače
  slots: int,         // obsazená místa na roštu
  first: int,         // závodní čas prvního dojetí, −1
  hits: [{k, ms, dv, by}],   // nárazy do jezdců počítače v pořadí příchodu (derby)
  entries: [Entry],   // lidé v pořadí přihlášek, pak jezdci počítače
  last: string        // výsledek poslední akce: ok | busy | full | closed | pack | unknown | phase | order | bounds
}
Entry {id: string, ai: int,          // ai = −1 člověk, jinak k = 0, 1, … (id "ai<k>")
       tier: int, grid: int,         // místo na roštu, −1 dokud nestojí
       lap: int, cp: int, cpMs: int, // dokončená kola, poslední projetá kontrola v kole (0 = start), její čas
       lapMs: int, best: int,        // začátek běžícího kola, nejlepší kolo (−1)
       ms: int,                      // čas dojetí, −1
       out: "" | "gaveup" | "away" | "dnf" | "wrecked",
       hp: int, hpAt: int, td: int,  // poškození, čas poslední změny, sestřely
       wCps: int, wMs: int}          // postup a čas v okamžiku zničení
```

`init(config, seed)`: `phase none`, `t0 0`, `track −1`, `laps 0`, `collisions false`, `fp 0`,
`seed 0`, `level 1`, `slots 0`, `first −1`, `hits []`, `entries []`, `last "ok"`. Nová Entry
člověka: `grid −1`, `lap 0`, `cp 0`, `cpMs 0`, `lapMs 0`, `best −1`, `ms −1`, `out ""`, `hp 0`,
`hpAt 0`, `td 0`, `wCps 0`, `wMs 0`.

Postup `cps(e) = e.lap · ncp + e.cp` (kolik kontrol projel; dojetí = `laps · ncp`).

## Akce

Každá akce nejdřív nastaví `last = "ok"`. Odmítnutí jen nastaví `last` a stav jinak nemění.
Akce s `now` nejdřív zavolají `tick(now)` (kromě `cp`, `damage`, `hp`, viz níž).

### tick `{op: "tick", now}`

Opakuj, dokud se fáze mění:

- `open` a `now ≥ t0 − gatherS·1000` → `gather` + **doplnění pole**.
- `gather` a `now ≥ t0 − lightsS·1000` → `lights`: lidé s `grid = −1` v pořadí přihlášek dostanou
  další volná místa (`grid = slots++`).
- `lights` a `now ≥ t0` → `run`; všem lidem `lapMs = 0`, `cpMs = 0`.
- `run` → `done`, když `now ≥ t0 + timeCapS·1000`, nebo jsou v poli **aspoň dva lidé** (Entry
  s `ai = −1`, i ti, kdo už mají `out`), `first ≥ 0` a `now ≥ t0 + first + okno(first)`, nebo jsou
  **všichni usazení**: každý člověk dojel (`ms ≥ 0`) nebo má `out`, a s `track` každý jezdec
  počítače v čase `now − t0` dojel nebo je zničený.
- **Okno po vítězi** (v2) `okno(first) = max(finishWindowS·1000, first · finishWindowPm ÷ 1000)`:
  roste s délkou závodu. Sám proti počítači (jeden člověk) okno neplatí: na nikoho se nečeká,
  závod skončí dojetím, vzdáním nebo stropem (M28-R6: pomalejší hráč dojel jen zřídka do 45 s
  a dostal nedojel).
- `done` a `now ≥ t0 + (timeCapS + finishWindowS)·1000` → stav po `init` (místo ve městě je volné).

V `run` se před testem přepočte `first` = nejmenší `ms` lidí, s `track` i jezdců počítače, kteří
v čase `now − t0` dojeli (`aiPos.finish`).

**Doplnění pole** (vstup do `gather`): `h` = počet lidí; `level = tiers[(h − 1) ÷ 2] + 1`, kde
`tiers` jsou `tier` lidí seřazené vzestupně (dolní medián, plán kap. 5); pak `field − h`
jezdců počítače `k = 0, 1, …` s `id "ai<k>"`, `tier = level − 1`, `grid = h + k` (stojí za lidmi).
`slots` se nemění (místa lidí jsou `0 … h−1`).

### announce `{op: "announce", id, track, laps, collisions, fp, tier, seed, now, alone}`

- Fáze není `none` → `last = "busy"` (klient ukáže `raceBusy`, server pošle `RaceOpen` běžícího).
- Jinak `track`, `laps`, `collisions`, `fp`, `seed` z akce; `entries = [člověk id s tier]`.
  `alone` (sám v místnosti nebo bez sítě, Z4): `phase gather`, `t0 = now + gatherS·1000` a hned
  doplnění pole. Jinak `phase open`, `t0 = now + (offerS + gatherS)·1000`.

### join `{op: "join", id, fp, tier, now}`

- Fáze není `open` → `closed`. Už přihlášený → `ok` beze změny.
- Lidí je `field` → `full`. `fp ≠ fp závodu` → `pack`. Jinak přidat člověka na konec lidí.

### ready `{op: "ready", id, now}`

Ve fázi `open`, `gather` nebo `lights`: člověk s `grid = −1` dostane `grid = slots++` (kdo přijede
dřív, stojí vpředu). Neznámé `id` → `unknown`; jiná fáze → `phase`; už stojí → `ok` beze změny.

### cp `{op: "cp", id, lap, cp, ms, now}` – projetá kontrola

Pořadí: kontrola se posoudí ve fázi před `tick`, pak `tick(now)`.

1. Fáze není `run` → `phase`. Neznámý člověk → `unknown`. Dojel nebo má `out` → `order`.
2. Očekávaná kontrola: `next = e.cp + 1`, je-li `< ncp`, jinak `0` (uzavírá kolo). Starší nebo
   stejná (`lap < e.lap`, nebo `lap = e.lap`, `cp ≥ 1` a `cp ≤ e.cp`) → `order`, beze změny
   (opakovaná zpráva).
3. **Meze** (Z6, plán kap. 10), porušení = `out = "dnf"`, `last = "bounds"`:
   `lap ≠ e.lap` nebo `cp ≠ next`; `ms ≤ e.cpMs`; `|ms − (now − t0)| > clockTolMs`; u `cp = 0`
   čas kola `ms − e.lapMs < lenDm · 1000 ÷ maxDms`.
4. Jinak `e.cp = cp`, `e.cpMs = ms`. U `cp = 0`: `lapT = ms − e.lapMs`, `best = best < 0 ? lapT :
   min(best, lapT)`, `lap += 1`, `lapMs = ms`; když `lap = laps`: `ms(e) = ms` (dojel). `cp` po
   uzavření kola zůstává 0.

Klient bez sítě volá `cp` s `now = t0 + ms`.

### leave `{op: "leave", id, why, now}` – vzdání nebo odpojení

`why` `gaveup` (tlačítko `raceGiveUp`) nebo `away` (odpojení delší než `race.away_s`, posoudí volající).

- `open`, `gather`: člověk se vyřadí ze seznamu (jeho místo na roštu zůstane prázdné). Nezbude-li
  žádný člověk, stav po `init`.
- `lights`, `run`: nedojel a bez `out` → `out = why`.
- Jinak beze změny. Neznámé `id` → `unknown`.

### close `{op: "close"}`

Stav po `init` (server: všichni lidé po `RaceEnd` odešli).

### damage `{op: "damage", id, dv, kind, by, now}` – derby, náraz vlastního auta (kap. 6a)

Bez `tick` předem. Odmítne (`phase`), když `collisions` je vypnuté, fáze není `run` nebo
`now − t0 < graceS·1000`; neznámý člověk → `unknown`; dojel nebo má `out` → `order`.

- `pm` podle `kind`: `car` 1000, `side` (boční a zadní náraz od soupeře) `sidePm`, `wall` `wallPm`.
- `hp = min(derby.hp, hp + max(0, dv − dvMin) · dmgPerDms · pm ÷ 1000)`, `hpAt = now`.
- Když `hp = derby.hp`: `out = "wrecked"`, `wCps = cps(e)`, `wMs = now − t0`; je-li `by` jiný
  člověk v závodě (útočník, posoudí svět), `by.td += 1` (**sestřel**).

Pak `tick(now)`.

### hp `{op: "hp", id, hp, now}` – vlastní poškození od klienta (server, `RaceDmg`)

Stejné podmínky jako `damage`. Meze (mimo = `bounds`, zpráva se zahodí, stav beze změny):
`hp < e.hp`, `hp > derby.hp`, nebo `hp > e.hp` a `now − e.hpAt < dmgRateS·1000` (nejvýš jedno
zvýšení za `race.derby.dmg_rate_s`). Jinak `e.hp = hp`, `hpAt = now`; při `hp = derby.hp`
zničení jako u `damage` (bez sestřelu). Pak `tick(now)`.

### hit `{op: "hit", k, ms, dv, by, now}` – náraz do jezdce počítače (`RaceHit`)

Odmítne (`phase`) bez `collisions`, mimo `run` nebo při `ms < graceS·1000`; `k` není jezdec
počítače → `unknown`; jezdec už má `aiHitsMax` nárazů → `bounds`. Jinak připojit `{k, ms, dv, by}`
na konec `hits`. Účinek počítá `aiPos`. Pak `tick(now)`.

## Dotazy (stav nemění, krok vektoru má místo stavu odpověď)

### standings `{op: "standings", now, s?}` → `{rows: [Row]}`

Pořadí za jízdy, po `done` výsledné. `s` (nepovinné) = mapa `id → dráha v kole v dm` pro kreslení
(průmět nakreslené polohy na čáru); bez `s` se dráha nepoužije u nikoho.

Řádek `Row {id, ai, place, lap, cps, cpMs, ms, best, out, hp, td}`. Jezdci počítače se počítají
z `aiPos(k, now − t0)` (u nich `out` = `"wrecked"` když je zničený, `td 0`, `s` = jejich `s`);
bez `track` se vynechají. `td` člověka = `e.td` + počet zničených jezdců počítače, jejichž
zničující náraz má `by = id`.

Řazení (stabilně, první rozdílný klíč):

1. skupina: dojel (`ms ≥ 0`) 0 · jede (`out ""`) 1 · zničený 2 · `gaveup`, `away`, `dnf` 3;
2. skupina 0: `ms` vzestupně; skupina 1: `cps` sestupně, s `s` dráha sestupně, `cpMs`
   vzestupně; skupina 2: `wCps` sestupně, `wMs` sestupně; skupina 3: nic;
3. `grid` vzestupně (`−1` jako 99) — shoda času = dřívější místo na roštu.

`place` = pořadí od 1. Ve fázi `done` je to **výsledné pořadí**; kdo do konce nedojel, je podle
postupu (skupina 1), vzdání a odpojení poslední.

### aiPos `{op: "aiPos", k, ms}` → poloha jezdce počítače (kap. 5, 6a)

Vstup: `track` z configu, `level`, `seed`, `grid` a `hits` jezdce `k` ze stavu, závodní čas `ms`.
Výstup `{lap, s, x, y, dx, dy, layer, cps, cpMs, d, finish, wrecked, hp, best}`.

**Start za čarou:** `row = grid ÷ 2`, `back = (row + 1) · gridRowDm`. Jezdec jede dráhu `D` od
svého místa na roštu do `end = back + laps · len`; na čáře je `s(D) = (D − back) mod len`.

**Uzly profilu:** `M = ceil(end / sampleDm)`, `D_m = min(m · sampleDm, end)` pro `m = 0 … M`,
`d_m = D_{m+1} − D_m`.

**Limit v uzlu:** `A = pointAt(s(D_m) − sampleDm)`, `B = pointAt(s(D_m))`, `C = pointAt(s(D_m) +
sampleDm)`; `a = |AB|`, `b = |BC|`, `c = |CA|` (isqrt), `cross = (B−A) × (C−B)`. `cross = 0` →
`lim = top`; jinak `lim = min(top, isqrt(lat · a · b · c ÷ (2 · |cross|)))` (`v² = lat · R`,
`R = abc / 2|cross|`); `lim = max(lim, 1)`. `top`, `lat`, `acc`, `brake` = `topDms`, `latDms2`,
`accDms2`, `brakeDms2` na indexu `level − 1`.

**Rychlost:** `v_0 = 0`; dopředu `v_{m+1} = min(lim_{m+1}, isqrt(v_m² + 2 · acc · d_m))`; dozadu
pro `m = M−1 … 1`: `v_m = min(v_m, isqrt(v_{m+1}² + 2 · brake · d_m))` (`v_M` a `v_0` zůstávají).

**Jezdec:** `r = Prng(seed XOR k)`; `pace = 1000 − paceSpreadPm + r.nextInt(2 · paceSpreadPm + 1)`;
`react = reactMs[0] + r.nextInt(reactMs[1] − reactMs[0] + 1)`; pak pro kolo `l = 0 … laps−1`
a zaváhání `j = 0 … slips−1`: `p = r.nextInt(len ÷ sampleDm)`, `δ = slipMs[0] +
r.nextInt(slipMs[1] − slipMs[0] + 1)`; zaváhání začne v uzlu `m0 = (back + l·len) ÷ sampleDm + p`
a rozloží se na `w = max(1, slipDm ÷ sampleDm)` úseků `m0 … m0+w−1` (jen `< M`): každý dostane
`δ ÷ w`, první navíc `δ − w · (δ ÷ w)`.

**Časy uzlů:** `T_0 = 0`, `T_{m+1} = T_m + (2 · d_m · 1000 ÷ max(1, v_m + v_{m+1})) · 1000 ÷ pace +
slip_m`. `T` roste ostře.

**Nárazy (derby):** nárazy z `hits` s tímto `k` v pořadí `ms` (shoda: pořadí v `hits`), nejvýš
`aiHitsMax`. Postupně: náraz v čase `h`, kdy jezdec už dojel nebo je zničený, se nepočítá.
Jinak `hp += max(0, dv − dvMin) · dmgPerDms`; při `hp ≥ derby.hp` je `hp = derby.hp` a jezdec je
**zničený** v čase `w = h` (stojí, okno se nepřidá). Jinak okno zpomalení: `δ = min(aiHitMaxMs,
dv · aiHitMsPerDms)`, `start = max(h, konec předchozího okna)`, konec `= start + 2δ` (polovina
rychlosti po `2δ`, okna se nepřekrývají).

**Vlastní čas** `e(t) = t − react − Σ okna min(δ, max(0, t − start) ÷ 2)` (neklesající).
Inverze `e⁻¹(τ)` = nejmenší celé `t ≥ 0` s `e(t) ≥ τ` (binární hledání v `[0, τ + react + Σ 2δ]`).

**Poloha v čase `ms`:** `t = min(ms, w)` u zničeného, jinak `ms`; `τ = e(t)`.
`τ ≤ 0` → `D = 0`. `τ ≥ T_M` → `D = end`, `finish = e⁻¹(T_M)`. Jinak uzel `m` s
`T_m ≤ τ < T_{m+1}` a `D = D_m + (τ − T_m) · d_m ÷ (T_{m+1} − T_m)`. `finish = −1`, dokud nedojel.

**Výstup:** `d = D`; `x0 = D − back`; `lap = x0 < 0 ? 0 : min(laps, x0 ÷ len)`; `s = x0 mod len`;
`cps = x0 < 0 ? 0 : (dojel ? laps · ncp : lap · ncp + #{c ≥ 1 : cps[c] ≤ s})`; `cpMs` = čas
poslední projeté kontroly (`0`, když žádná): její dráha `Dc` → `τc` lineárně mezi uzly
(`T_m + (Dc − D_m) · (T_{m+1} − T_m) ÷ d_m`) → `e⁻¹(τc)`; `best` = nejkratší dokončené kolo
(`e⁻¹` na drahách `back + l·len`), `−1` bez kola. Poloha: `pointAt(s)` posunutá kolmo o
`off = (k mod 3 − 1) · laneDm` (kladně vlevo): `x += −dy · off ÷ seg`, `y += dx · off ÷ seg`
(`seg` = délka úseku, `dx, dy` jeho směr); `layer` úseku. Zničený: `wrecked true`, stojí na místě
zničení.

Bez `track` (server) dotaz `aiPos` neexistuje (chyba).

### aiName `{op: "aiName", k, adj, noun}` → `{adj, noun}`

Jméno jezdce počítače ze seznamů jmen lidí (`specs/coop.md` „Jméno“, `adj` a `noun` = délky
seznamů): `r = Prng((seed + 7919 · (k + 1)) mod 2^32)`; `adj = r.nextInt(adj)`, `noun =
r.nextInt(noun)`. Vždy se štítkem `raceAiTag` a barvou `color.race.ai` (Z1).

### award `{op: "award", place, finished, pts}` → `{points, stars, pts, tier, up, level}` (kap. 8)

`points = finished ? points[place − 1] : 0` (`place` 1–8); `pts` = nový součet licence
(`pts + points`); `tier` = největší `i` s `license[i] ≤ pts` (0 = D … 4 = S); `up` = `tier` je
vyšší než před připsáním (karta `raceLicenseUp`); `level = tier + 1` (úroveň počítače v příštím
závodě). Hvězdy pro smyčku: `place 1` 3★, `2–3` 2★, jinak dojel 1★, nedojel 0★.

Licence je součet `race.pts` ze všech uložení měst (`specs/save.md` v5), klient je sečte.

### track `{op: "track"}` → `{len, cps, n}`

Délka kola, oříznuté kontroly a počet bodů podle „Trať“; kontrola shody `races.pb` s P0.

## Bez trati (server)

Server zná jen `ncp` a `lenDm` (Z6). Fáze, přihlášky, rošt, kontroly lidí, meze, `damage`, `hp`
a `hit` (jen uloží) počítá stejně; jezdce počítače nepočítá (`first` a „všichni usazení“ jen
z lidí, `standings` jen lidé). Klient seřadí jezdce počítače sám (`RaceEnd` nese pořadí lidí).

## Vektory

`vectors/race.json`: každý případ má `config` a `seed`; kroky jsou akce a dotazy v pořadí. U akcí je
`state` celý stav po akci, u dotazů odpověď. Trať ve vektorech je syntetická (obdélník se
zaoblenými rohy a osmička), ne z balíčku. Zapisuje `go run ./cmd/coopvectors` (server/coop).

## Verze

- 1 – fáze, přihlášky, rošt, kontroly a kola, meze, pořadí, jezdci počítače (`aiPos`, nárazy),
  derby (`damage`, `hp`, `hit`, sestřely), licence a hvězdy (`award`), jména (`aiName`).
- 2 – okno po vítězi jen s aspoň dvěma lidmi a úměrné času vítěze (`finishWindowPm`, M28-R6);
  ostatní akce počítají stejně.
