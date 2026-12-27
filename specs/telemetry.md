# Anonymní statistiky

**version: 1** · P2 (klient F) · rozhodnutí vlastníka 27. 12. 2026: měření ve všech vydaných appkách

## Účel

Vlastník potřebuje vidět, jak hra žije v obchodech: kolik hráčů se vrací, které minihry a města se
hrají, kde relace končí a jak dopadají nákupy měst. Měří se balíčkem `ol1n_telemetry` (společný
pro appky ol1n) anonymně a bez trvalého identifikátoru. Slovník událostí je v
[docs/telemetry.md](../docs/telemetry.md); tahle specifikace říká, kdy se co hlásí.

## Stav

Hra si nic nedrží. Balíček si v souborech appky drží vypínač, počitadla pro pásma, frontu
neodeslaných událostí (nejvýš 500) a příznak aktivace. Háčky (`MetropoleTelemetry`) drží jen
otevřený tok minihry a nákupu a počet miniher od startu procesu.

## Akce

- Start appky: `Telemetry.init` bez čekání; `hadDataBefore` = na zařízení je uložené poslední město
  (`city.json`), tedy hraní před zavedením měření.
- Start obrazovky města: `city_open` (`via`: `start`, nebo `travel` po aplikaci Cesty).
- Změna telefonu nebo smyčky: obrazovka (`drive`, `minigame`, `result`, `phone` nebo aplikace
  telefonu).
- Smyčka spustí minihru: `minigame_start`; výsledek smyčky: `minigame_end` (`done` / `cancel`).
  Minihra, kterou zahodí cesta do jiného města, končí `cancel`. První `done` = `activation`.
- Aplikace Cesty: `paywall_view`, když jde koupit aspoň jedno město; klepnutí na město na prodej =
  `purchase_start`, odpověď obchodu = `purchase_end`.
- Funkce: Obnovit nákupy, stažení a smazání města.

## Pravidla

- Bez `TELEMETRY_KEY` a `https` `TELEMETRY_HOST` (`--dart-define`) se nic nezaznamená ani neodešle.
- Jen výčty, pásma a čísla ze slovníku; co ve slovníku není, balíček zahodí.
- Hra z měření nic nečte a na nic nečeká.

## Vypínač

Nastavení v telefonu → na konci přepínač `settingStats` s nápovědou `settingStatsHint`, výchozí
zapnuto. Ukazuje se jen v buildu, který umí posílat (`Telemetry.isConfigured`). Vypnutí hned smaže
frontu v paměti i v souborech.

## Hraniční případy

- Odchod do pozadí během minihry nebo nákupu: balíček uloží konec toku s výsledkem `background`;
  návrat ho zahodí a tok běží dál.
- Nákup čekající na schválení skončí `pending`; pozdější schválení už nic nehlásí.
- Webová verze nic neměří (zásady soukromí webu se nemění).

## `version`

1 – první verze.
