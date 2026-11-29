# Spolu – hraní s dalšími lidmi

**version: 1** · P0 kódování zpráv, město dne, sraz, výsledek dua, otisk stavu (`vectors/coop.json`) ·
P1 prokládání poloh cizích aut (scénář v S1) · P2 kroužek, jmenovka, šipky, kolo signálů ·
plán `Prompts/07-METROPOLE_COOP_PLAN.md` (rozhodnutí C1–C13, defaulty K1–K10) · milník M8 ·
parita F-086…F-089

## Účel
Ve městě jezdí další lidé. Hráč je vidí, dá jim signál bez psaní, pozve je na minihru a potká je
na srazu. Bez sítě, s vypnutým Spolu i s nedostupným serverem je hra stejná jako dnes (C1).
Server (`server/coop`, Go) jen přepojuje zprávy a drží malou databázi; pravidla miniher zůstávají
v klientech (C7). Čísla jsou v `content/tuning.yaml` → `coop`, texty v `i18n/` (`coop*`), barvy
v `design/tokens.json` → `color.coop`. Adresa serveru je konfigurace buildu, ne tuning (C12):
build bez adresy má Spolu vypnuté.

## Spojení
- Jeden WebSocket `wss://<server>/v1/ws`, jen binární rámce. Jeden rámec = jedna zpráva
  `ClientMsg` (klient → server) nebo `ServerMsg` (server → klient) ze
  `server/coop/proto/coop.proto`. `metro gen` z něj dělá Go (`server/coop/internal/pb`), Dart
  (`packages/shared_gen/lib/coop_pb.dart`) a TypeScript (`web/src/gen/pb/coop_pb.ts`).
- Klient se připojí až po prvním vykresleném snímku, nikdy dřív. Při výpadku zkouší znovu po
  `reconnect_min_s`, prodleva se zdvojuje do `reconnect_max_s`; hra mezitím jede dál.
- První zpráva je `Hello` do `hello_timeout_s`. `Hello.protocol` = `coop.protocol`. Starší
  protokol dostane `Refused{REFUSE_UPDATE}` a spojení se zavře: klient vypne Spolu do dalšího
  spuštění a ukáže `coopUpdate`. Server odpoví `Welcome` s časem serveru (`server_ms`) a jménem.
- Klient posílá `Ping` každých `ping_s`; bez jakékoli zprávy po `idle_timeout_s` server spojení
  zavře.
- Pomocné koncové body (bez WebSocketu): `GET /v1/cities` (JSON s počty lidí po městech, město
  dne a sraz pro úvodní kartu), `GET /healthz`. `GET /metrics` jen na místní adrese serveru.

## Totožnost a jméno (C3)
- Zařízení si jednou vylosuje `id` (16 bajtů) a `key` (32 bajtů) z kryptografického zdroje a
  uloží je mimo uložení města (W `localStorage` v try/catch, F soubor v dokumentech aplikace).
  Server si pamatuje jen `sha256(key)`. Známé `id` s jiným klíčem dostane `REFUSE_BAD_KEY`.
- Jméno je `Name{adj, noun, num}`: indexy do `i18n` `coopAdj_<i>` a `coopNoun_<i>` a číslo
  `1..name_num_max`. Každý klient ho skládá ve svém jazyce šablonou `coopName`. Česky jsou
  podstatná jména mužského rodu životného a přídavná jména v mužském tvaru, takže sedí bez
  skloňování („Rychlý Jezevec 42“). Počty slov bere server z `metro gen` (`NameAdjectives`,
  `NameNouns`); indexy mimo rozsah znamenají `REFUSE_BAD_HELLO`.
- Nové zařízení si jméno vylosuje samo (rovnoměrně z PRNG, ne P0). Známé `id` si nechává jméno
  ze serveru. `Rename` jde `rename_per_day` za den UTC, jinak `REFUSE_RENAME`.

## Seznamy
Všechno, co zprávy jmenují, je index do seznamu sdílené vrstvy. Pořadí je součást protokolu:

| Pole | Seznam |
|---|---|
| `Join.city`, `Room.city` | `CityId` (metro.yaml `bundle_cities`, pak ostatní podle id) |
| `Pose.minigame` | `content/minigames/catalog.yaml` v pořadí souboru |
| `Look.car` | `CarId` (podle id) |
| `Thing{THING_SPOT}` | `content/cities/<město>/spots.yaml` v pořadí souboru |
| `Thing{THING_LANDMARK}` | `landmarks.yaml` v pořadí souboru |
| `Thing{THING_DISTRICT}` | `districts.yaml` v pořadí souboru |
| `SignalKind` | výčet v `coop.proto`, texty `coopSig_<druh>` |

Server je čte z `server/coop/internal/shared` (generuje `metro gen`, balíčky měst nepotřebuje).
Přidat položku na konec seznamu je zpětně slučitelné; změnit pořadí znamená vyšší `coop.protocol`.

## Žádný text od hráče (C4)
V `coop.proto` není žádné pole `string`, žádná mapa ani `Any`. Pole `bytes` jsou jen id a klíče
pevné délky (`Hello.id` 16, `Hello.key` 32, `Join.party` 6, `Block.id` 16, `PeerJoin.id` 16,
`PartyCode.code` 6); server jiné délky zahodí. Hlídá test `server/coop/internal/schema`.

## Místnosti
- Město → instance s nejvýš `room_max` lidmi. `Join{city, party}` dá hráče do instance, kde už
  je někdo z jeho party a je místo; jinak do nejplnější instance s místem; jinak do nové.
- Server odpoví `Room` (instance, vlastní `slot`, seznam `PeerJoin` přítomných) a ostatním pošle
  `PeerJoin`. Odchod nebo výpadek = `PeerLeave`. `slot` je číslo 1.. v instanci, znovu použitelné.
- Barva kroužku (`PeerJoin.color`, 0–7, `color.coop.rings`) je nejméně použitá barva v instanci
  v okamžiku vstupu, při shodě nejnižší. Člen party má kroužek `color.coop.party`.
- Parta: `PartyNew` → `PartyCode` (6 náhodných bajtů). Odkaz pozvánky nese kód v base32 bez
  doplňků (RFC 4648, velká písmena, 10 znaků); kdo ho otevře, posílá ho v `Join.party`. Parta je
  trvalá (SQLite), členství vznikne prvním `Join` s kódem.
- `Block{id, on}`: server přestane těm dvěma posílat polohy, signály a tečky navzájem.

## Poloha
- `Pose` posílá klient `send_hz`× za sekundu, když se auto hýbe, jinak `idle_send_hz`×.
  Souřadnice v decimetrech místní projekce města (jako citypack), `heading` 0–1023 na celou
  otáčku (0 = sever, po směru hodin), `speed_cms` cm/s, `layer` vrstva silnice, `flags`
  (`POSE_FLAG_*`: skok, klakson, světla, brzda), `status` (jede, stojí, telefon podle
  `specs/pause.md`, minihra s `minigame`), `seq` +1 za polohu, `t_ms` hodiny klienta v ms mod 65536
  (příjemce je rozbalí podle rozdílu). Malé rozsahy drží polohu v ~25 bajtech (rozpočet dat).
  Server zahodí `heading` nad 1023 a `t_ms` nad 65535. V `Poses` server `seq` nevyplňuje
  (pořadí už zkontroloval, příjemce řadí podle `t_ms`).
- Server zahodí polohu mimo obdélník oblasti města zvětšený o `bounds_margin_m`, polohu, ze
  které by vyšla rychlost nad `max_speed_mps` (proti předchozí poloze a času serveru; skok po
  pauze delší než 2 s se toleruje), a starší `seq` (porovnání s přetečením).
- Rozesílání každých `1/send_hz` s: příjemce dostane `Poses` s polohami lidí do `aoi_m`, kteří
  se od minula změnili; nejbližších `aoi_full` v každém kroku, další z okruhu jen `far_hz`×
  za sekundu. Každých `map_every_s` dostanou všichni v instanci `Dots` (všichni ostatní, jen
  x, y) pro mapu v telefonu.
