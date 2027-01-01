# Herní telefon, mapa a navigace

**version: 12** · P2 · plán: METROPOLE_PLAN 8, M1 body 1 a 7 · navazuje na `specs/feed.md`, `specs/route.md`

## Účel

Herní telefon je rozcestník: Feed nabízí, kam jet hrát, Mapa ukazuje město a trasu. Po přijetí
karty vede hráče GPS navigace. Chování je P2 (UI v reálném čase); čisté části (start a cíl trasy,
lomená čára trasy, postup po ní, formát vzdálenosti, šipka na okraji) mají unit testy v obou klientech.
Čísla jsou v `content/tuning.yaml` (`phone`, `nav`, `route`, `feed`), barvy v `design/tokens.json`
(`color.phone`, `color.ui.route*`), texty v `i18n/`.

## Telefon

- Otevření: tah nahoru od spodního okraje (pruh vysoký `phone.edge_px`, tah aspoň `phone.pull_px`)
  nebo tlačítko v HUD. Zavření: tah dolů po horní liště telefonu, tlačítko ✕ nebo Esc (web).
- Telefon zabírá spodní část obrazovky (`phone.height_pct` % výšky); dokud je otevřený, hra stojí
  (v3, `specs/pause.md`; dřív jízda jen zpomalila na `phone.time_scale`).
- Domovská obrazovka: mřížka aplikací v pořadí Feed, Mapa, Taxi, Garáž, Pas, Foťák, Kontakty,
  Peněženka, Cesty, Rádio, Nastavení. Taxi (v4, M2) je rychlý přesun (`specs/travel.md`), Foťák (M2) fotomísta (`specs/photo.md`). V M1 fungují Feed a Mapa, ostatní jsou šedé. Cesty (v2, M3)
  přepínají města (`specs/cities.md`), Rádio (v8) stanice hudby (`specs/radio.md`). Klient má registr aplikací
  (slot): jiná feature později dodá obrazovku pro své id a aplikace zezelená.
- Zpět (šipka v liště) vrací z aplikace na domovskou obrazovku.

## Feed

- Karta přes celou obrazovku telefonu: portrét hostitele (busta z `specs/art.md`, bez grafiky zástupná
  silueta s jemným pohybem), zvací věta `feedHost1..6`, štítky: typ hry (`engine_<id>`), místo a čtvrť,
  vzdálenost a čas jízdy, odměna, obtížnost; u místní hry štítek `feedLocal`.
- **Rozvržení karty (v10):** úzká karta (šířka plochy `W` < výška `H`) má portrét nahoře a pod ním
  text; portrét nikdy nemá míň než `phone.feed_host_min_pct` % výšky karty – když se text nevejde,
  zmenší se celý (poměr stran drží), neschová se portrét. Široká karta (`W ≥ H`, telefon na šířku
  vedle hry, `specs/gamepad.md`) má portrét vlevo přes celou výšku karty v pruhu
  `phone.feed_wide_host_pct` % šířky a text se štítky a „Jedu“ vpravo (svisle na střed, při nedostatku
  místa zmenšený). Busta se kreslí v obou rozvrženích (dřív na šířku zabral text celou výšku a
  portrét dostal 0 px).
- Akce jdou přes pravidla `specs/feed.md`; UI jen kreslí stav a gesta překládá na akce:
  tah nahoru = `next`, tah dolů = `prev` (v5), tah vpravo nebo tlačítko „Jedu“ = `accept`,
  tah vlevo = `less`, dvojité klepnutí (do `phone.double_tap_ms`) = `like`.

### Gesta karty (v5, jako TikTok)

Karty tvoří svislý pás stránek výšky `H` (výška plochy feedu) s roztečí `P = H + phone.feed_gap_px`
(mezera v barvě obrazovky telefonu odděluje karty): předchozí karta (v10 kruhově
`(at − 1 + n) mod n`, `specs/feed.md` v3) leží nad aktuální, další (`(at + 1) mod n`) pod ní; v balíčku
o dvou kartách je nad i pod stejná karta, v balíčku o jedné kartě sousedé nejsou. `feedDone` je jen
samostatná obrazovka po `over`, ne stránka pásu (v10: listováním se na ni nedostane). Vykreslené jsou
jen tyto tři sousední stránky (ostatní ne); tah mění jen transformace (posun, natočení, měřítko,
průhlednost), bez nového rozvržení, aby běžel v 60 fps.

