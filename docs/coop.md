# Spolu – server `server/coop`

Plán `Prompts/07-METROPOLE_COOP_PLAN.md`, specifikace `specs/coop.md`, pod-plán a měření
`plans/M8_SPOLU.md`. Server je přepojovač zpráv s malou databází (C7, C8): jeden program v Go,
SQLite, docker compose. Dá se pustit kdekoli, i ve forku. Od S1 běží na domácím stroji Ol1na za
Cloudflare Tunnelem (K2) a web na GitHub Pages ho má zapnutý proměnnou `VITE_COOP_SERVER`; každé
nasazení jde až na Ol1nův pokyn a zásady ochrany soukromí se mění dřív než server (C13).

**Protokol 2 (S2, `specs/coop.md` v4):** kontakty se vzájemným souhlasem (`Contact`,
`ContactsGet`, `ContactOffer`, `Contacts`), opuštění party (`PartyLeave`), čtvrť pro kontakty
(`Where`) a `Room.party`. Server odmítá protokol 1 (`REFUSE_UPDATE`), takže server a web se
nasazují v jednom okně: nejdřív sloučit web (Pages nasadí nový klient), hned potom server.

**Protokol 3 (S3, `specs/coop.md` v5):** rekordy a výzvy (`Result`, `BoardGet` → `Board`), cedulky
s díky (`NotePut`, `NotesGet`, `NoteThank`, `NoteDel` → `Notes`, `Thanks`), stopy (`TracePart`,
`TracesGet`, `TraceClear` → `Traces`). Server bere i protokol 2 (`coop.protocol_min`), zprávy S3 jsou
nepovinné: server se nasazuje první a stará karta webu hraje dál, pak se sloučí web. Schéma SQLite
jen přibylo (`note_thanks`, `counters`, indexy), test otevírá databázi S2 a data zůstávají.

**Protokol 4 (S4, `specs/coop.md` v6):** společné minihry. Zápas (`MatchNew` → `Match`, `MatchReady`
→ `MatchPeer`/`MatchGo`, `MatchProgress`, `MatchDone`, `MatchLeave` → `MatchEnd`) a tahy u jednoho stolu
(`Move` → `MoveIn`, `MoveAck`; server porovná otisky stavu, hlídá hodiny tahu a při odpojení čeká
`table_away_s`, pak kontumace). Zápasy jsou jen v paměti (`internal/hub/s4.go`), databáze se nemění.
Server bere protokoly 2–4 (`coop.protocol_min` 2), zápas otevře jen dvěma klientům protokolu 4:
server se nasazuje první, web po něm.

**Protokol 5 (S5, `specs/coop.md` v7):** srazy. Skupinová fotka (`MeetShot` → `MeetShotGo` všem kolem
památky srazu se společným časem; server nic neukládá, fotky zůstávají v zařízení) a cíl party na týden
(server sčítá kilometry členů party v konvoji za UTC týden a posílá `PartyWeek`; `internal/hub/s5.go`).
Schéma SQLite jen přibylo (`party_weeks`: kód party, týden, decimetry, začátek týdne; bez id hráče, smaže se
po `keep_party_week_days`), test otevírá databázi S4 a data zůstávají. Server bere protokoly 2–5
(`coop.protocol_min` 2), zprávy S5 posílá jen klientům protokolu 5: server se nasazuje první, web po něm.

**Protokol 6 (M28-R4, `specs/coop.md` v8):** závody Spolu. Jeden závod na místnost jen v paměti
(`internal/hub/race.go` nad P0 modulem `internal/race` bez trati): `RaceNew` → `RaceOpen` (nebo
`RaceRefuse{RACE_REFUSE_BUSY}`), `RaceJoin` (`RACE_REFUSE_FULL`, `RACE_REFUSE_PACK`, `RACE_REFUSE_CLOSED`),
`RaceReady`, `RaceCp`, `RaceLeave`, `RaceDmg`, `RaceHit` → `RaceField`, `RaceState`, `RaceHit`, `RaceEnd`;
závodníci si posílají polohy plnou četností. Schéma SQLite jen přibylo (`race_records`: rekord trati dne
a celkově, `Board.races`), test otevírá starou databázi a data zůstávají. Server bere protokoly 2–6
(`coop.protocol_min` 2), zprávy závodů posílá jen klientům protokolu 6: server se nasazuje první, web po
něm (starší web závody Spolu nevidí, závodníky vidí jako obyčejná auta).

## Co v něm je

