# Trofeje závodů

**version: 1** · P0 (souhrn trofejí, vektory `vectors/racecups.json`, nahrává W) + P1 (nové trofeje
ve výsledcích, fotka z pódia, počítadlo rekordu dne) + P2 (stránka Pasu Závody, Polička, poháry
kreslené kódem) · plán `Prompts/10-METROPOLE_RACES_PLAN.md` kap. 6a, 8 a K9 (fáze R5) · uložení
`specs/save.md` v5 (`race`, beze změny) · pravidla Pasu `specs/passport.md` a obchodů
`specs/shops.md` se nemění · parita F-231 (P0), F-232 (P1/P2)

## Účel

Trofeje závodů jsou odvozené z částí `race` uložení všech měst (`specs/save.md` v5): poháry tratí,
Mistr města, Grand Tour a počítadla (nejrychlejší kolo, držitel rekordu, Demolice, Bez škrábnutí).
Nic nového se do uložení měst nepíše; souhrn je čistá funkce, takže W i F ukážou totéž.
Pozvánka `INVITE_RACE` s tratí (R5, část Spolu) sem nepatří: přijde po R4 v `specs/coop.md`.

## Trofeje (plán kap. 8, 6a)

| trofej | klíč v `got` | za co |
|---|---|---|
| Pohár trati (`raceCupGold`, `raceCupSilver`, `raceCupBronze`) | `cup:<trackId>:<1\|2\|3>` | nejlepší umístění 1.–3. na trati (`race.cups`) |
| Mistr města (`raceCupMaster`) | `master:<cityId>` | zlato na všech tratích města (město má aspoň jednu trať) |
| Grand Tour (`raceCupGrandTour`) | `tour` | dojetý závod (`race.finishes > 0`) v každém městě, které hráč má a které má tratě |
| Nejrychlejší kolo (`raceCupFastest`) | `fastest` | počítadlo `race.fastest` > 0 |
| Držitel rekordu (`raceCupHolder`) | `holder` | počítadlo `race.held` > 0 (dny s rekordem dne, jen Spolu) |
| Demolice (`raceCupDemolition`) | `demolition` | počítadlo `race.takedowns` > 0 (sestřely) |
| Bez škrábnutí (`raceCupClean`) | `clean` | počítadlo `race.clean` > 0 (výhry se srážkami pod `race.derby.clean_max`) |

**Města, která hráč má:** W všechna města (web hraje všechna zdarma, `specs/cities.md` v6); F města
v aplikaci (`free_cities`) a nainstalovaná města (`specs/cities.md` „Stahování“).

## Modul `racecups` (P0)

Jen dotaz, bez stavu. Krok vektoru má místo stavu odpověď; `config` je `{}`, `seed` 0, `result` null.

### summary `{op: "summary", owned: [cityId], cities: [{city, tracks: [trackId], race}]}`

- `cities` v pořadí, jak je klient dá (pořadí `CityId`); `tracks` = id tratí města v pořadí
  `races.yaml` (generované `raceTrackIds`, `metro gen`); `race` = část `race` uložení města
  (chybí nebo `null` = prázdné `race`; chybějící počítadlo = 0, záporné = 0; chybějící `cups` = `{}`).
- Opakované `city` se bere jen první výskyt. Pohár `c` platí jen pro trať z `tracks` téhož města
  a jen když je `c` celé číslo 1–3; jinak se nepočítá.

Odpověď:

```
{
  starts, finishes, wins, podiums, fastest, held, takedowns, clean, pts,   // součty přes všechna města
  gold, silver, bronze,      // počty platných pohárů 1, 2, 3
  tracks,                    // počet tratí všech měst v `cities`
  masters,                   // počet měst s Mistrem města
  tour: {done, of, got},     // of = měst z `owned` s aspoň jednou tratí (jen ta, která jsou v `cities`),
                             // done = z nich měst s finishes > 0, got = of > 0 && done == of
  cities: [{city, cups: [0..3 za každou trať], master, finishes}],   // jen města s aspoň jednou tratí
  got: [klíč]                // trofeje v pořadí: poháry po městech a tratích, master:* po městech,
                             // tour, fastest, holder, demolition, clean
}
```

Součty (`starts` … `pts`) počítají všechna města v `cities`, i bez tratí. Město v `owned`, které
v `cities` není, se do `tour` nepočítá (klient nezná jeho tratě).

## Nové trofeje ve výsledcích (P1)

Při odměnách závodu (`specs/raceworld.md` „Výsledky a odměny“, krok 4) klient spočítá `summary`
před a po zápisu výsledku do `race` města. Každý klíč z `got` po, který v `got` před nebyl, přidá
řádek výsledků (zvýrazněný, v pořadí `got`):

- `cup:<t>:<c>` → `raceTrophyCup` (`cup` = `raceCupGold|Silver|Bronze`, `track` = `race_<t>_title`);
- `master:<city>` → `raceTrophyNew` (`name` = `raceCupMaster` · jméno města);
- ostatní → `raceTrophyNew` (`name` = text trofeje z tabulky).

## Počítadlo rekordu dne (P1, háček pro Spolu)

