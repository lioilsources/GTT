# Spolu – server `server/coop`

Plán `Prompts/07-METROPOLE_COOP_PLAN.md`, specifikace `specs/coop.md`, pod-plán a měření
`plans/M8_SPOLU.md`. Server je přepojovač zpráv s malou databází (C7, C8): jeden program v Go,
SQLite, docker compose. Dá se pustit kdekoli, i ve forku. **Nic z toho zatím neběží veřejně**:
server se nasazuje a zásady ochrany soukromí se mění až na Ol1nův pokyn (C13).

## Co v něm je

| Cesta | Co |
|---|---|
| `server/coop/proto/coop.proto` | zprávy (zdroj pro `metro gen`: Go, Dart, TS) |
| `internal/pb`, `internal/shared` | generuje `metro gen`, needitovat (tuning `coop`, města, seznamy, počty slov) |
| `internal/rules` | P0: PRNG, FNV-1a, město dne, sraz, výsledek dua, otisk stavu |
| `internal/vectors`, `cmd/coopvectors` | `vectors/coop.json` a jeho přehrání |
| `internal/schema` | test C4 (žádné textové pole) a délky polí `bytes` |
| `internal/hub` | místnosti, polohy do okruhu, signály, parta, meze; bez sítě a bez hodin |
| `internal/store` | SQLite (`modernc.org/sqlite`, bez cgo), lhůty a mazání |
| `internal/web` | HTTP a WebSocket (`github.com/coder/websocket`), `/metrics` |
| `internal/clock` | jediné místo se skutečnými hodinami; testy mají `Fake` |
| `internal/bots`, `cmd/coopbots` | testovací hráči a měření kapacity |
| `cmd/coop` | server |
| `Dockerfile`, `deploy/` | obraz (distroless, static) a `compose.yaml`, `.env.example` |

Knihovna WebSocketu: `github.com/coder/websocket` (dřív `nhooyr.io/websocket`, udržuje Coder,
čistě Go bez závislostí, v1.8.15 z 2026-06). `gorilla/websocket` má poslední vydání 2024-06.

## Build a testy

```
(cd server/coop && go vet ./... && CGO_ENABLED=0 go test ./...)
(cd server/coop && CGO_ENABLED=0 go build -o ../../run/bin/coop ./cmd/coop)
(cd server/coop && CGO_ENABLED=0 go build -o ../../run/bin/coopbots ./cmd/coopbots)
(cd server/coop && go run ./cmd/coopvectors)   # po změně pravidel nebo případů vektorů
run/bin/metro gen                               # po změně coop.proto, tuning coop, měst, i18n
```

Testy nepoužívají síť ani `time.Now`: hub dostává rámce a čas od testu, HTTP obsluhy běží na
`httptest.ResponseRecorder`, boti s hubem v jednom procesu. CI: job `coop-server` v
`.github/workflows/shared.yml`; `metro progress --tests` počítá i tyto testy.

## Místní běh

```
COOP_ADDR=127.0.0.1:8080 COOP_DB=run/coop.db run/bin/coop
curl -s 127.0.0.1:8080/healthz          # ok
curl -s 127.0.0.1:8080/v1/cities        # počty po městech, město dne, srazy
curl -s 127.0.0.1:9090/metrics          # jen místně
```

Proměnné prostředí (nic z toho do repa): `COOP_ADDR` (veřejný port, výchozí `:8080`),
`COOP_METRICS_ADDR` (výchozí `127.0.0.1:9090`, prázdné = vypnuto), `COOP_DB` (soubor SQLite),
`COOP_IP_HEADER` (hlavička s adresou klienta od proxy, např. `CF-Connecting-IP`; věří se jí jen
od spojení z loopbacku nebo privátní sítě), `COOP_ORIGINS` (povolené hostitele stránky hry pro
WebSocket, čárkami), `COOP_LOG`. `coop -healthz` je kontrola zdraví pro kontejner.

## Nasazení (až na pokyn)

Default K2: domácí server za Cloudflare Tunnelem, VPS až při potížích s linkou nebo nad 200 lidí.

1. `cd server/coop/deploy && cp .env.example .env` a vyplnit `.env` (zůstává mimo git).
2. `docker compose up -d --build` pustí jen server na `127.0.0.1:${COOP_PORT}`.
3. S tunelem: v Cloudflare Zero Trust vytvořit tunel, jeho token dát do `.env`
   (`CLOUDFLARE_TUNNEL_TOKEN`), veřejný hostname tunelu nasměrovat na `http://coop:8080` a
   spustit `docker compose --profile tunnel up -d --build`. WebSockety Cloudflare propouští na
   všech plánech.
4. Adresa serveru jde do buildu klientů jako konfigurace (C12), ne do `tuning.yaml`.
5. Před prvním zveřejněním: přepsat `web/public/privacy.html` (obě řeči) podle toho, co server
   opravdu zpracovává (níže), a obrazovku O hře (C13).

Přestěhování na VPS je změna jedné adresy: stejný `compose.yaml`, port za reverzní proxy s TLS.

## Co server zpracuje a jak dlouho

Anonymní `id`, `sha256` tajného klíče (klíč sám ne), indexy jména, vzhled auta, polohu auta ve
hře (jen v paměti, neukládá se), signály (čísla šablon), party, později kontakty, rekordy, výzvy,
cedulky a stopy. IP adresu vidí Cloudflare a server (počítá spojení z jedné adresy), do databáze
se neukládá. Lhůty z `content/tuning.yaml` → `coop.keep_*`: stopy 72 h, cedulky a výzvy týden,
profil rok od posledního spojení; maže server sám každou hodinu.

## Měření (`coopbots`)

```
COOP_ADDR=127.0.0.1:18080 COOP_IP_HEADER=CF-Connecting-IP COOP_DB=run/m.db run/bin/coop &
run/bin/coopbots -url ws://127.0.0.1:18080/v1/ws -n 200 -d 10m -ramp 20s -cluster 0.5
```

Každý bot má vymyšlenou adresu v `CF-Connecting-IP` (jinak by 200 spojení z jedné adresy
narazilo na `max_conns_per_ip`). Polovina botů krouží kolem památky srazu, zbytek jezdí mezi
spoty; každý pošle signál za 20–60 s. Výstup je JSON (spojení, zprávy a bajty oběma směry,
MB za hodinu na bota včetně hlaviček WebSocketu, bez TLS). Paměť a CPU serveru se čtou z `ps`.
Čísla jsou v `plans/M8_SPOLU.md`. Boty pouštěj jen proti vlastnímu serveru.