| Cesta | Co |
|---|---|
| `server/coop/proto/coop.proto` | zprávy (zdroj pro `metro gen`: Go, Dart, TS) |
| `internal/pb`, `internal/shared` | generuje `metro gen`, needitovat (tuning `coop`, města, seznamy, počty slov) |
| `internal/rules` | P0: PRNG, FNV-1a, město dne, sraz, výsledek dua, otisk stavu, tah jako čísla, výsledek u stolu |
| `internal/vectors`, `cmd/coopvectors` | `vectors/coop.json` a jeho přehrání |
| `internal/schema` | test C4 (žádné textové pole) a délky polí `bytes` |
| `internal/hub` | místnosti, polohy do okruhu, signály, parta, meze, zápasy a stůl (S4), fotka na srazu a týden party (S5); bez sítě a bez hodin |
| `internal/store` | SQLite (`modernc.org/sqlite`, bez cgo), lhůty a mazání; schéma jen dopředu (`CREATE TABLE IF NOT EXISTS`) |
| `internal/web` | HTTP a WebSocket (`github.com/coder/websocket`), `/metrics` |
| `internal/clock` | jediné místo se skutečnými hodinami; testy mají `Fake` |
| `internal/bots`, `cmd/coopbots` | testovací hráči a měření kapacity; `-s3` nechá rekord, cedulku a stopu, `-at x,y` krouží kolem bodu, `-park` stojí kolem památky srazu, `-shot` pořídí skupinovou fotku, `-party <kód>` jezdí v konvoji party (`-speed`), `-race` jede závod (bot 0 vypíše, ostatní se přihlásí, `-laps`) |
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
5. Před prvním zveřejněním: zásady ochrany soukromí `web/public/privacy.html` (obě řeči) a
   obrazovka O hře (C13) – připravené v samostatném PR, sloučit až s nasazením.

Přestěhování na VPS je změna jedné adresy: stejný `compose.yaml`, port za reverzní proxy s TLS.

### Domácí server s Ubuntu (K2, stroj doma) – návod pro Ol1na

Nic z toho není v repu nastavené ani spuštěné; adresy, tunel a token zůstávají jen v `.env` na
stroji a v účtu Cloudflare.

**Na stroji (Ubuntu 24.04 nebo novější):**
1. Docker Engine a plugin compose z oficiálního repozitáře Dockeru (`docker-ce`,
   `docker-compose-plugin`), uživatel ve skupině `docker`; `docker compose version` musí projít.
2. `git clone https://github.com/lioilsources/GTT.git` (nebo `git pull` v existující kopii),
   `cd GTT/server/coop/deploy && cp .env.example .env`.
3. V `.env`: `COOP_ORIGINS=lioilsources.github.io` (hostitel stránky hry, bez cesty; případně
   další oddělené čárkou), `COOP_IP_HEADER=CF-Connecting-IP`, `COOP_PORT=8080`, `COOP_LOG=info`.
   `CLOUDFLARE_TUNNEL_TOKEN` vyplnit v kroku 5.
4. Zkouška bez tunelu: `docker compose up -d --build`, pak `curl -s 127.0.0.1:8080/healthz` (`ok`)
   a `curl -s 127.0.0.1:8080/v1/cities`. Port je jen na `127.0.0.1`, zvenku není vidět.
5. S tunelem: token z účtu Cloudflare (níže) do `.env`, pak
   `docker compose --profile tunnel up -d --build`; `docker compose logs -f cloudflared` má hlásit
   registrované spojení. Kontejnery se po restartu stroje zvednou samy (`restart: unless-stopped`,
   služba `docker` musí být `systemctl enable`).
6. Aktualizace: `git pull && docker compose --profile tunnel up -d --build`. Záloha: svazek
   `metropole-coop_coop-data` (SQLite `coop.db`), např. `docker run --rm -v
   metropole-coop_coop-data:/d -v $PWD:/b alpine cp /d/coop.db /b/`.
7. Zdraví a zátěž: `docker compose ps` (healthcheck), `docker stats` (rozpočet 150 MB, půl jádra
   při 200 lidech). `/metrics` je jen uvnitř kontejneru na `127.0.0.1:9090`.

**Ruční kroky v účtu Cloudflare (Zero Trust → Networks → Tunnels):**
- [ ] Doména `olin.now` je v Cloudflare (DNS u Cloudflare), jinak tunel nemá kam ukázat.
- [ ] Vytvořit tunel typu *Cloudflared* (jméno např. `metropole-coop`), zvolit prostředí *Docker*
      a z nabídnutého příkazu zkopírovat jen token do `.env` (`CLOUDFLARE_TUNNEL_TOKEN`).
- [ ] *Public hostname*: poddoména (default K4, např. `coop.olin.now`, rozhodne Ol1n), cesta
      prázdná, služba `HTTP` → `coop:8080` (jméno služby v compose, ne localhost).
- [ ] Ověřit zvenku: `curl https://<poddoména>/healthz` → `ok`, `/v1/cities` → JSON.
      WebSockety Cloudflare propouští na všech plánech, nic se nezapíná.
- [ ] (Volitelně) *Security → WAF → Rate limiting* na `/v1/ws` a `/v1/cities` jako druhá mez
      vedle mezí serveru; `/metrics` ven nevede (není v tunelu).
