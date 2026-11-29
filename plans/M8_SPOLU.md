# M8 – Spolu (pod-plán)

Plán: `Prompts/07-METROPOLE_COOP_PLAN.md` (C1–C13, defaulty K1–K10). Spec: `specs/coop.md` v1.
Server: `server/coop`, návod `docs/coop.md`. Parita F-086–F-089 (W i F `todo`, C11: F až v S6).
Postup v každé fázi: sdílená vrstva → W → parita, jako u M5. **Nic není nasazené**; server a
zásady soukromí až na Ol1nův pokyn (C13).

| Fáze | Obsah | Stav |
|---|---|---|
| S0 | spec, schéma, tuning, barvy, texty, slova, server, coopbots, deploy, měření | hotovo (níže) |
| S1 | vidím lidi (W), brána K1 se dvěma telefony | todo, po bráně L |
| S2 | signály a parta (W) | todo, po K1 |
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

## Rizika a co zbývá
- Rozpočet dat je těsný jen v plné místnosti na jednom místě; ověřit v kouřovém testu S1 se
  skutečným TLS (odhad +1,4 MB/h za TLS záznamy při ~17 zprávách za sekundu).
- `/v1/cities` je veřejné a bez spojení; počty lidí po městech nejsou osobní údaj.
- Zprávy S3–S5 (stůl, rekordy, cedulky, stopy, fotka na srazu) přijdou jako nová pole a vyšší
  verze specifikace; tabulky v SQLite jsou připravené.
- Před nasazením: zásady soukromí, obrazovka O hře (C13), `docs/release.md` pro story (S6).
