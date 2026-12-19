# Uložení hry

**version: 5** · P0 (formát a migrace, vektory `vectors/save.json`) + P2 (úložiště, kdy se ukládá) ·
schéma `schema/save.schema.json` (verze uložení 6) · plán: METROPOLE_PLAN 4, M1 bod 11,
DUALSTACK 2 („formát uložení“ je P0) · parita F-025

## Účel

Lokální uložení postupu hráče, stejný JSON v obou klientech: hotovost, auta, Pas, nejlepší výsledky
miniher, stav feedu, NPC a nastavení. Bez cloudu a bez účtu (METROPOLE_PLAN 3). Jedno uložení na
město (`cityId`).

## Formát (verze 6)

Spec v2 (M2-S3): uložení verze 3 přidává `stations` (odemčené stanice metra, `specs/travel.md`).
Spec v3 (M2-S5): uložení verze 4 přidává `souvenirs` (suvenýry na poličce, `specs/shops.md`).
Spec v4 (M2-S7): uložení verze 5 přidává `upgrades` a `looks` (tuning a vzhled aut, `specs/garage.md`).
Spec v5 (M28 Závody): uložení verze 6 přidává `race` (body licence, rekordy, poháry a počítadla
závodů v tomto městě, `specs/race.md`).

```
{
  version: 6,
  cityId: "nyc",
  cash: int ≥ 0,
  cars: [carId],          // vlastní auta v pořadí, jak přibyla (stav cars.owned)
  car: carId,             // auto, se kterým hráč vyjede; vždy prvek cars
  stamps: ["kind:id"],    // razítka Pasu v pořadí získání (specs/passport.md)
  best: {minigameId: {stars, score}},
  plays: {spotId: int},   // dohrané smyčky na spotu (obtížnost, specs/loop.md)
  feed: {prefs: {engine: int}, visits: {spotId: int}, districts: [jméno čtvrti]},
  npc: {vibe: {characterId: int}, contacts: [characterId], recent: [skitId]},
  settings: {scheme: "a" | "b" | "c", night: bool},
  stations: [spotId],     // odemčené stanice metra v pořadí odemknutí (specs/travel.md); chybí = []
  souvenirs: [spotId],    // koupené suvenýry v pořadí koupě (specs/shops.md); chybí = []
  upgrades: {carId: {slot: int}},   // úrovně vylepšení (specs/garage.md); chybí = {}
  looks: {carId: {part: int}},      // vzhled aut (specs/garage.md); chybí = {}
  race: {                           // závody v tomto městě (specs/race.md); chybí = prázdné
    pts: int,                       // body licence získané v tomto městě
    starts: int, finishes: int, wins: int, podiums: int,
    fastest: int,                   // závody s nejrychlejším kolem (trofej)
    held: int,                      // dny s rekordem dne (jen Spolu, trofej)
    takedowns: int, clean: int,     // sestřely celkem, výhry se srážkami bez škrábnutí (trofeje derby)
    records: {trackId: {ms, lap}},  // osobní rekord závodu a kola na trati (ms > 0)
    cups: {trackId: 1 | 2 | 3}      // nejlepší umístění na trati: 1 zlato, 2 stříbro, 3 bronz
  }
}
```

- **Objevené památky a čtvrti** jsou razítka `landmark:*` a `district:*` ve `stamps` (zvláštní pole
  nemají, aby nebyly dva zdroje pravdy). Feed z nich bere `discovered` pro bonus za neobjevenou
  památku (`specs/feed.md`).
- Ukradené auto se neukládá: když hráč řídí cizí auto (`stolen`), uloží se `car = cars[0]`.
- `best` se mění jen zlepšením: víc hvězd, nebo stejně hvězd a vyšší skóre (`specs/loop.md`).
- **Licence** závodů je součet `race.pts` ze všech uložení měst (klient je sečte, třída a úroveň
  počítače: `specs/race.md` `award`). Trofej Grand Tour = `race.finishes > 0` v uložení každého
  města, které hráč má; Mistr města = `cups` 1 na všech třech tratích města.
- Prázdné `race` = `{pts: 0, starts: 0, finishes: 0, wins: 0, podiums: 0, fastest: 0, held: 0,
  takedowns: 0, clean: 0, records: {}, cups: {}}`.

## Verze 1 (M1 kostra)

```
{version: 1, cityId, cash, stamps: [..], cars: [carId], best: {id: {stars, score}}}
```

## Modul `save` (P0)

Normalizace a migrace jsou pravidla, aby oba klienti ze stejného JSON načetli stejný stav.

### Config

`{cityId, startCash, startOwned: [carId], startCar, cars: [carId]}` – `start*` z `cars.*` v tuningu,
`cars` = id všech aut katalogu (`content/cars/`).

### Stav

Normalizované uložení verze 6 (tvar výše).

### init(config, seed)

Čerstvé uložení: `version 6`, `cityId`, `cash = startCash`, `cars = startOwned` (jen známá, bez
duplicit), `car = startCar`, je-li v `cars`, jinak `cars[0]`; ostatní prázdné (`{}`, `[]`),
`settings = {scheme: "a", night: false}`, `stations = []`, `souvenirs = []`, `upgrades = {}`, `looks = {}`, `race` prázdné. `seed` se nepoužívá.