- Rozpočet dat hráče (plán kap. 9): nejvýš 8 MB za hodinu oběma směry. Měří `coopbots` a
  kouřový test.

## Vykreslení cizího auta (P1, scénář v S1)
Čistá funkce: fronta posledních poloh podle `t_ms` odesílatele, kreslí se v čase
`teď − interp_ms`, lineárně mezi dvěma sousedními polohami (směr nejkratší cestou). Mezera do
`extrapolate_ms` se dopočítá ze směru a rychlosti, delší auto zprůhlední, po `fade_after_ms`
zmizí až do další polohy. Skok přes `jump_m` nejvýš jednou za minutu při 150 ms kolísání a 5 %
ztrát (rozpočet). Cizí auta jsou duchové: s hráčem se nesrážejí (C5); provoz a chodci je berou
jako překážku (změna `specs/traffic.md` a `specs/pedestrians.md` ve vlastní verzi v S1).

## Signály
`Signal{kind, to, thing}`: `to` = slot příjemce, 0 = všichni do `aoi_m`. Server pustí jeden
signál za `signal_min_ms` od odesílatele, ostatní zahodí. Příjemce dostane `SignalIn{from}` a
text `coopSig_<druh>` ve svém jazyce; věc (`thing`) dosadí jménem ze svých dat.

| Druh | Věc |
|---|---|
| `HELLO` `THANKS` `SORRY` `NICE` `FOLLOW_ME` `WAIT` `COMING` `MUST_GO` | žádná |
| `INVITE_GAME` | `THING_SPOT` s minihrou |
| `INVITE_RACE`, `INVITE_MEET` | `THING_LANDMARK` |
| `INVITE_PHOTO` | `THING_SPOT` druhu `photo` |
| `INVITE_CONVOY` | `THING_DISTRICT` |
| `ACCEPT`, `DECLINE` (odpověď na pozvánku, `to` = kdo zval) | žádná |
| `GOOD_GAME` `REMATCH` `ONE_MORE` | žádná |

Pozvánka s jinou věcí nebo indexem mimo seznam se zahodí.

## Meze serveru
Zpráva nad `max_msg_bytes` nebo nečitelná se zahodí; víc než `max_msgs_per_s` zpráv za sekundu
(kbelík žetonů téže velikosti) se zahodí a opakované překročení zavře spojení s `REFUSE_RATE`.
Víc než `max_conns_per_ip` spojení z jedné adresy dostane `REFUSE_FULL`. IP adresa se do
databáze neukládá.

## Data na serveru
V paměti: místnosti a poslední polohy (neukládají se nikdy). V SQLite: hráči (id, `sha256(key)`,
jméno, vzhled, naposledy viděn, přejmenování), party a členové, kontakty (S2), rekordy a výzvy
(S3), cedulky (S3), stopy (S3). Lhůty: stopy `keep_trace_h`, cedulky `keep_note_days`, výzvy
`keep_challenge_days`, profil `keep_profile_days` od posledního spojení. Server maže prošlé
záznamy sám (hodiny se v testech podstrkují).

## P0: město dne, sraz, výsledek dua, otisk stavu
Všechno jen celá čísla. `t` = unixové sekundy UTC (čas serveru z `Welcome`/`Pong`, jinak
místní). PRNG je `specs/prng.md`, `fnv1a32` = 32bitové FNV-1a nad bajty UTF-8 (posun 2166136261,
prvočíslo 16777619).

**Město dne:** `day = floor(t / 86400)`, město = `cities[day mod n]` v pořadí `CityId`.

