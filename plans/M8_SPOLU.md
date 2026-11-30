# M8 – Spolu (pod-plán)

Plán: `Prompts/07-METROPOLE_COOP_PLAN.md` (C1–C13, defaulty K1–K10). Spec: `specs/coop.md` v4.
Server: `server/coop`, návod `docs/coop.md`. Parita F-086–F-091 (W `done` za S0–S2, F `todo`, C11: F až v S6).
Postup v každé fázi: sdílená vrstva → W → parita, jako u M5. Server běží na JODA za Cloudflare
Tunnelem (`docs/coop.md`), web na Pages se Spolu; nasazuje se jen na Ol1nův pokyn, zásady soukromí dřív (C13).

| Fáze | Obsah | Stav |
|---|---|---|
| S0 | spec, schéma, tuning, barvy, texty, slova, server, coopbots, deploy, měření | hotovo (níže) |
| S1 | vidím lidi (W), brána K1 se dvěma telefony | W hotovo (níže); čeká na nasazení serveru a bránu K1 |
| S2 | signály a parta (W) | W hotovo, nasazeno (níže); K1 přeskočena (Ol1n 2026-11-30) |
| S3 | město žije i o samotě (W) | todo |
| S4 | společné minihry (W), kontrakt v2 | todo |
| S5 | srazy (W) | todo |
| S6 | appky (F), odkaz do appky, propojení zařízení, oznámení | todo |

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

## Rizika a co zbývá
- Rozpočet dat je těsný jen v plné místnosti na jednom místě; ověřit v kouřovém testu S1 se
  skutečným TLS (odhad +1,4 MB/h za TLS záznamy při ~17 zprávách za sekundu).
- `/v1/cities` je veřejné a bez spojení; počty lidí po městech nejsou osobní údaj.
- Zprávy S3–S5 (stůl, rekordy, cedulky, stopy, fotka na srazu) přijdou jako nová pole a vyšší
  verze specifikace; tabulky v SQLite jsou připravené.
- Před nasazením: zásady soukromí a obrazovka O hře jsou v draft PR #352 (C13); `docs/release.md`
  pro story (S6). „Smazat moje údaje“ v Nastavení zatím není (zásady uvádějí e-mail).
- Tramvaje cizí auta neberou.
- F klient: parita F-086…F-091 a F-025 (economy v2) `todo` do S6 (C11).
- Ověřit S2 na dvou telefonech (`plans/verify.yaml` M8-S2); obě auta v kouřovém testu se schématem A samy
  jedou, proto test staví B vedle A teleportem a čeká, až ho server po 2 s tolerance skoku přijme.
