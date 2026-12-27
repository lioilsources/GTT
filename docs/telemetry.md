# Anonymní statistiky

Appka Metropole (klient F) posílá malou sadu anonymních událostí přes
[`ol1n_telemetry`](https://github.com/lioilsources/Ol1nTelemetry), aby bylo vidět, co dělají noví
hráči v první relaci, které minihry a města se hrají, kdy hráči odcházejí a jak dopadají nákupy měst.
Pravidla jsou ve [specs/telemetry.md](../specs/telemetry.md). Tenhle soubor je **slovník událostí**:
konstanta `metropoleDictionary` (`app/lib/telemetry/telemetry.dart`) a tento dokument uvádějí přesně
stejné události a vlastnosti a `app/test/telemetry_test.dart` selže, když se rozejdou.

Nová událost nebo vlastnost je změna zásad soukromí (`web/public/privacy.html`) a odpovědí
o soukromí v obchodech ([store-listing.md](store-listing.md)). Napřed se ptát vlastníka; slovník se
mění nejvýš jednou za vydání. Webová verze (klient W) nic neměří.

## Pravidla

Platí pravidla `ol1n_telemetry` beze změny (viz jeho README):

- **Žádný trvalý identifikátor.** Žádné ID instalace, zařízení ani reklamy. Relace má náhodné
  128bitové ID jen v paměti; neodeslané události ve frontě ho nesou a po odeslání mizí. Anonymní ID
  Spolu se k událostem nikdy nepřidává.
- **Kohorty se počítají v zařízení.** Ven jdou jen pásma.
- **Jen výčty, pásma a čísla.** Žádný volný text, jméno ze Spolu, kód party, poloha auta ani model
  zařízení. Id měst a miniher jsou konstanty katalogu (`CityId`, `MinigameId`).
- **Bez klíče se nic neposílá.** Bez `TELEMETRY_KEY` a `https` `TELEMETRY_HOST` se nic nezaznamená
  ani neodešle a vypínač v Nastavení je skrytý. Lokální buildy, forky a testy jsou tiché.
- **Hra na měření nečeká**, **vypnutí hned smaže frontu** a **měření neřídí hru**: hra z něj nic
  nečte. Hra jen volá háčky `MetropoleTelemetry` (`telemetry` v `app/lib/telemetry/telemetry.dart`).
- Fronta leží v souborech appky (`FileTelemetryStore`, složka `telemetry` v podpůrném adresáři appky).

## Obrazovky

Hra má jednu obrazovku; stav hlásí `game_screen.dart` při každé změně telefonu a smyčky:
`drive` (jízda), `minigame` (minihra přes celou obrazovku), `result` (karta výsledku smyčky),
`phone` (domovská obrazovka telefonu, tedy pauza) a aplikace telefonu podle `PhoneAppId`: `feed`,
`map`, `taxi`, `garage`, `passport`, `camera`, `contacts`, `wallet`, `travel`, `races`, `radio`,
`settings`. Minihry ve světě (taxi, drift, sprint) běží na obrazovce `drive`.

## Minihry

Minihra je tok `minigame_start` / `minigame_end` (`LoopController.start` a výsledek smyčky):

- `minigame_start`, když smyčka minihru spustí (příjezd na místo, tlačítko Hrát, karta v baru,
  Galerie); `world` = minihra ve světě (taxi, drift, sprint).
- `minigame_end` s výsledkem smyčky: `done` (dohraná, `stars` 0–3), `cancel` (opuštěná, nebo ji
  zahodila cesta do jiného města), `background` (appka odešla do pozadí a proces se už nevrátil).
- Závody (`specs/race.md`) se zatím neměří.

## Nákupy

Nákup města je tok `purchase_start` / `purchase_end` (`CityShop.buy`): `ok` (koupeno), `cancel`
(platba zrušena), `error` (obchod odmítl nebo se platba neotevřela; navíc `error_shown`
`purchase_failed`), `unavailable` (obchod nedal cenu, offline; navíc `error_shown`
`store_unavailable`), `pending` (čeká na schválení mimo appku), `background` (appka odešla
během nákupu a nevrátila se).

`paywall_view` jde při otevření aplikace Cesty, když se města prodávají a aspoň jedno jde koupit
(`for_sale` = kolik).

## Aktivace

`activation` (jednou za instalaci): první minihra dohraná do konce (`done`).

## Funkce

| Funkce | Kdy |
|---|---|
| `restore` | tlačítko Obnovit nákupy v aplikaci Cesty |
| `city_download` | stažení města, které je zdarma nebo už koupené |
| `city_remove` | smazání staženého města |

## Společné vlastnosti

Jdou s každou událostí.

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `app_version` | výčet | verze appky (`kAppVersion`) |
| `platform` | výčet | `ios`, `android`, `macos`, `windows`, `linux`, `other` |
| `lang` | výčet | `cs`, `en` |
| `session_band` | výčet | `1`, `2`, `3-5`, `6-10`, `11+` |
| `days_band` | výčet | `0`, `1`, `2-6`, `7-29`, `30+`, `pre` |
| `first_session` | ano/ne | |
| `tester` | ano/ne | build s `--dart-define=TESTER=true` |

## Události

### `app_open`

Studený start, nebo nová relace po víc než 30 minutách v pozadí (jádro).

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `start` | výčet | `cold`, `resume` |
| `session_band_first` | ano/ne | |
| `days_band_first` | ano/ne | |
| `day_first` | ano/ne | |
| `week_first` | ano/ne | |
| `month_first` | ano/ne | |
| `install_week` | číslo | nepovinné, 0–10000 |
| `day_index` | číslo | nepovinné, 0–400 |
| `campaign` | kampaň | nepovinné, `^[a-z0-9-]{1,24}$` |

### `screen_view`

Nová obrazovka (jádro).

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `screen` | výčet | obrazovky výše, `other` |
| `prev` | výčet | obrazovky výše, `other`, `none` |

### `screen_leave`

Odchod z obrazovky (jádro).

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `screen` | výčet | obrazovky výše, `other` |
| `secs` | číslo | 0–86400 |
| `actions` | číslo | 0–100000 |

### `session_pause`

Odchod do pozadí (jádro) s počtem miniher spuštěných od startu procesu.

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `active_secs` | číslo | 0–86400 |
| `screen` | výčet | obrazovky výše, `other`, `none` |
| `screen_secs` | číslo | 0–86400 |
| `minigames` | číslo | 0–100000 |

### `activation`

První dohraná minihra (jádro).

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `secs` | číslo | 0–86400 |

### `feature_use`

Funkce poprvé v relaci (jádro).

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `feature` | výčet | `restore`, `city_download`, `city_remove` |

### `feature_snapshot`

Po `app_open` 3., 6. a 11. relace (jádro).

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `f_restore` | ano/ne | |
| `f_city_download` | ano/ne | |
| `f_city_remove` | ano/ne | |
| `features_used` | číslo | 0–3 |

### `error_shown`

Chyba obchodu (jádro).

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `kind` | výčet | `store_unavailable`, `purchase_failed` |
| `screen` | výčet | obrazovky výše, `other`, `none` |

### `city_open`

Start obrazovky města: při spuštění appky, nebo po cestě z aplikace Cesty.

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `city` | výčet | `nyc`, `prague`, `tokyo`, `moscow`, `istanbul`, `rio`, `hongkong`, `havana`, `paris`, `london`, `berlin`, `rome`, `tehran`, `jakarta`, `buenosaires`, `mexicocity`, `bangkok`, `mumbai`, `sydney`, `miami`, `cairo`, `seoul` |
| `via` | výčet | `start`, `travel` |

### `minigame_start`

Smyčka spustila minihru.

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `minigame` | výčet | id z `MinigameId` (`sirky`, `oko`, `dama`, … `kriket`) |
| `difficulty` | číslo | 0–10 |
| `world` | ano/ne | minihra ve světě |

### `minigame_end`

Výsledek smyčky.

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `result` | výčet | `ok`, `cancel`, `error`, `background`, `done` |
| `secs` | číslo | 0–86400 |
| `minigame` | výčet | id z `MinigameId` |
| `stars` | číslo | 0–3 |

### `paywall_view`

Aplikace Cesty otevřená, když jde koupit aspoň jedno město.

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `for_sale` | číslo | 0–100 |

### `purchase_start`

Hráč klepl na město na prodej.

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `city` | výčet | id z `CityId` |

### `purchase_end`

Konec nákupu.

| Vlastnost | Typ | Hodnoty |
|---|---|---|
| `result` | výčet | `ok`, `cancel`, `error`, `background`, `unavailable`, `pending` |
| `secs` | číslo | 0–86400 |
| `city` | výčet | id z `CityId` |

## Čtení dat

`store-metrics report metropole` (bez testerských buildů). Užitečné řezy:

1. Trychtýř první relace: `app_open` → `minigame_start` → `activation` → druhá relace
   (`session_band_first` s pásmem `2`).
2. Kde relace končí: poslední `session_pause` relace podle `screen` a `active_secs`.
3. Minihry: `minigame_end` podle `minigame` a `result` (jak často se opouští), hvězdy podle
   `difficulty`.
4. Města: `city_open` podle `city` a `via`; `paywall_view` → `purchase_start` → `purchase_end`
   podle města.
5. Funkce: `feature_snapshot` v 6. a 11. relaci.

## Build a ruční kontrola

| `--dart-define` | Význam |
|---|---|
| `TELEMETRY_KEY` | klíč appky u příjemce; prázdný → nic se neposílá |
| `TELEMETRY_HOST` | adresa příjemce, `https`; prázdná → nic se neposílá |
| `TELEMETRY_DEBUG` | `true` vypisuje události do konzole místo odesílání |
| `TESTER` | `true` označí build jako testerský |

Release workflow (`release-ios`, `release-android`) předávají klíč a adresu z GitHub secrets
stejných jmen; chybějící secret dá tichý build. Klíč ani adresa příjemce nepatří do tohoto veřejného
repa.

```bash
(cd app && flutter run --profile --dart-define=TELEMETRY_DEBUG=true)
```

vypíše jednu událost na řádek; zahraj jednu minihru a porovnej s tímto souborem.