### Akce `{by: "player", op: "load", save: <cokoli>}`

Výsledný stav = `normalize(save)`:

1. `save` není objekt, `version` není 1 až 6, nebo `cityId ≠ config.cityId` → čerstvé uložení.
2. Kontrola typů (podle verze): chybějící povinné pole nebo pole špatného typu (číslo místo
   řetězce, desetinné číslo místo celého, …) → čerstvé uložení. Povinná pole verze 1: `cash`,
   `stamps`, `cars`, `best`; verze 2 až 6 všechna pole formátu kromě nepovinných `stations` a
   `souvenirs` (chybí = `[]`; jsou-li, musí to být seznam řetězců) a `upgrades` a `looks` (chybí =
   `{}`; jsou-li, musí to být objekt, jehož hodnoty jsou objekty celých čísel) a `race` (verze 6;
   chybí = prázdné; je-li, musí to být objekt, jeho počítadla celá čísla, `records` objekt objektů
   `{ms, lap}` celých čísel a `cups` objekt celých čísel; chybějící počítadlo = 0, chybějící
   `records`/`cups` = `{}`).
3. **Migrace 1 → 2:** `cash`, `stamps`, `best` se převezmou, `cars` z verze 1, `car = cars[0]`
   (po kroku 4), `plays`, `feed`, `npc` prázdné, `settings` výchozí.
   **Migrace 2 → 3:** vše se převezme, `stations = []`.
   **Migrace 3 → 4:** vše se převezme, `souvenirs = []`.
   **Migrace 4 → 5:** vše se převezme, `upgrades = {}`, `looks = {}`.
   **Migrace 5 → 6:** vše se převezme, `race` prázdné. Výsledek je vždy verze 6.
4. Normalizace (všechny verze):
   - `cash = max(0, cash)`;
   - `cars`: jen id z `config.cars`, bez duplicit (první výskyt); prázdné → jako v `init`;
     `car ∉ cars` → `cars[0]`;
   - `stamps`: bez duplicit (první výskyt) – neznámá razítka zahodí až Pas (`specs/passport.md`);
   - `best`: `stars` oříznuté do 0–3;
   - `plays`, `feed.visits`: záporné hodnoty → 0;
   - `settings.scheme` mimo `a`, `b`, `c` → `a`;
   - `stations`: bez duplicit (první výskyt); neznámé stanice zahodí až `travel` (`load`);
   - `souvenirs`: bez duplicit (první výskyt); neznámé zahodí až `shops` (`load`);
   - `upgrades`, `looks`: záporná čísla → 0; neznámá auta, sloty, části a hodnoty mimo rozsah
     zahodí až `garage` (`load`).
   - `race`: záporná počítadla → 0; `records` se zahodí, když `ms ≤ 0` nebo `lap ≤ 0`; `cups` mimo
     1–3 se zahodí; neznámé tratě zahodí až klient (seznam tratí je v balíčku).
   - Klíče map se ve výstupu řadí (porovnání po kódových jednotkách), aby byl JSON stejný.

`legalActions` → `[]`, `aiAction` neexistuje, `result` → `null`.

## Úložiště (P2)

- **W:** IndexedDB, databáze `metropole`, store `save`, klíč `save:<cityId>`, hodnota = JSON
  řetězec. Když IndexedDB není (soukromé okno, chyba), `localStorage` pod stejným klíčem.
- **F:** soubor `save-<cityId>.json` v adresáři dokumentů aplikace (`path_provider`,
  `getApplicationDocumentsDirectory`). Zápis přes dočasný soubor a přejmenování (atomicky).
  SQLite z původního plánu odkládáme: jedno malé JSON uložení ho nepotřebuje.
- Nečitelný soubor / záznam = čerstvé uložení (normalizace výše), hra nespadne.

## Kdy se ukládá

- po každém výsledku smyčky (`specs/loop.md`),
- po koupi auta a po výběru auta v garáži, po koupi suvenýru,
- při pozastavení aplikace (F `AppLifecycleState.paused`/`inactive`, W `visibilitychange` → hidden
  a `pagehide`),
- načte se jednou při startu, před prvním snímkem (auto, razítka, hotovost, feed, NPC, nastavení).
- Ladicí panel (F tuning panel, W `?debug` tlačítko) má „Smazat uložení“: zapíše čerstvé uložení
  a znovu načte hru.

## Hraniční případy

- Uložení jiného města → čerstvé uložení tohoto města (to druhé zůstává pod svým klíčem).
- Auto z uložení, které už v katalogu není → zahozeno; žádné nezbude → start z tuningu.
- Verze vyšší než 6 (novější hra) → čerstvé uložení, v paměti; přepíše se až dalším uložením.

## Verze

- 5 – uložení verze 6: `race` (body licence, počítadla, rekordy a poháry závodů), migrace 5 → 6.
- 4 – uložení verze 5: `upgrades`, `looks`.
- 3 – uložení verze 4: `souvenirs`.
- 2 – uložení verze 3: `stations`.
- 1 – formát, normalizace, migrace 1 → 2.
