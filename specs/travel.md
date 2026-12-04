# Rychlý přesun: metro, taxi a trajekt (M2-S3, M9-S10)

**version: 2** · P0 jízdné a odemykání stanic a přístavišť (`vectors/travel.json`) · P1 stanice ve
světě, přesun · METROPOLE_PLAN 4 („Rychlý přesun“), 5.6 (Istanbul: „trajekt jako přesun“), M2 bod 3,
`plans/M9_ISTANBUL.md` bod 11 · parita F-038, trajekt F-105 · uložení `specs/save.md` v3

v2 (M9 Istanbul): trajekt přes velkou vodu – přístaviště `kind: ferry`, akce `ferry`, karta
Trajekt. Bez přístavišť se nic nemění (všechna města kromě Istanbulu).

## Účel
Přes velké město se nemusí pokaždé jet. Stanice metra se odemknou návštěvou a pak se mezi
odemčenými jezdí za jízdné; taxi z telefonu odveze kamkoli na spot nebo památku za cenu podle
vzdálenosti. Přesun je střih s kartou linky, žádná jízda metrem ani taxíkem. Čísla jsou
v `content/tuning.yaml` → `travel`, texty v `i18n/` (`travel*`), barvy `design/tokens.json` →
`color.travel`. Vypíná se `travel.enabled`.

## Stanice v balíčku
Stanice = spot `kind: subway` v `content/cities/<city>/spots.yaml` (bez `minigame`): vstup do
metra přichycený na silnici jako každý spot. Pořadí stanic = pořadí ve `spots.pb`. Linka stanice
je jen popisek ve jménu (`name`), žádné oficiální logo (R10).

## Přístaviště (v2)
Přístaviště trajektu = spot `kind: ferry` (bez `minigame`), přichycený na silnici u mola jako každý
spot; `name` je jméno přístaviště bez loga dopravce (R10). Pořadí = pořadí ve `spots.pb`. Trajekt
veze hráče i s autem přes vodu (střih s kartou linky jako metro); řídit loď hráč nebude.

## Stav (P0, modul `travel`)
```
config: {stations: [spotId], piers: [spotId], fareBase, farePerKm, taxiBase, taxiPerKm, ferryBase, ferryPerKm}
state:  {unlocked: [spotId], paid, last: {op, amount}}
```
- `stations` – id stanic města v pořadí balíčku, `piers` – id přístavišť v pořadí balíčku (v2;
  město bez přístavišť `[]`). `unlocked` – odemčené stanice a přístaviště v pořadí odemknutí
  (z uložení, `specs/save.md` v3 `stations`; formát uložení se nemění).
- `paid` – součet zaplaceného jízdného v relaci, `last` – poslední akce (`op = ""`, `amount = 0`
  po `init`, `load` a `unlock`; `metro` a `taxi` zapíší svůj `op` i při nulovém jízdném).
- `init(config, seed)`: `unlocked = []`, `paid = 0`, `last = {op: "", amount: 0}`; `seed` se
  nepoužívá. Klient pak pošle `load` s uloženými stanicemi.

## Akce
Všechny `by: "player"`; `÷` je celočíselné dělení nezáporných čísel.
- `{op: "load", unlocked: [spotId]}` – stanice a přístaviště z uložení. Zůstanou jen id ze
  `stations` nebo `piers`, bez duplicit, v pořadí seznamu `unlocked`. `last` prázdné.
- `{op: "unlock", station}` – hráč navštívil stanici nebo přístaviště (`station` je id ze
  `stations` nebo `piers`). Neznámé id = nelegální. Už odemčené = beze změny. Jinak se přidá na
  konec `unlocked`. `last` prázdné.
- `{op: "metro", from, to, distDm, cash}` – jízda metrem. Nelegální, když `from` nebo `to` není
  odemčená, `from = to`, `distDm < 0` nebo `cash < 0`. `fare = fareBase + distDm × farePerKm ÷
  10000`. Když `cash < fare`: nelegální (klient tlačítko neukáže). Jinak `paid += fare`,
  `last = {op: "metro", amount: fare}`. v2: `from` i `to` musí být ze `stations` (metro mezi
  přístavišti je nelegální).
- `{op: "ferry", from, to, distDm, cash}` – v2, plavba trajektem. Nelegální, když `from` nebo `to`
  není odemčené přístaviště (id z `piers` v `unlocked`), `from = to`, `distDm < 0` nebo `cash < 0`.
  `fare = ferryBase + distDm × ferryPerKm ÷ 10000`; `cash < fare` nelegální; jinak `paid += fare`,
  `last = {op: "ferry", amount: fare}`.
- `{op: "taxi", distDm, cash}` – jízda taxíkem. Nelegální, když `distDm < 0` nebo `cash < 0`.
  `fare = taxiBase + distDm × taxiPerKm ÷ 10000`; `cash < fare` nelegální; jinak `paid += fare`,
  `last = {op: "taxi", amount: fare}`.

`distDm` je přímá vzdálenost parkovacích bodů v celých dm: `floor(sqrt(dx² + dy²))`, kde `dx, dy`
jsou rozdíly celých dm (`floor(x × 10 + 0,5)`) – stejně jako nedosažitelný cíl ve `specs/feed.md`.
Pro taxi se měří od auta.

