# M8 – Spolu (pod-plán)

Plán: `Prompts/07-METROPOLE_COOP_PLAN.md` (C1–C13, defaulty K1–K10). Spec: `specs/coop.md` v7.
Server: `server/coop`, návod `docs/coop.md`. Parita F-086–F-094 (W `done` za S0–S5, F `done` v S6).
Postup v každé fázi: sdílená vrstva → W → parita, jako u M5. Server běží na JODA za Cloudflare
Tunnelem (`docs/coop.md`), web na Pages se Spolu; nasazuje se jen na Ol1nův pokyn, zásady soukromí dřív (C13).

| Fáze | Obsah | Stav |
|---|---|---|
| S0 | spec, schéma, tuning, barvy, texty, slova, server, coopbots, deploy, měření | hotovo (níže) |
| S1 | vidím lidi (W), brána K1 se dvěma telefony | W hotovo (níže); čeká na nasazení serveru a bránu K1 |
| S2 | signály a parta (W) | W hotovo, nasazeno (níže); K1 přeskočena (Ol1n 2026-11-30) |
| S3 | město žije i o samotě (W) | W hotovo, nasazeno (níže) |
| S4 | společné minihry (W), kontrakt v2 | W hotovo, nasazeno (níže) |
| S5 | srazy (W) | W hotovo, nasazeno (níže) |
| S6 | appky (F), odkaz do appky, propojení zařízení, oznámení | F S1–S5 hotovo, odkaz a oznámení čekají na Ol1na, propojení zařízení ne (níže) |

## S0 – OVĚŘ

| OVĚŘ | Zjištění |
|---|---|
| Kde leží proto a jak z něj `metro gen` dělá kód | `tools/citypack/proto/citypack.proto`; `metro gen` (`tools/metro/internal/gen/proto.go`) pouští `protoc` s `--dart_out` do `packages/shared_gen/lib/src/pb`, `--es_out` (protoc-gen-es z `web/node_modules`) do `web/src/gen/pb` a `--go_out` do citypacku; verze v CI (`.github/actions/setup-shared`): protoc 36.2, protoc_plugin 25.1.0, protoc-gen-go 1.36.12. Teď `gen.Protos` bere složky s vlastním cílem pro Go: `server/coop/proto` → `server/coop/internal/pb`, Dart a TS do stejných složek jako citypack. Ruční export `packages/shared_gen/lib/coop_pb.dart` jako u citypacku. |
| `metro guard` a `server/` | `metro.yaml` vyjmenovává jen `flutter`, `web` a `shared_generated`; `guard.Owner` vrací pro cokoli jiného `shared`, takže `server/coop` patří větvím `shared/…` bez změny kódu (poznámka v `metro.yaml`). PR #347 prošel `metro guard` v CI. |
| Knihovna WebSocketu | `github.com/coder/websocket` v1.8.15 (2026-06-15), dřív `nhooyr.io/websocket`, udržuje Coder, čistě Go, žádné závislosti, kontext v API. `gorilla/websocket` má poslední vydání v1.5.3 (2024-06). |
| SQLite bez cgo | `modernc.org/sqlite` v1.63.0 (2026-11-22); `CGO_ENABLED=0 go test ./...` a build projdou. |
| První volné číslo milníku | M7 patří plánu 06 → **M8**. |
| První volné F-id | F-085 bylo poslední → **F-086**. |

## S0 – co je hotové

- `specs/coop.md` v1: spojení, totožnost, jméno ze slov, seznamy (indexy), místnosti a parta,
  poloha a okruh, signály, meze, data a lhůty, P0 pravidla, vektory.
- `server/coop/proto/coop.proto`; test C4 `internal/schema`: žádné pole `string`, mapa ani `Any`,
  `bytes` jen vyjmenovaná id a klíče pevné délky.
- `content/tuning.yaml` → `coop`, `design/tokens.json` → `color.coop` (osm barev kroužků, parta,
  jmenovka, šipka, sloup, stopa, cedulka), `i18n` `coop*` včetně 32 přídavných a 32 podstatných
  jmen (česky mužský rod životný).
- `metro gen` → `server/coop/internal/shared` (tuning `coop`, města v pořadí `CityId` s obdélníkem
  oblasti v dm, památky, kandidáti srazu = hero památky, spoty, čtvrti, katalog, auta, počty slov).
- `vectors/coop.json`: 11 případů, 88 kroků (kódování zpráv klienta i serveru, město dne, sraz
  včetně hrany bloku, výsledek dua proti sobě a v týmu, otisk stavu). Nahrává Go
  (`go run ./cmd/coopvectors`), test hlídá aktuálnost a obousměrné kódování.
- Server: `internal/hub` (místnosti s `room_max`, parta drží instanci, barvy kroužků, polohy do
  `aoi_m`, nejbližších `aoi_full` v plné frekvenci, tečky pro mapu, signály se stropem, blokování,
  přejmenování jednou denně, meze velikosti, četnosti, spojení z adresy, hranic, rychlosti a
  pořadí), `internal/store` (SQLite, lhůty a mazání), `internal/web` (`/v1/ws`, `/v1/cities`,
  `/healthz`, `/metrics` zvlášť a jen místně), `cmd/coop`, `cmd/coopbots`, `Dockerfile`,
  `deploy/compose.yaml` (port jen na 127.0.0.1, cloudflared v profilu `tunnel`), `.env.example`.