**Sraz** (každou hodinu, `meet_min` minut u jedné památky): kandidáti = památky s `hero: true`
v pořadí `landmarks.yaml` (počet `n`).
```
h = floor(t / 3600), m = floor((t − 3600·h) / 60)
shuffled(b) = Prng((b mod 2^32) XOR fnv1a32(cityId)).shuffle([0, 1, …, n−1])
order(b)    = shuffled(b); když n ≥ 3 a order(b)[0] = shuffled(b−1)[n−1], prohoď první dva
pick(H)     = order(floor(H / n))[H mod n]
m < meet_min                → phase "on",   hodina H = h
m ≥ 60 − meet_notice_min    → phase "soon", H = h + 1
jinak                       → phase "off",  H = h + 1
stav: {phase, hour: H, landmark: kandidáti[pick(H)], startS: 3600·H}
```
Každá památka přijde jednou za `n` hodin a dvě hodiny po sobě nejsou u stejné památky.

**Výsledek dua na stejném zadání** (oba hrají vlastní partii se stejným `seed` a obtížností):
`Score{stars, score, ms, aborted}` z `MinigameResult`.
- Proti sobě: přerušená partie prohrává s dohranou, dvě přerušené = remíza. Jinak víc hvězd,
  pak vyšší `score`, pak kratší `ms`; vše stejné = remíza. Stav `{winner: "a" | "b" | "draw"}`.
- V týmu: hvězdy se sčítají (přerušená = 0), bonus dostanou oba, když součet ≥
  `duo_team_goal_stars` a nikdo nepřerušil. Stav `{stars, bonus}`.

**Otisk stavu** (u jednoho stolu, S4): `fp = fnv1a32(canonical(stav))`. `canonical` je JSON bez
mezer, klíče objektů seřazené podle bajtů, jen celá čísla, `true`/`false`/`null`, řetězce
s únikem jako `JSON.stringify` (`\"`, `\\`, `\b`, `\f`, `\n`, `\r`, `\t`, ostatní řídicí znaky
`\u00xx` malými písmeny, zbytek UTF-8 beze změny). Je to tentýž tvar, kterým vektory porovnávají
stavy miniher.

**Kódování zpráv:** binární protobuf podle `coop.proto`, pole v pořadí čísel, výchozí hodnoty
se nepíší (tak to dělají Go, protobuf-es i Dart). Vektor dává zprávu v JSON podle proto3
(`uint64` jako řetězec, `bytes` base64, výčty jménem) a čekané bajty v hex; klient ověří obojí
směry: JSON → bajty a bajty → zpráva → stejné bajty.

## Vektory
`vectors/coop.json`: každý krok je dotaz. `action` = `{by: "player", op, …vstup}`, `state` =
odpověď. `op`: `encode` (`dir: "client" | "server"`, `msg`) → `{hex}`; `cityOfDay` (`t`) →
`{day, city}`; `meet` (`t`, config `city`, `landmarks`, `meetMin`, `noticeMin`) →
`{phase, hour, landmark, startS}`; `versus` (`a`, `b`) → `{winner}`; `team` (`a`, `b`, config
`teamGoal`) → `{stars, bonus}`; `fingerprint` (`state`) → `{canonical, fp}`. `result` je `null`.
V S0 nahrává referenční implementace `server/coop` (`go run ./cmd/coopvectors`, test hlídá, že je
soubor aktuální); W je přehraje v S1, F v S6.

## Mimo verzi 1
Zprávy u jednoho stolu (tahy, otisk, kontumace), rekordy, výzvy, cedulky, stopy, sraz s fotkou,
propojení zařízení a oznámení přijdou s fázemi S3–S6 jako nová pole a zprávy (zpětně
slučitelné) a vyšší `version` této specifikace.

## Hraniční případy
- Server nedostupný, Spolu vypnuté, `?solo`: žádné spojení, žádná chyba v konzoli, hra stejná.
- Starší klient: `REFUSE_UPDATE`, Spolu vypnuté, hra jede.
- Plná instance: další instance téhož města; parta drží pohromadě, dokud je místo.
- Hodiny klienta mimo: město dne a sraz počítá klient z času serveru, jakmile ho zná.
- Seznam srazu s jednou památkou: pořád stejná (`n = 1`); se dvěma se střídají bez pravidla
  o opakování na hraně bloku.
