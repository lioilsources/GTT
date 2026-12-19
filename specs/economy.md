# Ekonomika: odměna, odtah, pokuta

**version: 6** · P0 · vektory `vectors/economy.json` · plán: METROPOLE_PLAN 4 („Výsledek minihry“,
„Hotovost“, „Žádný fail state“), 7.4 (pokuta), M1 bod 11; v2: odměny Spolu se stropy
(`Prompts/07-METROPOLE_COOP_PLAN.md` C10, `specs/coop.md` v4); v3: dík za cedulku (`specs/coop.md` v5); v4:
odměny společných her (výhra, cíl týmu, dojetí konvoje, `specs/coop.md` v6); v5: skupinová fotka na srazu
(`specs/coop.md` v7); v6: závody (`op: race`, sestřely, denní strop; `specs/race.md`,
`Prompts/10-METROPOLE_RACES_PLAN.md` kap. 8)
· parita F-025

## Účel

Hotovost za výsledek smyčky (minihra po jízdě), poplatek za odtah rozbitého auta a pokuta od
policie. Oba klienti musí ze stejného výsledku spočítat **stejnou** částku, proto jsou pravidla
celočíselná a bez náhody. Čísla jsou v `content/tuning.yaml` pod `economy` (a jízdní část odměny
pod `feed`, aby karta feedu ukazovala stejné číslo, jaké hráč dostane za 3★).

Hotovost je jedno číslo (`Save.cash`). Za běhu ho drží stav modulu `cars` (`specs/cars.md`, kvůli
`buy`); klient před každou akcí ekonomiky vezme `cash` ze stavu aut, akci použije a nové `cash`
zapíše zpět. Nákup auta v garáži jde dál přes `cars` (`buy`, cena = `price` auta).

## Stav

```
{
  cash: int,         // ≥ 0
  earned: int,       // součet všech odměn za sezení
  paid: int,         // součet zaplacených poplatků a pokut
  last: {op, amount, base, trip, band, first},  // rozpis poslední akce (pro výsledkovou obrazovku)
  coop: {day, total, pairs: {peer: int}, duo},  // v2: odměny Spolu za UTC den `day`
  race: {day, total, won}                       // v6: odměny závodů za UTC den `day`
}
```

`last` po `init` je `{op: "", amount: 0, base: 0, trip: 0, band: 0, first: 0}`. `coop` po `init`
je kopie `config.coop` (v2), `race` kopie `config.race` (v6). U `tow` a `fine` je
`amount` zaplacená částka a ostatní části jsou 0.

## Config

```
{cash, base, enginePct: {engine: int}, starPct: [4 int], scoreBands: [int…], bandBonus: [int…],
 firstBonus, firstMinStars, rewardBase, rewardPerMin, driveDmPerS, towFee,
 coopHighFive, coopConvoy, coopDuo, coopPairCap, coopDayCap, coopThanks, coopWin, coopTeam, coopArrive,
 coopMeetPerCar, coopMeetCap, coop,
 raceBase, racePlacePct: [8 int], raceSoloPct, raceFirstWin, raceTakedown, raceDayCap, race}
```

- `cash` – hotovost na začátku (ze stavu aut).
- `base`, `enginePct`, `starPct`, `scoreBands`, `bandBonus`, `firstBonus`, `firstMinStars`, `towFee`
  z `economy.*` (camelCase). `enginePct` chybějícího enginu = 100.
- `rewardBase`, `rewardPerMin`, `driveDmPerS` z `feed.*` (stejný vzorec jako `reward` karty feedu).
- `scoreBands` vzestupně; `bandBonus` má o jeden prvek víc než `scoreBands`.
- v2: `coopHighFive`, `coopConvoy`, `coopDuo`, `coopPairCap`, `coopDayCap` z `economy.coop_*`;
  v3: `coopThanks` z `economy.coop_thanks` (chybí-li v configu, je 0); v4: `coopWin`, `coopTeam`,
  `coopArrive` z `economy.coop_win`, `coop_team`, `coop_arrive` (chybí-li, jsou 0); v5: `coopMeetPerCar`,
  `coopMeetCap` z `economy.coop_meet_per_car`, `coop_meet_cap` (chybí-li, jsou 0).
  `coop` je uložený stav odměn Spolu (`{day, total, pairs, duo}`); chybí-li, je
  `{day: -1, total: 0, pairs: {}, duo: false}`. Klient ho drží mimo uložení města (W
  `localStorage` `metropole:coopEco`, F v S6), aby stropy platily i po znovunačtení.