- CI: job `coop-server` v `shared.yml` (`go vet`, `go test`, `go build`, `CGO_ENABLED=0`).

### Úpravy po měření dat (proti prvnímu návrhu v PR #347)
Plná místnost 24 botů na jednom místě (sraz) dala 10,2 MB/h, nad rozpočtem 8 MB/h. Proto:
`heading` 0–1023 (místo 0–65535), `t_ms` mod 65536, server v `Poses` nevyplňuje `seq`
(pořadí kontroluje sám) a `aoi_full` 6 (místo 8; další auta v okruhu 1× za sekundu). Tytéž
zprávy, jen menší čísla: 9,1 → 7,2 MB/h. Spec zůstává v1, žádný klient ji ještě neimplementuje.

## S0 – měření: 200 botů, 10 minut

2026-11-29 20:05–20:15, MacBook (Apple Silicon, macOS), server `CGO_ENABLED=0` binárka
`cmd/coop` a `cmd/coopbots` na stejném stroji přes `ws://127.0.0.1` (bez TLS), `COOP_IP_HEADER`
s vymyšlenou adresou na bota. `coopbots -n 200 -d 10m -ramp 20s -cluster 0.5`: boti rovnoměrně
ve čtyřech městech (50 na město, tři instance), polovina krouží kolem památky srazu, polovina
jezdí mezi spoty, signál za 20–60 s, ping po `ping_s`. Paměť a CPU z `ps` každých 5 s.

| Co | Naměřeno | Rozpočet |
|---|---|---|
| Spojení | 200 / 200, 0 odmítnutých, 0 chyb | – |
| Paměť serveru (RSS) | nejvýš **36,7 MB**, na konci 33,9 MB (Go heap 8,9 MB) | 150 MB |
| CPU serveru | **0,13 jádra** průměr (81,9 s CPU za 618 s), špička vzorku 21 % | 0,5 jádra |
| Zprávy | 987 290 dovnitř (1 618/s), 795 535 ven (1 304/s) | – |
| Data na bota | průměr **4,2 MB/h**, nejvíc 7,1 MB/h, kroužící kolem srazu 6,8 MB/h | 8 MB/h |
| Vidění | průměrně 15,7 různých lidí na bota, 34 cizích poloh za sekundu | – |
| Zahozené | 1 528 × `speed`: kroužící boti v 20:10 přeskočí k památce dalšího srazu (artefakt botů, server správně čeká 2 s); jinak 0 | – |

Data jsou užitečná data WebSocketu včetně hlaviček rámců, bez TLS a TCP/IP. Nejhorší případ zvlášť:
24 botů v jedné instanci na jednom místě (`-n 24 -city 1 -cluster 1 -d 60s`): **7,2 MB/h**
(23 lidí v okruhu, 65 cizích poloh za sekundu).

## S1 – Vidím lidi (W)

Ol1n 2026-11-29: S1 hned, brána L se přeskakuje (K8), server poběží doma na stroji JODA (Ubuntu)
za Cloudflare Tunnelem (K2), doména default K4 (poddoména `olin.now`, adresa zatím není).
PR #350 (shared: coop v2, traffic v4, pedestrians v2, firstrun v2), #351 (web), #353, #354
(coop v3 po měření plné místnosti), #355 (web v3), zásady soukromí #352 (**draft, nesloučený**,
C13).

| OVĚŘ | Zjištění |
|---|---|
| Jak provoz zastavuje za tramvají | `Traffic.trams` (`TramObstacle`: x, y, heading, layer, pološířky) plní `DriveWorld`; `gapAhead` bere článek ve stejné vrstvě v jakémkoli směru přes `gapTo` (podélná mezera v koridoru). Cizí auta jdou stejnou cestou jako `Traffic.peers` (traffic v4), před kontrolou honící hlídky, takže čeká i hlídka. |
| Co bere `peds.update` | `update(dt, cars: CarPose[], viewRadius, night)`, `cars[0]` = hráč (střed vzniku a zániku), uskakuje se všem v seznamu; dosud se předával jen hráč (provoz ne). Cizí auta do `ped_range_m` od hráče se přidávají za hráče (pedestrians v2). |
| Konzole při nedostupném serveru | Neúspěšný WebSocket i `fetch` zapíše Chrome do konzole sám jako síťové hlášení (`WebSocket connection … failed`, `net::ERR_CONNECTION_REFUSED`); z JS to potlačit nejde. Hra sama nic nehlásí a žádná výjimka nevznikne; kouřový test hlášení prohlížeče vypisuje zvlášť. S obnovou 1, 2, 4, 8 … 60 s je to 5 řádků za prvních 15 s. |
| Dva panely jednoho prohlížeče | Sdílejí `localStorage`, tedy `id`; server staré spojení téhož `id` zavře. Proto Web Locks `metropole-coop`: Spolu drží jen jedna karta. |

### Měření (MacBook Apple Silicon, místní `server/coop`, Chromium z Playwright)