- **Zámek osy**: dokud se prst od místa dotyku nepohne o `phone.feed_axis_lock_px` (v kterékoli
  ose), nic se nehýbe. Pak se osa zamkne podle větší složky (`|dy| ≥ |dx|` → svislá, jinak
  vodorovná) a do puštění se nemění; druhá složka se ignoruje.
- **Rychlost** puštění = posun prstu v zamčené ose za posledních `phone.feed_velocity_ms` tahu
  (nejstarší bod v tom okně až poslední), v px/s.
- **Svislý tah**: pás sleduje prst 1:1 (posun = `dy`), takže uprostřed tahu je vidět kus
  aktuální i sousední karty. Není-li stránka ve směru tahu (balíček o jedné kartě; `feedDone`,
  protože po `over` žádná akce není), posun je `dy × phone.feed_rubber` (guma).
- **Odcházející karta (v10)**: s postupem `q = min(1, |posun| ÷ P)` se aktuální karta zmenšuje
  ke středu na `1 − q × (100 − phone.feed_scale_pct) ÷ 100` a tmavne překryvem barvy
  `color.phone.feedDim` s průhledností `q` (barva už nese nejvyšší ztmavení). Přicházející karta
  je v plné velikosti a jasu; po dojezdu je nová aktuální karta beze změny měřítka (bez skoku).
- **Puštění svisle**: když sousední stránka ve směru tahu existuje a buď
  `|dy| > H × phone.feed_commit_pct ÷ 100`, nebo rychlost ve směru tahu `> phone.feed_flick_px_s`,
  pás dojede o celou stránku (`−P` = `next`, `+P` = `prev`) a teprve pak se akce pošle pravidlům
  a pás se bez skoku přecentruje na novou aktuální kartu. Jinak (i u gumy) se vrátí na 0.
  Dojezd i návrat trvají `phone.feed_snap_ms` s křivkou ease-out (kubická, bez překmitu);
  rychlé puštění dojíždí ze současné polohy, ne od nuly.
- **Vodorovný tah**: karta sleduje prst 1:1 (`dx`) a natáčí se kolem středu spodní hrany o
  `phone.feed_tilt_deg × dx ÷ W` stupňů (`W` = šířka plochy; po směru tahu). Nápověda akce se
  rozsvěcuje s průhledností `min(1, |dx| ÷ phone.swipe_px)`: vpravo `feedGo`, vlevo `feedLess`.
- **Puštění vodorovně**: `|dx| > phone.swipe_px` nebo rychlost `> phone.feed_flick_px_s` ve
  směru tahu → karta odletí za okraj (`phone.feed_snap_ms`, ease-out) a pak `accept` (vpravo)
  nebo `less` (vlevo). `like` předem nevadí. Jinak se karta vrátí na místo (stejná křivka).
- **Klepnutí**: dotyk puštěný před zámkem osy je klepnutí; dvě do `phone.double_tap_ms` = `like`
  (srdíčko zůstává na kartě i po návratu přes `prev`). Tlačítko „Jedu“ gesta nezačíná.
- Během dojezdu se nový tah nezačne (dotyk se ignoruje), dvě akce se tak nikdy nesejdou.

- Po `over` (všechny karty přijaté nebo odmítnuté) obrazovka `feedDone` (viz `specs/feed.md` v3
  „Po balíčku“); počítadlo `feedCount` ukazuje `at + 1` z aktuální délky balíčku.
- **Karta Spolu (v6):** se zapnutým Spolu a viditelným peerem do `coop.feed_people_m` je nad
  balíčkem pruh `coopDistance` (štítek `coopFeedLabel`) s tlačítkem `coopGo` (tichá navigace k němu,
  telefon se zavře). Gesta balíčku a pravidla `specs/feed.md` se nemění.
- **Karty výzev (v7):** pod kartou Spolu nejvýš `coop.challenge_cards` výzev lidí (`specs/coop.md` v5
  „Rekordy a výzvy“): hostitelem karty je člověk (kolečko v barvě jeho kroužku s iniciálou místo
  postavy NPC; kontakt se štítkem `coopChallengeContact` a má přednost), text `coopChallenge`,
  `coopGo` přijme spot jako karta feedu. Balíček feedu se nemění.