Čisté funkce (oba klienti exportují): `metroFare(cfg, distDm)`, `taxiFare(cfg, distDm)`,
v2 `ferryFare(cfg, distDm)`. `legalActions(state)`: `load` s `[]`, `unlock` pro každou dosud
zamčenou stanici v pořadí `stations`, pak (v2) pro každé zamčené přístaviště v pořadí `piers`. `result` vždy `null`, `aiAction` neexistuje.

## Hotovost
Jako bonus budek (`specs/booths.md`): klient vezme `cash` ze stavu aut, pošle ho v akci, po akci
odečte `last.amount` a zapíše zpět. Hotovost tak nikdy neklesne pod 0.

## Ve světě (P1)
- **Odemknutí:** auto (vrstva 0) je od parkovacího bodu stanice do `travel.unlock_m` → `unlock`,
  při novém odemknutí toast `travelUnlocked` se jménem stanice a uložení.
- **Metro:** u odemčené stanice stejné podmínky jako „Hrát“ (`specs/loop.md`: rychlost, vrstva,
  `loop.spot_radius_m`) ukážou kontextové tlačítko „Metro“ (`travelMetro`). Karta přes svět
  (pauza, `specs/pause.md`): seznam ostatních odemčených stanic v pořadí `unlocked` se jménem a
  jízdným (`travelFare`); stanice, na kterou hotovost nestačí, je šedá. Výběr → `metro` →
  přesun. Dokud je některá stanice zamčená, karta ukáže řádek `travelLocked` (zamčené stanice se
  v seznamu nezobrazují). Tlačítko Metro se ukazuje i během navigace. Tlačítko „Zpět“ (`travelClose`).
- **Taxi:** aplikace telefonu Taxi (id `taxi`, mezi Mapou a Garáží, `specs/phone.md`): seznam
  cílů = spoty s minigame a hero památky města, řazené podle vzdálenosti od auta, každý s cenou;
  na co hotovost nestačí, je šedé. Výběr → `taxi` → přesun na parkovací bod cíle (u památky
  průmět na nejbližší ponechanou hranu na zemi do `minigames.taxi.dest_search_m`, směr podle
  hrany, na jednosměrce po směru; památka bez silnice v tom okruhu v seznamu není). Řazení podle
  celočíselného `distDm`, při shodě spoty před památkami v pořadí seznamu. Během hledanosti > 0 je Taxi
  zamčené (`travelWanted`).
- **Přesun:** karta linky přes svět na `travel.cut_s` (jméno cíle, ikona metra nebo taxi, barvy
  `color.travel`), pak auto stojí na parkovacím bodu cíle ve směru `parkHeading` s nulovou
  rychlostí, vrstva 0. Provoz, chodci a hlídky se resetují jako po teleportu (`specs/traffic.md`,
  `specs/pedestrians.md`). Přijatá karta feedu a navigace zůstanou (trasa se přepočítá).
  Odemknutí cílové stanice je tím splněné.
- **Ukládá se** po odemknutí a po každé jízdě (změna hotovosti).
- **Kdy ne:** během minihry, Taxi směny (`specs/minigames/taxi.md`) a s hledaností > 0 se
  rychlý přesun nenabízí.
- **Kreslení:** vstup do metra shora jako obdélník `travel.entry_w_m × travel.entry_l_m` u
  parkovacího bodu (`travel.entry`, zamčený `travel.entryLocked`), na Mapě odemčené stanice jako
  bod `travel.entry`.

## Trajekt ve světě (v2, P1)
- **Odemknutí:** jako u stanice (`travel.unlock_m` od parkovacího bodu přístaviště) → `unlock`,
  toast `travelPierUnlocked` se jménem přístaviště a uložení.
- **Trajekt:** u odemčeného přístaviště za stejných podmínek jako u stanice kontextové tlačítko
  „Trajekt“ (`travelFerry`). Karta přes svět (pauza): seznam ostatních odemčených přístavišť
  v pořadí `unlocked` se jménem a jízdným (`travelFare`); na co hotovost nestačí, je šedé. Výběr →
  `ferry` → přesun. Dokud je některé přístaviště zamčené, karta ukáže řádek `travelFerryLocked`.
  Tlačítko „Zpět“ (`travelClose`). Tlačítko Trajekt se ukazuje i během navigace.
- **Přesun:** stejný jako u metra (karta linky `travel.cut_s`, auto na parkovacím bodu cíle ve
  směru `parkHeading`, reset provozu, chodců a hlídek), na kartě ikona trajektu a barva
  `color.travel.ferry` místo `line`.
- **Kreslení:** molo shora jako obdélník `travel.pier_w_m × travel.pier_l_m` u parkovacího bodu
  (`color.travel.ferry`, zamčené `travel.entryLocked`), na Mapě odemčená přístaviště jako bod
  `color.travel.ferry`.
- **Kdy ne:** jako u metra (minihra, směna Taxi, hledanost > 0).
- Čísla: `content/tuning.yaml` → `travel.ferry_base`, `travel.ferry_per_km`, `travel.pier_w_m`,
  `travel.pier_l_m`.

## Hraniční případy
- Stanice, která z balíčku zmizela, se při `load` tiše zahodí.
- `fare = 0` (nulový tarif v tuningu) je legální, hotovost se nemění.
- Hráč v cizím autě: přesun ho veze v tomtéž autě; hledanost tím nevznikne.
- Město bez stanic: tlačítko Metro se neukáže, Taxi funguje.
- v2: město bez přístavišť (`piers = []`) tlačítko Trajekt nemá; uložená id přístavišť, která z
  balíčku zmizela, se při `load` tiše zahodí jako stanice.