| Co | Naměřeno | Rozpočet |
|---|---|---|
| Kouřový test, dva prohlížeče (`npm run smoke:coop`) | oba se vidí (kroužek, jmenovka, peer ve stopě), socket až po prvním snímku, 0 chyb | – |
| Druhý běh, server vypnutý (`--down`) | hra jede, stav `waiting`, 0 chyb hry; 6 síťových řádků prohlížeče za 15 s | bez chyb |
| Skok cizího auta přes 3 m (scénář P1, 150 ms kolísání, 5 % ztrát, 10 min) | **0 za minutu**, chyba polohy průměr 0,20 m, nejvíc 0,68 m (i při 500 ms a 20 %: 0) | ≤ 1/min |
| Čas snímku p99, `?bench` NYC, Chrome s GPU (120 Hz) | **10,3 ms** bez Spolu (3 běhy) i s `?coopsim=8` (2 běhy), p50 8,3 ms: **+0 %** | ≤ +5 % |
| První snímek (5 dvojic, swiftshader) | build bez adresy 808–888 ms, build se Spolu 801–868 ms | beze změny |
| Data přes skutečný WebSocket, dva lidé | 0,8–0,95 MB/h (rámce WS), odhad s TLS 1,4–1,7 MB/h | 8 MB/h |
| Data, plná místnost (prohlížeč + 23 botů u srazu, Tokio) | **7,0 MB/h** (rámce WS, 15,6 zpráv/s), odhad s TLS **8,2 MB/h** | 8 MB/h |

Data = užitečná data a hlavičky rámců WebSocket z CDP (`Network.webSocketFrame*`); TLS odhad
+22 B na rámec (záznam TLS 1.3: hlavička 5, typ 1, tag 16), bez TCP/IP. Swiftshader (bez GPU)
dal p99 91 ms jen jako kontrolu, že běh projde; srovnání je z běhů s GPU.

**Plná místnost na jednom místě je s TLS těsně nad rozpočtem 8 MB/h** (běžně 1–4 MB/h). Po bráně
K1 zvážit `aoi_full` 5 nebo `far_hz` 0,5 (jen čísla v `tuning.yaml`, server i klient je čtou).

### Co dělá Ol1n pro nasazení na JODA
Seznam v `docs/coop.md` „Domácí server s Ubuntu“: Docker, `.env` (`COOP_ORIGINS`), tunel
v Cloudflare Zero Trust a jeho token, veřejný hostname → `coop:8080`, `docker compose --profile
tunnel up -d --build`, ověření `/healthz`; pak sloučit PR se zásadami (#352, datum), nastavit
proměnnou repozitáře `VITE_COOP_SERVER` a večer bránu K1 se dvěma telefony (`plans/verify.yaml`).

## S2 – Signály a parta (W)

Ol1n 2026-11-30: S2 hned, brána K1 se přeskakuje. PR #359 (shared: coop v4, protokol 2, economy v2,
phone v6, cities v3, server: kontakty, odchod z party, čtvrť, `Room.party`), #360 (spec: stopa peera
po dlouhé mezeře), #361 (web), tento PR (parita W done).

| OVĚŘ | Zjištění |
|---|---|
| Pořadí seznamů `THING_*` proti balíčku | `spots.pb` a `landmarks.pb` všech čtyř měst mají stejné pořadí jako `metro gen` (`server/coop/internal/shared`): W bere index přímo z balíčku. |
| Klakson ve W | Žádný nebyl: přibylo tlačítko v HUD a klávesa H (`specs/coop.md` v4 „Klakson“). |
| Aplikace Kontakty ve W | Nebyla zaregistrovaná (NPC kontakty jen v dialozích): se Spolu ji registruje `web/src/coop`. |
| Závislost na knihovně QR | Přidání balíčku npm zamítnuto; vlastní enkodér (`web/src/coop/qr.ts`, bajtový režim, úroveň M, verze 1–10, maska podle penalizace), test RS a formátu proti normě, kouřový test ho čte `BarcodeDetector`. |
| `metro gen` a seznam v `tuning coop` | Server bral jen skaláry; seznamy (`people_badges`) jsou jen pro klienty a server je přeskočí. |
| Stopa peera po návratu do okruhu (chyba S1) | 16bitové hodiny po mezeře přes 32,8 s se mohly rozbalit o 65 536 ms dozadu a peer se už neukázal; od v4 se stopa po takové mezeře začne znovu (test ve W, našel kouřový test S2). |
| Stropy odměn proti farmení | Stav stropů (`coop` v economy v2) drží zařízení mimo uložení (`metropole:coopEco`); test: dvě „okna“ za sebou dají dohromady jen `coop_day_cap`. Dva prohlížeče s různým `id` jsou dva hráči (přiznaná mez, C10). |

**Hotovo:** kolo signálů (dlouhý klakson; pozdravy, pozvánky, po hře; limit `signal_min_ms` i v klientovi),
klepnutí na jmenovku = karta člověka (signál jen jemu, ztlumit, zablokovat, přidat do kontaktů),
pozvánky s Jedu / Teď ne a navigací oběma, blokování (zmizí i z mapy, posílá se po každém `Room`),
parta jedním klepnutím s odkazem `?party=` (adresa z `location`) a QR, kontakty se vzájemným
souhlasem a aplikace Kontakty (online, město, čtvrť, Jedu za ním, jiné město přes Cesty), plácnutí,
konvoj, bonus první společné minihry dne (economy v2 se stropy na člověka a den), Pas: sekce Lidé
s odznaky 1/5/25, karta Spolu nad feedem, počty lidí v Cestách, zásady soukromí.