- `accept` zavře telefon a spustí navigaci ke spotu karty.

## Kontakty (v6)

Aplikace Kontakty ukazuje postavy NPC (`specs/dialogue.md`). Se zapnutým Spolu má nad nimi sekci
lidí podle `specs/coop.md` v4 („Kontakty v telefonu“): jméno, online / město / čtvrť, „Jedu za
ním“ (ve stejném městě navigace, v jiném přes Cesty) a odebrání. Bez Spolu sekce chybí.

## Mapa

Pohled shora na celé město: ponechané silnice (`kept`), body spotů (s minihrou výrazněji),
poloha a směr hráče, aktivní trasa. Měřítko: obrys oblasti města se vejde do plochy s okrajem
`phone.map_padding_px`, sever nahoře.

### Přiblížení a posun prstem (v12)

Město s tepnami má stovky km² a na výšku telefonu se celé nedá přečíst. Dva prsty mapu přibližují kolem svého středu
(`zoom ← clamp(zoom · poměr vzdáleností, 1, map_zoom_max)`), jeden ji posouvá; ve W totéž kolečko a tah myší. Bod pod prsty
zůstává pod prsty, meze a střed jsou stejné jako u ovladače níže. Tah delší než 8 px není klepnutí.

### Přiblížení a posun ovladačem (v11)

V Mapě (aplikace Mapa je v nejvyšším otevřeném překryvu) platí:

- **R2 přibližuje, L2 oddaluje** plynule: `zoom ← clamp(zoom · map_zoom_rate^((r2 − l2) · dt), 1, map_zoom_max)`,
  kde `r2`, `l2` ∈ 0 … 1 jsou spouště po mrtvé zóně (`trig` ze `specs/gamepad.md` krok 4). `zoom = 1` je
  celé město jako dosud.
- **Levá i pravá páčka mapu posouvají** (součet výchylek po mrtvé zóně, délka oříznutá na 1) rychlostí
  `map_pan_px_s` px obrazovky za sekundu; páčka doprava ukáže, co je vpravo. Krok fokusem z levé páčky
  (`nav_*`) se v Mapě neprovede, kříž fokusem hýbe dál.
- **Střed** `(cx, cy)` v metrech je po otevření Mapy poloha hráče, takže se přibližuje k autu. Na
  obrazovce se ořízne pro každou osu zvlášť: `s = fit.s · zoom`, `half = (rozměr / 2 − map_padding_px) / s`,
  obrys města `[a, b]`; `b − a ≤ 2 · half` → `(a + b) / 2`, jinak `clamp(c, a + half, b − half)`. Posun
  vychází z oříznutého středu a výsledek znovu ořízne (páčka proti okraji nic nestřádá).
- Tloušťky čar, body a popisky mají stálou velikost na obrazovce; ťuknutí platí v zobrazeném měřítku.
- Zoom a střed se neukládají: nové otevření Mapy začíná celým městem. Dotyk se nemění.

## Navigace

### Start a cíl

- **Start**: hrana auta (`LayerTracker.hit`). Je-li to ulička (`kept = false`), vezme se nejbližší
  ponechaná hrana do `nav.search_m`. Jednosměrka `oneway = 1` → uzel `to`, `−1` → `from`;
  obousměrná → konec ve směru jízdy: `to`, když `cos(heading)·dirX + sin(heading)·dirY ≥ 0`
  (směr segmentu `from → to` v místě auta), jinak `from`.
- **Cíl**: hrana spotu (`spot.edge`). Jednosměrka `1` → `from`, `−1` → `to` (vjezd), obousměrná →
  konec bližší parkovacímu bodu podél hrany (parametr průmětu `t < 0.5` → `from`, jinak `to`).
- Trasa `findRoute(start, cíl)` ze `specs/route.md`. Nedosažitelný cíl = navigace se nespustí
  (feed kartu přesto přijme a ukáže jen šipku k cíli).

### Lomená čára (metry)

Bod auta promítnutý na jeho hranu → po té hraně do startovního uzlu → hrany trasy (body orientované
po směru jízdy) → po hraně spotu od cílového uzlu k průmětu parkovacího bodu → parkovací bod.
Jede-li auto už po hraně spotu směrem k parkovacímu bodu (jednosměrka to dovoluje a průmět
parkovacího bodu je před autem), čára vede rovnou po hraně.