- v6: `raceBase`, `racePlacePct`, `raceSoloPct`, `raceFirstWin`, `raceTakedown`, `raceDayCap` z
  `economy.race_*` (chybí-li, jsou 0 a `racePlacePct` osm nul). `race` je uložený stav odměn
  závodů (`{day, total, won}`); chybí-li, je `{day: -1, total: 0, won: false}`. Klient ho drží
  mimo uložení města jako `coop` (W `localStorage` `metropole:raceEco`, F soubor nastavení), aby
  denní strop platil ve všech městech a po znovunačtení.

## Akce

Všechny `{"by": "player", "op": …}`:

- `{op: "reward", engine, stars, score, first, driveDm, aborted}` – výsledek smyčky. `engine`
  z katalogu miniher, `stars` 0–3, `score` celé číslo, `first` = hráč tuhle minihru ještě nikdy
  nedohrál s aspoň 1★ (v uložení nemá `best` nebo má `best.stars = 0`), `driveDm` = `distDm`
  přijaté karty feedu, která vedla na tenhle spot (0 = bez karty), `aborted` = hráč hru vzdal.
- `{op: "tow"}` – odtah rozbitého auta (systém poškození zatím není; klient volá jen háček).
- `{op: "fine", amount}` – pokuta od policie (`amount ≥ 0`, posílá policejní feature).
- `{op: "coop", kind, peer, day}` (v2) – odměna Spolu: `kind` `highfive` (plácnutí), `convoy`
  (úsek konvoje), `duo` (první společná minihra dne), v3: `thanks` (dík za cedulku: platí ho
  děkující i autor, každý s `peer` = id toho druhého), v4: `win` (výhra společné hry proti sobě,
  u stolu nebo ve Sprintu), `team` (splněný cíl týmu, platí oba), `arrive` (konvoj dojel spolu do
  čtvrti, platí oba), v5: `meet` (skupinová fotka na srazu, navíc `cars` = počet aut na fotce, celé
  číslo ≥ 1; `peer` = `meet:<hodina srazu>`); `peer` = id druhého hráče (hex, neprázdný
  řetězec); `day` = UTC den (`floor(t / 86400)` z času serveru, celé číslo ≥ 0).
- `{op: "race", place, finished, solo, takedowns, day}` (v6) – výsledek závodu (`specs/race.md`):
  `place` 1–8 z výsledného pořadí, `finished` = hráč dojel, `solo` = v poli nebyl žádný jiný
  člověk (sám proti počítači), `takedowns` = sestřely hráče v závodě se srážkami (celé číslo ≥ 0),
  `day` = UTC den jako u `coop` (bez sítě z místních hodin).

## Pravidla

`÷` je celočíselné dělení nezáporných čísel (dolů).

### init(config, seed)

`cash = config.cash`, `earned = 0`, `paid = 0`, `last` prázdné. `seed` se nepoužívá.

### apply – reward

1. Když `aborted` nebo `stars = 0`: všechny části 0, `amount = 0` (hotovost beze změny).
2. Jinak:
   - `base = (config.base × enginePct[engine] ÷ 100) × starPct[stars] ÷ 100`
   - `trip = driveDm > 0 ? (rewardBase + (driveDm ÷ driveDmPerS) × rewardPerMin ÷ 60) × starPct[stars] ÷ 100 : 0`
     (při 3★ a `starPct[3] = 100` přesně `reward` karty feedu)
   - `band = bandBonus[k]`, kde `k` = počet prahů `scoreBands` ≤ `score`
   - `first = (first a stars ≥ firstMinStars) ? firstBonus : 0`
   - `amount = base + trip + band + first`
3. `cash += amount`, `earned += amount`, `last = {op: "reward", amount, base, trip, band, first}`.

Nelegální: `stars` mimo 0–3, `score`, `driveDm` nebo `engine` špatného typu, `driveDm < 0`,
`first`/`aborted` ne bool.

### apply – tow, fine

- `tow`: `fee = min(cash, towFee)`.
- `fine`: `amount` musí být celé číslo ≥ 0 (jinak nelegální); `fee = min(cash, amount)`.
- `cash −= fee`, `paid += fee`, `last = {op, amount: fee, base: 0, trip: 0, band: 0, first: 0}`.
  Hotovost nikdy neklesne pod 0 (žádný dluh, žádný fail state).

### apply – coop (v2)

1. Když `day ≠ coop.day`: `coop = {day, total: 0, pairs: {}, duo: false}`.
2. `base` = `coopHighFive` / `coopConvoy` / `coopDuo` / `coopThanks` (v3) / `coopWin` / `coopTeam` /
   `coopArrive` (v4) podle `kind`; u `duo` je `base = 0`, když
   `coop.duo` už platí; jinak se `coop.duo = true`. v5: u `meet` je
   `base = min(coopMeetCap, coopMeetPerCar × (cars − 1))` (fotka jen s vlastním autem = 0).