### Měření (MacBook Apple Silicon, místní `server/coop`, Chromium z Playwright)

| Co | Naměřeno | Rozpočet |
|---|---|---|
| `smoke:coop` (dva prohlížeče) | signál „Ahoj“ v B; pozvánka dovede oba na `zofin_minigolf`; vzájemný kontakt („online · Praha · Nové Město“); odkaz party s QR přečteným `BarcodeDetector`; zlatý kroužek; blokování: 0 duchů a 0 teček na mapě; 0 chyb hry | – |
| `smoke:coop --down` | stav `waiting`, 0 chyb hry, 6 síťových řádků prohlížeče | bez chyb |
| Data přes WebSocket, dva lidé, 60 s | A stojí **0,64 MB/h** (s TLS ~1,1), B jede **0,57 MB/h** (s TLS ~1,0); S1 0,8–0,95 MB/h | 8 MB/h |

**Nasazení 2026-11-30:** po sloučení #361 nasadil Pages web `d056359` (`coop.protocol` 2) a hned
potom JODA server ze stejného commitu (`docker compose --profile tunnel up -d --build`, log `coop up
protocol 2`, `/healthz` ok, svazek `metropole-coop_coop-data` zachován, schéma jen přibylo).
`smoke:coop` proti `https://lioilsources.github.io/GTT/` a veřejnému serveru prošel celý (signál,
pozvánka na `zofin_minigolf` u obou, kontakt, odkaz party s QR, zlatý kroužek, blokování, 0 chyb);
data obou aut za jízdy 1,07 MB/h (s TLS ~1,8). V databázi zůstali dva testovací hráči ze smoke testu.

Data na hráče nerostou: zprávy S2 jsou řídké (signál nejvýš 1 za 2 s, seznam kontaktů jen
s otevřenou aplikací po `contacts_refresh_s`, `Where` jen při změně čtvrti), poloha se nemění.
Server navíc drží v SQLite kontakty, souhlasy a party (desítky bajtů na řádek).

## S3 – Město žije i o samotě (W)

Ol1n 2026-11-30: „Pokračuj S3“. PR #364 (shared: coop v5, protokol 3, economy v3, phone v7, server,
coopbots `-s3`), #365 (zásady soukromí, sloučené před nasazením serveru), #366 (web), tento PR
(parita W done F-025, F-086, F-092).

| OVĚŘ | Zjištění |
|---|---|
| Tabulky ze S0 | `records`, `challenges`, `notes`, `traces` existovaly se sloupci, které S3 stačí (jméno se bere z `players`). Přibylo jen `note_thanks`, `counters` (id cedulky se nikdy neopakuje, `rowid` SQLite by se po smazání poslední cedulky mohlo vrátit) a indexy; test otevře databázi S2 a data zůstanou. |
| „Rozsah skóre podle katalogu“ | Katalog miniher rozsah skóre nemá (jen `target_min`). Server proto bere `target_min` · `record_ms_factor` jako strop času a obecný `record_score_max`; `metro gen` dává serveru `MinigameTargetMin`. |
| Stopa a `max_msg_bytes` 512 | Celá stopa (180 s) by měla ~2,5 kB: posílá se po částech `TracePart` každých 15 s (~0,2 kB, rozdíly jako `repeated sint32`, žádné `bytes` – C4 test platí dál). |
| Nasazení bez výpadku verze | `coop.protocol_min` 2: server S3 bere i klienty S2, zprávy S3 jsou nepovinné. Nasazen server první (stará karta webu hrála dál), pak sloučen web. |
| `seed` partie | Smyčka W ho dřív nevracela: `LoopOutcome.seed/playedMs` a `LoopApi.seedFor` (výzva se hraje se stejným zadáním). |

**Hotovo:** `Result` po dohrané minihře, rekord dne a místa (hláška), karty výzev nad feedem hostované
lidmi (kontakty první), „Jedu“ hraje `seed` výzvy a řekne, jestli překonal; cedulky z kola signálů
(6 šablon + spot s minihrou, památka, fotomísto), u silnice s autorem a stářím, dík krátkým klaksonem
(+5 oběma přes economy v3, autorovi i později), vlastní cedulky v Nastavení; stopy: nahrávání po
částech, přehrávání průsvitného auta se jmenovkou „stopa · před 3 h“, vypínač „Nahrávat stopy jízdy“
(vypnutí smaže stopy na serveru). Lhůty: dotazy berou jen živé řádky, úklid každou hodinu; test
s podstrčenými hodinami (`internal/hub` `TestAloneSeesBotDataThenItExpires`, `internal/store`).

### Měření (MacBook Apple Silicon)

| Co | Naměřeno | Rozpočet |
|---|---|---|
| `smoke:coop` místně (S1+S2+S3) | S2 beze změny; sám ve městě: 3 výzvy, 4 cedulky, 3 stopy z botů, dík +5, vlastní cedulka, vypínač stop, 0 chyb | – |
| `smoke:coop --s3only` proti `https://lioilsources.github.io/GTT/` a JODA | 2 výzvy, 2 cedulky, 3 stopy, dík +5, 0 chyb | – |
| Data hráče sám se stopami, jízda 60 s | místně **0,70 MB/h** (s TLS ~1,17), proti nasazenému **0,73 MB/h** (s TLS ~1,23); S2 0,6–1,1 | 8 MB/h |
| Data dva lidé (S1/S2 část proti nasazenému) | 1,08 MB/h (s TLS ~1,85) | 8 MB/h |
| Čas snímku p99, `?bench` NYC, Chrome s GPU (120 Hz), 2 běhy | `?coopsim=8`: 9,8 a 9,5 ms; `?coopsim=8&simtraces=3`: 10,1 a 10,3 ms (p50 8,3 ms všude); S1 bez Spolu 10,3 ms | ≤ +5 % s 8 auty |