### Za jízdy

- Postup: auto se promítá na úseky čáry od posledního známého úseku `− 2` dál; nejbližší vyhrává
  (při shodě dřívější). Zbývající vzdálenost = délka čáry od průmětu do konce.
- Přepočet: vzdálenost auta od čáry `> route.reroute_m` déle než `route.reroute_s` → nová trasa
  ze současné polohy.
- Dojezd: auto do `route.arrive_m` od parkovacího bodu → navigace končí, událost
  `arrived(spotId)` (háček pro spuštění minihry v pozdější feature), toast `arrived` na
  `nav.toast_s`.
- Kreslení: čára od průmětu auta do konce barvou `colorUiRoute`, šířka `route.line_width_m`
  v metrech světa, pod budovami (F) / v překryvné vrstvě (W). Je-li parkovací bod mimo obrazovku
  zmenšenou o `nav.arrow_margin_px`, na jejím okraji je šipka (`colorUiRouteArrow`, velikost
  `nav.arrow_px`) na průsečíku paprsku z kotvy auta k cíli s tímto obdélníkem, natočená k cíli.
- HUD: pilulka `routeTo(place, distance)` a tlačítko `routeCancel`.

### Formát vzdálenosti

- Metrické město: pod `nav.km_from_m` → `distanceM` zaokrouhleno na `nav.round_m`, jinak
  `distanceKm` s jedním desetinným místem.
- Imperiální (`units = imperial`): stopy = m × 3,28084, míle = m ÷ 1609,344; pod `nav.mi_from`
  mil → `distanceFt` zaokrouhleno na `nav.round_ft`, jinak `distanceMi` s jedním desetinným místem.
- Čas jízdy na kartě: `max(1, round(driveS ÷ 60))` min (`feedDriveMin`).

## Ladění

- W: `?goto=<spotId>` spustí po načtení navigaci ke spotu; `?feedSeed=<n>` dá prvnímu balíčku seed;
  `?route=<id>` vede navigaci po pevné trase z `content/bench/` (`specs/bench.md` v2).

## Ovladač (v9)

- Aplikace **Nastavení** má oddíl `gamepadTitle` (`specs/gamepad.md` „Pohled, HUD a orientace“): stav
  ovladače, přepínače `gamepadRotate` (jen F na telefonu) a `gamepadInvertY`, tabulka ovládání za
  jízdy `gamepadControls`.
- Akce `ctx2` bez druhého kontextového tlačítka otevře telefon rovnou v aplikaci **Mapa**.
- Akce `phone` (Menu ≡) telefon otevře, v telefonu ho zavře (`close`). B = zpět: z aplikace na domovskou
  obrazovku, z domovské obrazovky zavřít. Ovládání fokusem (A, B, kříž, L1 / R1) je fáze J4.
- Na šířku (F s ovladačem) smí telefon zabrat celou výšku obrazovky (místo `phone.height_pct`).

## Verze
- 11 – Mapa ovladačem: přiblížení R2 / L2, posun páčkami (dogfooding 2026-12-20).
- 10 – dogfood 0.2.0: kruhový pás feedu (`specs/feed.md` v3, `feedDone` jen po `over`), mezera mezi
  kartami a zmenšení se ztmavením odcházející karty, rozvržení karty na šířku s portrétem vlevo a
  nejmenší výška portrétu na výšku.
- 9 – oddíl Ovladač v Nastavení, Mapa z ovladače, telefon na šířku (`specs/gamepad.md`).

- 8 – aplikace Rádio před Nastavením (`specs/radio.md`).
- 7 – Spolu: karty výzev lidí nad feedem, hostitelem je člověk (`specs/coop.md` v5).
- 6 – Spolu: lidé v Kontaktech, karta Spolu nad feedem (`specs/coop.md` v4).
- 5 – Feed jako TikTok: karta sleduje prst, sousední karty nad a pod ní, `prev` (`specs/feed.md` v2),
  zámek osy, guma na koncích, odlet do stran s náklonem a nápovědou.
- 4 – Taxi v mřížce aplikací (`specs/travel.md`).