3. `amount = max(0, min(base, coopPairCap − (pairs[peer] ?? 0), coopDayCap − total))`.
4. Když `amount > 0`: `pairs[peer] += amount` (chybějící klíč = 0), `total += amount`.
5. `cash += amount`, `earned += amount`, `last = {op: "coop", amount, base, trip: 0, band: 0, first: 0}`.

Nelegální: neznámé `kind`, `peer` není neprázdný řetězec, `day` není celé číslo ≥ 0, u `meet` `cars` není
celé číslo ≥ 1 (u ostatních druhů se `cars` nečte).
Stropy jsou na hráče a den, plácnutí i konvoj s jedním člověkem dohromady (`coopPairCap`), všechno
dohromady (`coopDayCap`); farmení ve dvou oknech tak dá nejvýš `coopDayCap` za den.

### apply – race (v6)

1. Když `day ≠ race.day`: `race = {day, total: 0, won: false}`.
2. `base = finished ? raceBase × racePlacePct[place − 1] ÷ 100 : 0`; když `solo`:
   `base = base × raceSoloPct ÷ 100`.
3. `first = (finished a place = 1 a ne race.won) ? raceFirstWin : 0`; při `finished` a `place = 1`
   je pak `race.won = true`.
4. `td = takedowns × raceTakedown`.
5. `amount = max(0, min(base + first + td, raceDayCap − race.total))`, `race.total += amount`.
6. `cash += amount`, `earned += amount`, `last = {op: "race", amount, base, trip: 0, band: td, first}`
   (u `race` nese `band` odměnu za sestřely). Odměny před stropem se v `last` neořezávají; ořízne
   se jen `amount`.

Nelegální: `place` mimo 1–8, `finished`/`solo` ne bool, `takedowns` nebo `day` není celé číslo ≥ 0.
Žádné sázky ani vklady (R11); vypnutý provoz odměnu nemění.

### Ostatní

- `legalActions(state)`: `[{op: "tow"}]` (odměna a pokuta závisí na světě, nevyjmenovávají se).
- `aiAction`: modul nemá soupeře (volání je chyba).
- `result(state)`: vždy `null` (modul nekončí).
- Neznámé `op` nebo `by ≠ "player"` → `IllegalAction`.

## Nákup auta (garáž)

Garáž (`specs/cars.md`) ukáže pod vlastními auty i auta na prodej: každé auto katalogu, které hráč
nemá, se jménem a cenou; tlačítko „Koupit“ je aktivní jen pro auta z `buyable` (dost hotovosti).
Koupě = akce `cars` `buy`; koupené auto se přidá do vlastních (vyjet s ním jde hned v tomtéž
seznamu). Po koupi se uloží (`specs/save.md`).

Vylepšení a vzhled aut (M2-S7) kupuje hráč taky v garáži, ale přes modul `garage`
(`specs/garage.md`), ne přes ekonomiku: ta zůstává u odměny, odtahu a pokuty a nemění se.

## Verze

- 6 – `op: race` (umístění, sám proti počítači, první výhra dne, sestřely) s denním stropem,
  `race` ve stavu a v configu. Akce v5 počítají stejně; stav má navíc `race`.
- 5 – `kind: meet` (skupinová fotka na srazu, `cars`, `coopMeetPerCar`, `coopMeetCap`) pod stejnými
  stropy; `peer` = hodina srazu, takže strop na dvojici platí na jeden sraz. Akce v4 počítají stejně.
- 4 – `kind: win`, `team`, `arrive` (společné hry, `coopWin`, `coopTeam`, `coopArrive`) pod stejnými
  stropy. Akce v3 počítají stejně.
- 3 – `kind: thanks` (dík za cedulku, `coopThanks`) pod stejnými stropy na dvojici a den. Akce v2
  počítají stejně.
- 2 – op `coop` (odměny Spolu se stropy na dvojici a den), `coop` ve stavu a v configu. Akce v1
  počítají stejně; stav má navíc `coop`.
- 1 – odměna, odtah, pokuta.

## Hraniční případy

- 0★ nebo vzdaná hra → 0 hotovosti, ale výsledková obrazovka se ukáže.
- Spot bez přijaté karty (hráč zastavil sám) → `trip = 0`.
- Odtah nebo pokuta při `cash < poplatek` → zaplatí se jen to, co hráč má.
- Neznámý engine → `enginePct = 100`.