Stopy jsou 3 auta navíc k osmi lidem: +0,5 ms p99 (~+5 % proti 8 autům, v rozptylu běhů; pod
hodnotou S1 bez Spolu). Swiftshader v kouřovém testu (8 s, stopy zapnuté / vypnuté) dal místně
p99 133 / 50 ms a proti nasazenému 66,7 / 66,7 ms – jen kontrola, že běh projde, srovnání je z GPU.
Server: zápis stopy jednou za 15 s na hráče (nahrazuje řádek), `Traces` nejvýš 3 × ~2,5 kB za 120 s.

**Nasazení 2026-11-30:** po sloučení #364 a #365 JODA `git pull && docker compose --profile tunnel
up -d --build` (log `coop up protocol 3`, `/healthz` ok, `/v1/cities` ok, svazek zachován), pak
sloučen #366 a Pages nasadil web `29df816` (protokol 3). V ostré databázi zůstala data testů:
testovací hráči kouřových testů (A, B, C a pomocné stránky c0) a dva boti (profily vyexpirují
za rok, kontakt A–B a jejich parta s nimi), 2 výzvy a rekordy Minigolfu na Slovanském ostrově od botů (výzvy a rekord
dne týden, rekord místa s profilem), 3 cedulky (2 botů, 1 hráče C; týden) a 1 dík, stopy botů
a testovacích hráčů (72 h). Ručně se nemažou.

## S4 – Společné minihry (W)

Ol1n 2026-12-01: „Pusť se do toho“. PR #369 (shared: coop v6, protokol 4, kontrakt miniher v2, economy v4,
server), #370 (zásady soukromí, sloučené před nasazením serveru), #371 (web), tento PR (parita W done
F-025, F-086, F-093).

| OVĚŘ | Zjištění |
|---|---|
| Porovnání výsledků dua ze S0 | `versus` a `team` ve vektorech platily; přibyly okrajové případy (přerušená proti dohrané, shoda hvězd a skóre, oba přerušení v týmu). Chybějící výsledek druhého (vypršení) se bere jako přerušená hra. |
| Jak poslat tah bez textu (C4) | Akce šesti her jsou jen celá čísla: tah = čísla polí v pevném pořadí (op `move`/`unmove`, nahrává Go). Index do `legalActions` by závisel na pořadí generátoru, proto ne. |
| Kontrakt v2 a Dart testy vektorů | Verze kontraktu (README v2) žádný test nehlídá; nové případy `table: …` v `vectors/<hra>.json` mají vypsané tahy strany `ai` a Dart je přehraje beze změny (flutter test šesti her zelený), řádky her zůstaly F done. Kód F (místo u stolu v UI) je F-093 `todo` do S6. |
| Kdo je na tahu | Všech šest her má ve stavu `turn` (`player`/`ai`) a začíná `player` (hostitel); reversi pasuje akcí `cell: -1`, takže tahy se vždy střídají. |
| Ztracený rámec u stolu | Kouřový test našel zaseknutí: rychlé tahy narazily na kbelík `max_msgs_per_s` a zahozený `MoveAck`/`Move` zastavil partii. Opraveno v protokolu: tah bez potvrzení klient po `table_resend_s` pošle znovu, server ho přepošle, druhý potvrdí znovu (i když mezitím táhl), potvrzení se tahajícímu vrací jako `MatchPeer{PEER_PROGRESS}`. |
| Společný start Sprintu | Odpočet ve světě běží v čase hry (krok se při pomalém snímku ořízne); start podle hodin ke `start_ms` dal rozdíl 294 ms → po opravě 44–98 ms (místně i proti nasazenému). |
| Data na serveru | Zápasy jen v paměti (`internal/hub/s4.go`), databáze beze změny; restart serveru běžící zápasy ukončí (klient to pozná do 2 s po `Room`). Zásady soukromí doplněné o společné hry (#370). |

**Hotovo:** volba režimu v kole signálů (proti sobě, v týmu, u jednoho stolu jen u hry z `table_games`),
zápas po „Jedu“ (stejný `seed` a obtížnost ze serveru), čekání na spotu („Čekáš na …“ / „… na tebe čeká“),
společný start podle času serveru, pruh s průběhem druhého (vteřiny hry, ve Sprintu kontroly), verdikt
proti sobě a v týmu, odměny `duo`, `win`, `team`, `arrive` se stropy (pair cap 60 → 120); u jednoho stolu
dáma, šachy, piškvorky, čtyři v řadě, reversi a mlýn s tahy přes server, otiskem po každém tahu,
hodinami tahu (90 s), odpojením a návratem (60 s, pak kontumace), odchodem = prohra, host vidí dámu a
šachy otočené; Sprint se společným startem a konvoj do čtvrti s odměnou za dojetí pohromadě.

### Měření (MacBook Apple Silicon, Chromium z Playwright)

| Co | Naměřeno | Rozpočet |
|---|---|---|
| `smoke:coop` místně (S1–S4) | S1–S3 beze změny; stejné zadání: jeden `seed`, čekání, společný start, průběh, verdikt (oba vzdali = remíza); dáma u stolu 40–48 tahů s odpojením B uprostřed: A vidí „odpojil“ i „je zpět“, oba skončí se stejným otiskem a opačným výsledkem; Sprint: start 44–47 ms od sebe, stejný cíl; 0 chyb | – |
| `smoke:coop --s4only` proti `https://lioilsources.github.io/GTT/` a JODA | totéž: dáma 48 tahů se stejným otiskem, Sprint start 98 ms, cíl `powder_tower` u obou, 0 chyb, 0 síťových řádků | – |
| Data hráče u stolu (tempo testu ~3 tahy/s) | místně 1,9–2,5 MB/h (s TLS 3,5–4,3), nasazený 1,6–2,0 MB/h (s TLS 3,0–3,4); 17–23 zpráv/s | 8 MB/h |
| Data hráče ve Sprintu ve dvou (oba jedou) | místně 1,1–1,2 MB/h (s TLS ~1,9), nasazený 1,1 MB/h (s TLS ~1,9) | 8 MB/h |
| Data dva lidé bez hry (S1/S2 část místně) | 0,8 MB/h (s TLS ~1,4) | 8 MB/h |