Když klient ve Spolu zjistí, že hráč drží rekord dne nebo trati (`raceRecordDay`, `raceRecordAll`,
`specs/raceworld.md` v2), zavolá `noteDayRecord(day)` (den UTC): je-li `day` větší než poslední
započtený den (W `localStorage` `metropole:raceHeld`, F `game_settings.json` klíč `raceHeld`),
`race.held` města + 1 a den se zapíše; uloží se s výsledkem. Bez Spolu se nevolá.

## Fotka z pódia (P1, K9)

Jako pohlednice srazu (`specs/coop.md` „Pohlednice“), ale bez obrázku obrazovky: pódium kreslí kód,
takže se ukládají jen data a obrázek se kreslí znovu.

- Hráč dojel na 1.–3. místě → karta `{t, city, track, place, cars}`: `t` = čas v s (Unix),
  `track` = id trati, `place` = místo hráče, `cars` = barvy prvních tří řádků (`#RRGGBB…` jako
  pódium: hráč `color.race.me`, počítač `color.race.ai`, lidé barva kroužku).
- W `localStorage` `metropole:raceCards`, F `game_settings.json` klíč `raceCards`: seznam,
  nejnovější první, nejvýš `race.podium_photos_max` karet (nejstarší pryč). Nečitelné = prázdný
  seznam. Řádek výsledků `racePodiumPhoto`.
- **Obrázek** (3 : 2): pozadí `color.race.pill`, stupně 2-1-3 v `color.race.silver|gold|bronze`
  s číslem místa (`color.race.startDark`), na nich auta barev `cars` (bok: karoserie, kabina, dvě
  kola), konfety `color.race.confetti` z PRNG (`specs/prng.md`, seed = `t`): kus `i` od 0 do
  `race.podium_confetti − 1` má `x = nextInt(1000)`, `y = nextInt(1000)` (promile šířky a výšky),
  natočení `nextInt(180)` stupňů, barvu `confetti[i mod počet]`; auto hráče má nad sebou šipku
  `color.race.me`.

## Stránka Pasu Závody (P2)

Stránka `raceCupsTitle` za razítky (před stránkami Spolu), data ze `summary` všech uložení:

1. `racePassportStats` (`starts`, `wins`, `podiums`) a `raceLicense` (třída a body licence,
   `specs/race.md` `award`).
2. **Trofeje:** odznak pro Mistra města (počet `masters`), Grand Tour (`raceTourProgress` s `done`,
   `of`), Nejrychlejší kolo (`fastest`), Držitel rekordu (`held`, pod ním `raceCupHolderHint`),
   Demolice (`takedowns`), Bez škrábnutí (`clean`). Získaná trofej = pohár barvy zlata, jinak prázdný
   obrys; pod ním název a počet.
3. **Poháry po městech:** řádek na město s tratěmi (jméno města `cityIdNames`): tři poháry (barva
   podle `cups`, 0 = prázdný obrys) se jménem trati `race_<id>_title` a při Mistru města značka
   `raceCupMaster`. Ukazují se města se `starts > 0` a město, ve kterém hráč je.
4. **Fotky z pódia** (`racePodiumPhotos`): karty nejnovější první, pod obrázkem `racePodiumCard`
   (`track`, `place`, `date`).

Bez jediného startu ve všech městech: místo bodů 2–4 text `raceCupsNone`.

## Polička (P2)

**OVĚŘENO** (`specs/shops.md` „Polička“): polička je jen zobrazení (oddíl aplikace Garáž a záložka
garáže), pravidla obchodů z ní nic nečtou. Pod suvenýry je proto oddíl `raceShelfCups` s poháry
tratí města, ve kterém hráč je (pohár, jméno trati; tratě bez poháru se neukazují), a při Mistru
města odznak `raceCupMaster`. Data jsou z `race.cups`, modul `shops` se nemění. Bez pohárů se oddíl
neukáže.

## Poháry kreslené kódem (P2)

Silueta v rámečku `w × h` (poměr 4 : 5): miska (lichoběžník se zaobleným dnem, horní hrana
0,15 h, šířka 0,7 w nahoře, 0,4 w dole, do 0,55 h), dvě ucha (oblouky po stranách misky, tloušťka
0,07 w), noha (obdélník šířky 0,12 w ode dna misky k podstavci), podstavec (obdélník 0,56 w × 0,12 h dole). Výplň
`color.race.gold|silver|bronze`, obrys `color.race.cupInk`; prázdný pohár jen obrys
`color.race.cupEmpty` bez výplně.

## Čísla (`race`)

| klíč | význam | default |
|---|---|---|
| `podium_photos_max` | nejvíc fotek z pódia v zařízení | 12 |
| `podium_confetti` | kousků konfet na fotce | 40 |

## Vektory

`vectors/racecups.json`: prázdné uložení, poháry a jejich neplatné hodnoty, cizí trať, Mistr města,
Grand Tour (hotová, nehotová, vlastněné město bez tratí, vlastněné město mimo `cities`), opakované
město, počítadla derby a rekordu, záporná počítadla.

## Verze

- 1 – souhrn trofejí (P0), nové trofeje ve výsledcích, počítadlo rekordu dne, fotka z pódia, stránka
  Pasu Závody, Polička, poháry kreslené kódem (M28-R5 bez pozvánky Spolu).