- [ ] Žádný *Access* (přihlášení) před tunelem: hra se připojuje bez účtu.

**Zapnutí Spolu ve webu (až po zveřejnění zásad, C13):**
- [ ] Sloučit PR se zásadami ochrany soukromí a obrazovkou O hře (je připravený, nesloučený).
- [ ] V GitHubu (Settings → Secrets and variables → Actions → *Variables*) přidat proměnnou
      repozitáře `VITE_COOP_SERVER=https://<poddoména>`; `web.yml` ji předává `npm run build`.
      Bez proměnné je build bez Spolu (dnešní stav). Další push do `main` nasadí web se Spolu.
- [ ] Brána K1: dva telefony podle `plans/verify.yaml` M8-S1.

**Místní zkouška se dvěma okny** (bez Cloudflare):
```
COOP_ADDR=127.0.0.1:18090 COOP_DB=run/coop.db COOP_ORIGINS='localhost:*' run/bin/coop &
(cd web && VITE_COOP_SERVER=http://127.0.0.1:18090 npm run build && npx vite preview --port 4317 &)
(cd web && npm run smoke:coop -- --url http://localhost:4317/ --shots /tmp)          # dva prohlížeče
(cd web && npm run smoke:coop -- --url http://localhost:4317/ --down)                # server vypnutý
```

## Co server zpracuje a jak dlouho

Anonymní `id`, `sha256` tajného klíče (klíč sám ne), indexy jména, vzhled auta, polohu auta ve
hře a čtvrť (jen v paměti, neukládají se; poloha a čtvrť jdou jen ostatním v místnosti, čtvrť
a poslední poloha jen vzájemným kontaktům), signály (čísla šablon, neukládají se), party a jejich
členy, kontakty a čekající souhlasy (S2; souhlas se sám smaže po `keep_challenge_days`),
od S3 výsledky miniher se jménem (rekord spotu za den a výzvy týden, rekord místa do smazání
profilu), cedulky a díky za ně (týden) a stopy (posledních `trace_s` jízdy, 72 h od posledního
vzorku; vypínač v Nastavení je smaže hned), od S4 zápasy společných her (seed, výsledky, tahy
u stolu) jen v paměti po dobu zápasu, nic z nich se neukládá; od S5 povel ke skupinové fotce na srazu
(jen přepojí, fotky zůstávají v zařízení) a kilometry party v konvoji za týden (`party_weeks`: kód party,
týden, součet; bez id hráče, dva týdny); od protokolu 6 závody jen v paměti po dobu závodu (pole, rošt,
kontroly, poškození) a do databáze jen rekordy tratí (`race_records`: nejlepší čas dne a celkově se
jménem; rekord dne týden, celkový do smazání profilu). Blokování server neukládá (drží ho klient a posílá po
připojení). IP adresu vidí Cloudflare a server (počítá spojení z jedné adresy), do databáze
se neukládá. Lhůty z `content/tuning.yaml` → `coop.keep_*`: stopy 72 h, cedulky a výzvy týden,
profil rok od posledního spojení; dotazy berou jen živé řádky a server prošlé maže sám každou
hodinu (test s podstrčenými hodinami: `internal/hub` `TestAloneSeesBotDataThenItExpires`).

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

S3: `coopbots -n 2 -d 50s -city 0 -s3 -at <x>,<y>` nechá u bodu města (metry) dva rekordy, dvě
cedulky a dvě stopy (stopa se ukládá od `trace_min_s` jízdy). Proti ostrému serveru jen krátce
a málo; data se nemažou ručně, zmizí po lhůtách (stopy 72 h, cedulky a výzvy týden).

S5: `coopbots -n 3 -d 90s -city 1 -park -shot -at <x>,<y>` postaví tři boty kolem památky srazu nejblíž
bodu a bot 0 pořídí skupinovou fotku; `-party <kód z odkazu>` dá boty do party a pošle je v konvoji
(roste týden party). Proti ostrému serveru jen krátce a málo: party a jejich týden zůstávají (týden
zmizí po dvou týdnech, členství s profilem bota za rok).

Závody (v8): `coopbots -n 8 -d 330s -ramp 2s -city 0 -race` – bot 0 vypíše závod na trati 0 města, ostatní
se přihlásí z `RaceOpen`, stojí na roštu a od `T0` jedou kruh dlouhý jako kolo (bez balíčků) a posílají
kontroly; výstup má navíc `raceField`, `raceEnds`, `raceSameOrder`, `raceOrder`. Měření v
`plans/M28_ZAVODY.md`. Jen proti vlastnímu serveru (rekordy tratí by zůstaly).

## Appky

Klient F (S6): adresa serveru, odkazy pozvánek do appky, oznámení a dotazníky storů v `docs/coop-apps.md`.