Tah s potvrzením jsou čtyři zprávy po 10–20 B (Move, MoveIn, MoveAck, potvrzení), při lidském tempu
(tah za 5–20 s) přidají k polohám pod 0,1 MB/h; čísla u stolu výše jsou zrychlená testem. Průběh stejného
zadání je jedna zpráva ~10 B za `match_progress_s` (2 s).

**Nasazení 2026-12-01:** po sloučení #369 a #370 JODA `git pull && docker compose --profile tunnel up -d --build`
(log `coop up protocol 4`, `/healthz` ok, `/v1/cities` ok, svazek zachován, databáze beze změny), pak
sloučen #371 a Pages nasadil web `1dfc140` (protokol 4). V ostré databázi z testů zůstali dva noví
testovací hráči kouřového testu (profily vyexpirují za rok) a výsledek dámy u stolu na Karlově náměstí
(`Result` S3: výhra hosta 3 ★ se skóre 0 a prohra hostitele) jako rekord dne a výzva (týden) a případně rekord
místa (do smazání profilu); hry stejného zadání byly vzdané a Sprint ukončený, ty se neukládají. Zápasy a tahy
byly jen v paměti. Ručně se nemaže nic.

## S5 – Srazy (W)

Ol1n 2026-12-01: „Pokračuj“. PR #374 (shared: coop v7, protokol 5, economy v5, firstrun v3, cities v4, server),
#375 (zásady soukromí, sloučené před nasazením serveru), #376 (web), #377 (kouřový test proti nasazenému),
tento PR (parita W done F-025, F-086, F-094).

| OVĚŘ | Zjištění |
|---|---|
| Výběr památky srazu (P0 od S0) a `/v1/cities` | `rules.MeetAt` v Go i W a vektory `meet` platily; `/v1/cities` vrací `meet`, `meetStartS`, `meetPhase` z téhož pravidla. Přibyly vektory srazů 2026-12-01 9–12 h ve všech čtyřech městech se skutečnými kandidáty (Go je nahrává, W přehrává, F v S6); kouřový test porovná dva prohlížeče a server (místně i proti nasazenému). Existující texty `coopMeetSoon`, `coopMeetNow` ze S0 se použily. |
| Skupinová fotka a `specs/photo.md` | Pravidla `photo` (P0) ani razítka Pasu se nemění: fotka srazu používá jen pohled Foťáku (pauza `photo`, nájezd kamery), proto `photo.md` a `passport.md` zůstaly v1 (vyšší verze by vynutila nové `specVersion` ve vektorech a F bez změny pravidel). Chování je v `coop.md` v7, pohlednice jsou zvláštní stránka Pasu (jako Lidé). |
| Hodina srazu na serveru | Server ji nehlídá (C7, hlídá klient): díky tomu jde test proti nasazenému serveru bez čekání přes ladicí `?meetshift` (jen s `?debug`). Server hlídá jen kandidáta srazu, vzdálenost odesílatele a jednu fotku za `meet_shot_min_s` v instanci. |
| Snímek obrazovky | `engine.onEndFrameObservable` + `drawImage` WebGL plátna a překryvu ve stejném snímku (bez `preserveDrawingBuffer`), zmenšeno na 288 px, JPEG ~58 kB; v zařízení nejvýš 12 fotek (`localStorage` `metropole:coopCards`), bez místa zůstane záznam bez obrázku. |
| Kilometry party | Počítá server z přijatých poloh (klient nic neposílá navíc): člen přičte vlastní ujetou vzdálenost, když je jiný člen téže party do `convoy_m`, oba aspoň `convoy_min_mps`, stejná vrstva, poloha do 2 s. V paměti, do SQLite (`party_weeks`) každých 30 s a při vypnutí; test otevře databázi S4 a data zůstanou. |
| Boti proti nasazenému serveru | Cloudflare odmítne klientskou hlavičku `CF-Connecting-IP` (403): boti jdou bez ní (jako v S3), pět spojení z jedné adresy je pod `max_conns_per_ip`. |

