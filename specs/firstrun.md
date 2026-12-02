# První spuštění: postup stahování a úvodní karta

**version: 4** · P2 (W; v4 klient F) · plán: `Prompts/05-METROPOLE_LAUNCH_PLAN.md` L-S7 ·
parita F-076, v2 Spolu F-088 · texty `loadingProgress`, `introTitle`, `introLine1`…`introLine3`,
`introCity`, `introGo`; v2 `coopFirstRun`, `coopOnline`, `coopCityOfDay`; v3 sraz (`coopMeetIntro`, F-094);
v4 klient F (F-076)

## Účel

Lidé přijdou z odkazu na telefonu, často na mobilních datech. Musí vidět, že se něco stahuje
a kolik zbývá, a po načtení během pár vteřin pochopit, jak se jezdí a že můžou jet jinam.

## Postup stahování

- Během načítání města (od `current.json` po první snímek) ukazuje `#loading` text
  `loadingProgress` s `{city}` (jméno města) a `{pct}` (celé procento 0–99).
- Počítají se bajty čtení z balíčku před prvním snímkem: `manifest.pb`, `graph.pb`,
  `landmarks.pb`, `spots.pb`, `trams.pb` a chunky prvního přednačtení (vlastní chunk a okolí, 9).
- Celek: součet `Content-Length` odpovědí, které už dorazily; u chunků přednačtení se jejich
  `ChunkRef.bytes` z manifestu přičte hned, jakmile je známý (bez čekání na odpověď). Odpověď bez
  `Content-Length` přispěje jen do staženého, ne do celku.
- `pct = floor(99 · staženo / celek)`; nikdy neklesá (zobrazuje se maximum dosud), dokud
  není celek znám, platí `pct = 0`. 100 % se nezobrazuje: po načtení `#loading` zmizí.
- Chyba načtení se hlásí jako dosud (chybová obrazovka), procenta zmizí.

## Úvodní karta

- Po načtení prvního města, jednou na zařízení: karta přes hru s nadpisem `introTitle`, třemi
  řádky ovládání `introLine1`…`introLine3` (schéma A a klávesnice, `specs/controls.md`), nadpisem
  `introCity` a tlačítkem pro každé město z `CityId` (jméno z `cityIdNames`; aktuální město je
  zvýrazněné) a tlačítkem `introGo`.
- `introGo` nebo aktuální město kartu zavře a hra pokračuje. Jiné město kartu zavře a přepne město
  stejně jako aplikace Cesty (`specs/cities.md`).
- Zavření se pamatuje v `localStorage` pod klíčem `metropole:intro` (hodnota `1`). Čtení i zápis
  jsou v try/catch: když úložiště nejde, karta se ukáže při každém spuštění a hra jede dál.
- Karta se neukáže s parametry `?bench`, `?demo`, `?gallery`, `?mg`, `?skits`, `?cars`
  ani `?nointro` (automatické testy a odkazy na konkrétní věc).
- Karta hru pozastaví stejně jako překryvy ze `specs/pause.md` (pevný krok stojí, vstup se zahazuje).

## Spolu na kartě (v2, `specs/coop.md`)

Jen když je Spolu zapnuté (`specs/coop.md` „Klient“); jinak je karta stejná jako ve v1.
- Pod řádky ovládání řádek `coopFirstRun` (ve městě jezdí další lidé, jména jsou vylosovaná,
  chat tu není, vypíná se v Nastavení; K3: Spolu je zapnuté od prvního spuštění).
- Město dne (`specs/coop.md` P0, čas serveru z `/v1/cities`, jinak místní) má u tlačítka značku
  `coopCityOfDay` a obrys `color.coop.party`; počítá se hned, bez sítě.
- Počty: po prvním snímku jedno čtení `GET /v1/cities` (limit `coop.cities_timeout_s`); město
  s `online > 0` dostane pod jménem `coopOnline` (`{count}`). Bez odpovědi karta zůstane bez počtů,
  žádná chyba. Odpověď, která přijde po zavření karty, se zahodí.
- v3 (`specs/coop.md` v7 „Srazy“): pod řádkem `coopFirstRun` řádek `coopMeetIntro` s nejbližším srazem
  vlastního města (`time` = začátek v místním čase HH:MM, `landmark` = jméno památky); počítá se hned
  z P0 „Sraz“ (čas serveru z `/v1/cities`, jakmile přijde). Město bez kandidátů srazu řádek nemá.

## Klient F (v4)

F čte město z assetů aplikace, ne ze sítě; jinak platí v1 (a Spolu podle v2/v3).
- Postup: celek = velikosti souborů `manifest.pb`, `graph.pb`, `landmarks.pb`, `spots.pb`,
  `trams.pb` (známé po dočtení, žádné hlavičky) + `ChunkRef.bytes` prvních 9 chunků okna přednačtení
  (pořadí okna). Ostatní čtení (`models.pb`, zbytek okna) se nepočítají, každý soubor jednou.
  Celek je znám, až když jsou chunky ohlášené (po startovní pozici); do té doby `pct = 0`, pak
  `floor(99 · přečteno / celek)`, nikdy neklesá, po prvním snímku se nemění. Text `loadingProgress`
  je na načítací obrazovce od začátku (s 0 %).
- Úvodní karta: zavření se pamatuje v `intro.json` (`{"intro": 1}`) v dokumentech aplikace;
  soubor, který nejde přečíst, = karta se ukáže, zápis, který selže, hru nezastaví a karta se do
  konce běhu (ani po přepnutí města) neukáže. F nemá parametry adresy: karta se nevynechává jinde
  než v automatických testech (příznak obrazovky hry); benchmark a galerie se na F spouštějí až
  ze hry. Pauza: překryv `intro` (`specs/pause.md`) od prvního snímku do zavření. Jiné město
  přepne hru jako aplikace Cesty.