**Hotovo:** sraz v celou hodinu (karta jednou za hodinu: „Za N min sraz: …“ / „Sraz právě běží: …“ s Jedu = navigace
k památce a Teď ne; když jinde jezdí víc lidí a jejich sraz je blízko, „Jet do … · jezdí tam N“ otevře Cesty), tyrkysová
pilulka v HUD (památka, za kolik minut / kolik zbývá, vzdálenost; klepnutí = navigace), šipka na okraji, čárkovaný kroužek
fotozóny, bod na mapě, sraz na úvodní kartě a u všech měst v Cestách; skupinová fotka pro všechny naráz (tlačítko u památky
během srazu, `MeetShot` → `MeetShotGo` se společným časem, kamera nad památku a auta, odpočet se jménem fotografa, záblesk,
pohlednice v Pasu s datem a počtem aut, odměna 10 za každé další auto se stropem 80 jednou za hodinu srazu); cíl party
na týden (30 km v konvoji, postup v Nastavení → Spolu → parta, pohlednice týdne).

### Měření (MacBook Apple Silicon)

| Co | Naměřeno | Rozpočet |
|---|---|---|
| `smoke:coop --s5only --weekbots 6 --full` místně | A, B a server stejná památka hodiny (`bridge_tower`); upozornění, Jedu → navigace `coop:lm:st_nicholas`, pilulka, mapa, Cesty se srazy čtyř měst; fotka se 3 boty: **4 auta**, obrázek 59 kB v Pasu, +30; týden party 6 botů v konvoji → 33,7 / 30 km → pohlednice týdne; 0 chyb | – |
| `smoke:coop --s5only` proti `https://lioilsources.github.io/GTT/` a JODA | dva klienti a server `vysehrad` pro 11:00; fotka se 3 boty: 4 auta, 58 kB, +30; `PartyWeek` po založení party; 0 chyb, 0 síťových řádků | – |
| Data, plná místnost na srazu (prohlížeč stojí u památky + 23 botů kroužících kolem, Praha) | **5,06 MB/h** (rámce WS, 9,9 zpráv/s), s TLS **~5,85 MB/h**; boti 5,7 MB/h | 8 MB/h |
| Data, 24 botů na jednom místě (`coopbots -n 24 -cluster 1`) | `aoi_full` 6: 6,98 MB/h, s TLS **8,33**; 5: 6,33 / 7,68; **4: 5,70 / 7,06** | 8 MB/h |
| Čas snímku, `?bench` NYC, Chrome s GPU (Metal, bez omezení snímků), 412 × 915 @2× | bez Spolu p99 5,1 ms (2 běhy), `?coopsim=8` 5,9 ms, `?coopsim=23` 7,1 a 7,4 ms (p50 1,5 / 2,2 / 3,4 ms) | 120 Hz = 8,3 ms |
| Čas snímku v kouřovém testu (swiftshader, jen kontrola běhu) | sám p99 133 ms, s 23 boty 100 ms | – |

**Úprava tuning:** plná místnost na jednom místě byla s TLS nad rozpočtem (8,33 MB/h u botů, S1 v prohlížeči 8,2), proto
`aoi_full` 6 → 4 (nejbližší 4 auta 8× za sekundu, další v okruhu 1× za sekundu s dopočtem): boti 7,06, prohlížeč na srazu
5,85 MB/h s TLS. Bench bez omezení snímků je citlivější než měření S1/S3 při 120 Hz: 23 cizích aut přidá ~2,3 ms p99,
snímek ale zůstává pod 8,3 ms (8 aut +0,8 ms; měření S1 při 120 Hz dávalo +0 %).

**Nasazení 2026-12-01:** po sloučení #374 a #375 JODA `git pull && docker compose --profile tunnel up -d --build` (log
`coop up protocol 5`, `/healthz` ok, `/v1/cities` ok, svazek zachován, schéma jen přibylo: `party_weeks`), pak sloučen
#376 a Pages nasadil web `37ae2d3` (protokol 5). Web po #374 (`138e3ad`) posílal protokol 5 se starým kódem; server ho
bral (kontroluje jen `protocol_min`). V ostré databázi z testů zůstali čtyři noví testovací hráči kouřového testu (dva
z běhu, kterému boti spadli na 403) a tři boti (profily vyexpirují za rok) a jedna parta testovacího hráče se členstvím
(týden party 0, do `party_weeks` se nic nezapsalo). Fotky a povely k fotce server neukládá. Ručně se nemaže nic.

## Rizika a co zbývá
- Rozpočet dat je těsný jen v plné místnosti na jednom místě; ověřit v kouřovém testu S1 se
  skutečným TLS (odhad +1,4 MB/h za TLS záznamy při ~17 zprávách za sekundu).
- `/v1/cities` je veřejné a bez spojení; počty lidí po městech nejsou osobní údaj.
- Zprávy S5 (fotka na srazu) přijdou jako nová pole a vyšší verze specifikace.
- Před nasazením: zásady soukromí a obrazovka O hře jsou v draft PR #352 (C13); `docs/release.md`
  pro story (S6). „Smazat moje údaje“ v Nastavení zatím není (zásady uvádějí e-mail).
- Tramvaje cizí auta neberou.
- F klient: parita F-086…F-092 a F-025 (economy v3) `todo` do S6 (C11).
- Ověřit S3 na telefonu (`plans/verify.yaml` M8-S3); „Smazat moje údaje“ pořád chybí (zásady uvádějí e-mail).
- Server nemá rozhodčího: výsledek jde podvrhnout v mezích; škoda je malá (žádné žebříčky světa).
- Ověřit S2 na dvou telefonech (`plans/verify.yaml` M8-S2); obě auta v kouřovém testu se schématem A samy
  jedou, proto test staví B vedle A teleportem a čeká, až ho server po 2 s tolerance skoku přijme.
- S4: ověřit na dvou telefonech (`plans/verify.yaml` M8-S4); restart serveru ukončí běžící zápasy (jsou jen
  v paměti); průběh stejného zadání ukazuje čas hry, ne skóre (hry skóre během partie nehlásí).
- F klient: F-093 (místo u stolu, zápasy) a F-025 v4 `todo` do S6.
- S5: ověřit na dvou telefonech (`plans/verify.yaml` M8-S5); fotka srazu na WebGPU nevyzkoušená (snímek se bere
  na konci snímku z plátna); parkující boti mají stav „jede“ (boti, ne klient); F-094 a F-025 v5 `todo` do S6.

## S6 – Appky (F)

Ol1n 2026-12-02: „Flutteru chybí hodně. Doraž appku do stavu webu.“ PR #391 (`packages/coop_core`: klient
protokolu 5, P0 pravidla, prokládání, totožnost, seznamy), #392 (kontrakt miniher v2 ve F: místo u stolu
v `mg_api` a šesti hrách), #399 (Spolu v appce S1–S5), #402 (zásady soukromí: Spolu i v appce), #403
(release workflowy s `COOP_SERVER`, `docs/coop-apps.md`), #404 (odkaz pozvánky do appky, oznámení za
přepínačem, společný start Sprintu), tento PR (parita F done F-086…F-094).

| OVĚŘ | Zjištění |
|---|---|
| Bajty zpráv v Dartu | Dart protobuf zapíše pole, které bylo nastavené, i s výchozí hodnotou (`wheels: 0` z JSON i `Look(wheels: 0)` z konstruktoru) – 6 vektorů `encode` neprošlo. `coop_core` proto před zápisem výchozí skalární hodnoty smaže (`normalized`), pak 88/88 `encode` a všechny ostatní ops (vektory v7) shodně s Go a W. |
| Adresa serveru v appce | `--dart-define=COOP_SERVER`; release workflow ji bere z proměnné repa `COOP_SERVER`, jinak `VITE_COOP_SERVER`. Server pouští WebSocket bez `Origin` (dart:io ji neposílá), `COOP_ORIGINS` se appky netýká. |
| Síť v appce | macOS sandbox potřeboval `com.apple.security.network.client` (bez něj appka tiše nebyla online), Android release neměl `INTERNET` (jen debug/profile) – obojí doplněno. |
| Coopboty proti nasazenému serveru | Výchozí `-ip-header CF-Connecting-IP` dostane od Cloudflare 403; přes tunel `-ip-header ""`. |
| Odkaz do appky | Pages projektu nemůže mít `/.well-known` v kořeni domény: Universal Links / App Links potřebují vlastní doménu (K4). Appka bere `/m/<kód>` i `?party=` přes vestavěné deep linking Flutteru (bez pluginu), Android filtr s hostitelem z Gradle vlastnosti; ruční kroky v `docs/coop-apps.md`. |
| Oznámení | Doručení mimo běh appky chce APNs klíč, FCM a odesílatele na serveru (nové pole protokolu) – mimo S6. Kód za přepínačem `COOP_PUSH` (souhlas, poskytovatel, pozvánka na pozadí). |

**Kouřový test proti nasazenému serveru (2026-12-02):** web (Pages, Playwright) hostí dámu u Karlova náměstí,
klient F (`coop_core` přes dart:io + `TableLink` appky + Dart pravidla, `app/test/coop_table_smoke_test.dart`)
přijme pozvánku a hraje za stranu `ai`: zápas 1, seed 552277858, 62 tahů, END_DONE, otisk stavu **91537340**
v obou klientech (W prohra, F výhra). Appka (macOS, profile, `COOP_SERVER`) se připojila do místnosti Prahy
spolu se třemi coopboty (počty v `/v1/cities`). Snímky webu `wt-fc_cross_w_*.png`; snímky appky nešly
(shell nemá právo nahrávat obrazovku).

**Testy:** `coop_core` 43 (vektory coop v7, scénář `interp_jitter`, klient s falešným socketem); appka
`flutter test` 170+ (nově `coop_test.dart`: adresa, jména, soubor totožnosti, dva `TableLink` se shodným
otiskem, odkazy party); `mg_dama/test/table_test.dart` (místo u stolu v UI).

**Odchylky / zbývá:** propojení zařízení (kód na deset minut) není – chce nové zprávy protokolu a server
(specs/coop.md v8); oznámení jen připravená; zvuk klaksonu je systémové cvaknutí s haptikou (F nemá zvukový
engine); odkaz party se kopíruje do schránky (bez systémového sdílení); skupinová fotka ve F ukládá pohlednici
bez obrázku obrazovky; úvodní karta (firstrun) Spolu ve F není, protože F úvodní kartu nemá.
