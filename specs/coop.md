# Spolu – hraní s dalšími lidmi

**version: 9** · P0 kódování zpráv, rozbalení hodin odesílatele, město dne, sraz, výsledek dua,
otisk stavu, kód party, odznaky Lidí, pořadí rekordů, vzorky stopy, tah jako čísla, výsledek u stolu (`vectors/coop.json`) · P1 prokládání poloh cizích aut
(`scenarios/coop/`) · P2 duch, kroužek, jmenovka, šipky, tečky na mapě, kolo signálů, pozvánky,
parta, kontakty, plácnutí, konvoj, stránka Lidé, výzvy ve feedu, cedulky, stopy · plán `Prompts/07-METROPOLE_COOP_PLAN.md`
(rozhodnutí C1–C13, defaulty K1–K10) · milník M8 · parita F-086…F-091 · v2 (S1): klient W
(kapitola „Klient“), op `unwrap`; v3: meze dopočtu podle četnosti poloh peera (vzdálení
peeři po `far_hz`); v4 (S2): protokol 2 (kontakty, opuštění party, čtvrť pro kontakty,
`Room.party`), kapitola „Signály, parta a kontakty (S2)“, odměny přes `specs/economy.md` v2,
ops `partyCode` a `badges`; zprávy v1 se kódují beze změny; v5 (S3): protokol 3 (rekordy a výzvy,
cedulky s díky, stopy), `coop.protocol_min` 2 (server bere i protokol 2), kapitola „Město žije
i o samotě (S3)“, dík za cedulku přes `specs/economy.md` v3, ops `beats` a `trace`; v6 (S4): protokol 4
(společné hry: stejné zadání, u jednoho stolu, sprint a konvoj ve dvou), `coop.protocol_min` dál 2,
kapitola „Společné minihry (S4)“, kontrakt miniher v2 (`specs/minigames/README.md`, místo u stolu),
odměny přes `specs/economy.md` v4, ops `move`, `unmove` a `table`, `Signal.mode`; v7 (S5): protokol 5
(skupinová fotka na srazu `MeetShot` → `MeetShotGo`, cíl party na týden `PartyWeek`), `coop.protocol_min`
dál 2, kapitola „Srazy (S5)“ (skupinová fotka jako Foťák, `specs/photo.md` v1 se nemění), odměna přes `specs/economy.md` v5, op `week`,
úvodní karta `specs/firstrun.md` v3, Cesty `specs/cities.md` v4; v8 (M28-R4): protokol 6 (závody Spolu:
`RaceNew` … `RaceEnd`, rekordy tratí v `Board.races`), `coop.protocol_min` dál 2, kapitola „Závody (v8)“,
pravidla P0 `specs/race.md` v1 (modul `race`) beze změny, klient `specs/raceworld.md` (hostitel Spolu);
v9 (M28-R5): pozvánka `INVITE_RACE` nese trať (`THING_RACE`, odstavec „Pozvánka na závod“), protokol dál 6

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
- První zpráva je `Hello` do `hello_timeout_s`. `Hello.protocol` = `coop.protocol` (v8: 6). Protokol
  starší než `coop.protocol_min` (v8: 2) dostane `Refused{REFUSE_UPDATE}` a spojení se zavře: klient
  vypne Spolu do dalšího spuštění a ukáže `coopUpdate`. Zprávy protokolů 3 až 5 jsou nepovinné, takže
  klient protokolu 2 až 4 se serverem v7 hraje dál (společnou hru server otevře jen dvěma klientům
  protokolu 4 a novějším, `MeetShotGo` a `PartyWeek` posílá jen klientům protokolu 5 a novějším, zprávy
závodů jen klientům protokolu 6) (server a web se tak dají nasadit v libovolném pořadí). Server odpoví `Welcome` s časem serveru (`server_ms`) a jménem.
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
`PartyCode.code` 6, v4: `Room.party` 6, `Contact.id` 16, `ContactOffer.id` 16, `ContactInfo.id` 16, v5: `Best.id`,
`Note.id`, `Thank.id`, `Trace.id` 16, v6: `Match.peer` 16, v8: `RaceRacer.id`, `RaceBest.id` 16); server jiné délky zahodí. Cedulka je číslo šablony a věc ze
hry, stopa jsou čísla (`repeated sint32`), žádný text. Hlídá test `server/coop/internal/schema`.

## Místnosti
- Město → instance s nejvýš `room_max` lidmi. `Join{city, party}` dá hráče do instance, kde už
  je někdo z jeho party a je místo; jinak do nejplnější instance s místem; jinak do nové.
- Server odpoví `Room` (instance, vlastní `slot`, seznam `PeerJoin` přítomných) a ostatním pošle
  `PeerJoin`. Odchod nebo výpadek = `PeerLeave`. `slot` je číslo 1.. v instanci, znovu použitelné.
- Barva kroužku (`PeerJoin.color`, 0–7, `color.coop.rings`) je nejméně použitá barva v instanci
  v okamžiku vstupu, při shodě nejnižší. Člen party má kroužek `color.coop.party`.
- Parta: `PartyNew` → `PartyCode` (6 náhodných bajtů). Odkaz pozvánky nese kód v base32 bez
  doplňků (RFC 4648, velká písmena, 10 znaků, P0 op `partyCode`); kdo ho otevře, posílá ho
  v `Join.party`. Parta je trvalá (SQLite), členství vznikne prvním `Join` s kódem.
  `Room.party` (v4) vrací kód, který platí (prázdný = bez party nebo neznámý kód).
  `PartyNew` i `PartyLeave` (v4: server zapomene členství, kód dál platí ostatním) pošlou znovu
  `PeerJoin` všem v instanci a odesílateli všechny ostatní (změnil se příznak `party`).
- `Block{id, on}`: server přestane těm dvěma posílat polohy, signály, tečky a nabídky kontaktu
  navzájem a smaže jejich kontakt i čekající souhlasy (v4). Blokování server neukládá: klient si
  seznam drží sám a po každém `Room` ho pošle znovu.

## Poloha
- `Pose` posílá klient `send_hz`× za sekundu, když se auto hýbe, jinak `idle_send_hz`×.
  Souřadnice v decimetrech místní projekce města (jako citypack), `heading` 0–1023 na celou
  otáčku (0 = sever, po směru hodin), `speed_cms` cm/s, `layer` vrstva silnice, `flags`
  (`POSE_FLAG_*`: skok, klakson, světla, brzda), `status` (jede, stojí, telefon podle
  `specs/pause.md`, minihra s `minigame`), `seq` +1 za polohu, `t_ms` hodiny klienta v ms mod 65536
  (příjemce je rozbalí podle rozdílu, „Hodiny odesílatele“). Malé rozsahy drží polohu v ~25 bajtech (rozpočet dat).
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

## Vykreslení cizího auta (P1, `scenarios/coop/`)
Čistá funkce: fronta posledních poloh podle `t_ms` odesílatele, kreslí se v čase
`teď − interp_ms`, lineárně mezi dvěma sousedními polohami (směr nejkratší cestou). Mezera do
`extrapolate_ms` se dopočítá ze směru a rychlosti, delší auto zprůhlední, po `fade_after_ms`
zmizí až do další polohy. Skok přes `jump_m` nejvýš jednou za minutu při 150 ms kolísání a 5 %
ztrát (rozpočet). Cizí auta jsou duchové: s hráčem se nesrážejí (C5); provoz a chodci je berou
jako překážku (`specs/traffic.md` v4, `specs/pedestrians.md` v2). Tramvaje je neberou (přiznaná
mez S1: tramvaj projede duchem jako hráčem, který stojí mimo koleje).

**Hodiny odesílatele (P0):** `t_ms` je 16bitový. První poloha peera dá `U = t_ms`; každá další
`U' = U + d`, kde `d = ((t_ms − (U mod 65536) + 32768) mod 65536) − 32768` (mod vždy nezáporný,
přesně půl rozsahu jde dozadu). `U` je předchozí rozbalená hodnota téhož peera (i u polohy, která
přišla mimo pořadí). Vektory: op `unwrap`. v4: přijde-li poloha peera víc než 32 767 ms místního
času po předchozí (peer byl mimo `aoi_m` nebo spojení stálo), rozdíl už neříká směr: fronta se
vyprázdní a poloha se bere jako první (`U = t_ms`, nový odhad posunu `off`). Bez toho se peer po
návratu do okruhu mohl rozbalit o 65 536 ms dozadu a už se neukázat (chyba W v S1).

**Prokládání (P1):**
- Odhad posunu hodin: `off = min(off + drift_ms_per_s · dt, příchod − U)` (místní ms); první poloha
  dá `off = příchod − U`. Kreslí se čas odesílatele `r = teď − off − interp_ms`.
- Fronta drží polohy seřazené podle `U` (nejvýš `queue_max`, starší pryč); poloha se stejným `U`
  jako už uložená se zahodí.
- Rozestup poloh peera (v3): `iv` = klouzavý průměr kladných rozdílů `U` sousedních poloh
  v pořadí příchodu (váha nové `0.2`, první rozdíl ho nastaví). Dopočet smí do
  `E = max(extrapolate_ms, 1.25 · iv)`, zmizení od `F = max(fade_after_ms, 2.5 · iv)`. Peer daleko
  v okruhu chodí po `far_hz` (1× za sekundu): bez toho by každou sekundu zprůhledněl.
- `r` mezi dvěma polohami: lineárně poloha, směr nejkratší cestou, rychlost. `r` za poslední polohou:
  posun o `min(r − U_last, E)` ze směru a rychlosti poslední polohy. `r` před první: první poloha.
- Průhlednost podle mezery `g = r − U_last`: `1` do `E`, pak `faded_alpha` (auto stojí na konci
  dopočtu), od `F` auto zmizí (do další polohy).
- Vyhlazení oprav: kreslí se `cíl + e`, kde `e` je rozdíl mezi minule nakresleným a novým cílem
  při skoku cíle; `e` klesá exponenciálně (`correct_rate`, 1/s). Skok cíle nad `snap_m` (přesun,
  metro, respawn) se nevyhlazuje.
- **Skok** (rozpočet) = snímek, kdy se nakreslená poloha posune o víc než `jump_m` proti
  `rychlost · dt`.

**Scénář** `scenarios/coop/interp_jitter.json`: peer jede danou trasu (rovně, zatáčky, rozjezd,
zastavení) 10 minut, posílá `send_hz`, zpoždění `base_ms` + rovnoměrně 0…`jitter_ms`, ztráta
`loss` (PRNG `specs/prng.md` se `seed`), kreslí se 60× za sekundu. Metriky: skoky za minutu,
průměrná a největší chyba nakreslené polohy proti skutečné v čase `teď − interp_ms`.

## Signály
`Signal{kind, to, thing}`: `to` = slot příjemce, 0 = všichni do `aoi_m`. Server pustí jeden
signál za `signal_min_ms` od odesílatele, ostatní zahodí. Příjemce dostane `SignalIn{from}` a
text `coopSig_<druh>` ve svém jazyce; věc (`thing`) dosadí jménem ze svých dat.

| Druh | Věc |
|---|---|
| `HELLO` `THANKS` `SORRY` `NICE` `FOLLOW_ME` `WAIT` `COMING` `MUST_GO` | žádná |
| `INVITE_GAME` | `THING_SPOT` s minihrou |
| `INVITE_RACE` | `THING_RACE` (v9, klient protokolu 6); `THING_LANDMARK` od staršího klienta |
| `INVITE_MEET` | `THING_LANDMARK` |
| `INVITE_PHOTO` | `THING_SPOT` druhu `photo` |
| `INVITE_CONVOY` | `THING_DISTRICT` |
| `ACCEPT`, `DECLINE` (odpověď na pozvánku, `to` = kdo zval) | žádná |
| `GOOD_GAME` `REMATCH` `ONE_MORE` | žádná |

Pozvánka s jinou věcí nebo indexem mimo seznam se zahodí (`THING_RACE`: index mimo `races.yaml`
města, `City.RaceKinds` z `metro gen`). Pozvánku s `THING_RACE` dostanou jen klienti protokolu 6 (v9):
starší by trať neznali, takže ji server příjemci protokolu 5 a staršímu nepošle.

## Meze serveru
Zpráva nad `max_msg_bytes` nebo nečitelná se zahodí; víc než `max_msgs_per_s` zpráv za sekundu
(kbelík žetonů téže velikosti) se zahodí a opakované překročení zavře spojení s `REFUSE_RATE`.
Víc než `max_conns_per_ip` spojení z jedné adresy dostane `REFUSE_FULL`. IP adresa se do
databáze neukládá.

## Data na serveru
V paměti: místnosti, poslední polohy a čtvrť (neukládají se nikdy), blokování spojení. V SQLite:
hráči (id, `sha256(key)`, jméno, vzhled, naposledy viděn, přejmenování), party a členové,
kontakty a čekající souhlasy (v4, tabulky `contacts` a `contact_wants`), rekordy a výzvy (v5,
`records`: nejlepší výsledek spotu za UTC den a celkově; `challenges`: nejlepší výsledek hráče na
spotu za týden se `seed`), cedulky (v5, `notes`, id z čítače `counters` se nikdy neopakuje) a díky
(`note_thanks`), stopy (v5, `traces`: jedna na hráče a město, posledních `trace_s`). Postup party na týden
(v7, `party_weeks`: kód party, týden, decimetry; žádné id hráče). Schéma se mění jen dopředu (`CREATE TABLE IF NOT EXISTS`), data zůstávají. Lhůty: stopy `keep_trace_h` od posledního vzorku, cedulky `keep_note_days`, výzvy
a rekordy dne `keep_challenge_days`, díky `keep_note_days`, týden party `keep_party_week_days` od začátku
týdne, profil `keep_profile_days` od
posledního spojení; rekord místa (celkový) zmizí se smazáním profilu, se smazaným profilem
zmizí i jeho výzvy, cedulky a stopy. Dotazy berou jen živé řádky (lhůta platí hned), úklid je
smaže z databáze. Server maže prošlé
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

**Otisk stavu** (u jednoho stolu, S4, „Společné minihry“): `fp = fnv1a32(canonical(stav))`. `canonical` je JSON bez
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
`unwrap` (`prev` = předchozí rozbalená hodnota nebo `null` u první, `t`) → `{t}`.
v5: `beats` (`a`, `b` jako u `versus`, bez `aborted`) → `{beats}` (pořadí rekordů); `trace` (`x`,
`y`, `heading`, `layer`, `d`) → `{samples: [[t, x, y, heading, layer], …]}` nebo `{samples: null}`,
když délka `d` není násobek 5 („Stopy“).
v6: `move` (`game`, `action`) → `{a}` (čísla tahu, `null` pro akci, která tahem není); `unmove`
(`game`, `a`, `seat`) → `{action}` (`null` pro špatný počet čísel nebo místo); `table` (`seat`, `end`,
`winner`, `loser`) → `{outcome, stars}` („Výsledek u stolu“).
v7: `week` (`t`) → `{week, startS, endS}` (týden party: `week = floor((floor(t / 86400) + 3) / 7)`,
`startS = (7 · week − 3) · 86400` je pondělí 00:00 UTC, `endS = startS + 7 · 86400`).
v8: `encode` zpráv závodů (protokol 6); P0 závodu má vlastní vektory `vectors/race.json` (`specs/race.md`). v9: `encode` pozvánky `INVITE_RACE` s `THING_RACE`.
v4: `partyCode` (`hex` = 6 bajtů kódu) → `{code}` (base32 RFC 4648 bez doplňků, velká písmena,
10 znaků) a zpět `partyBytes` (`code`, config `bytes` = `party_code_bytes`; malá písmena a chybějící doplněk se tolerují) → `{hex}`
nebo `{hex: ""}` pro neplatný kód; `badges` (`met`, config `badges`) → `{badges, next}`. V S0 nahrává
referenční implementace `server/coop` (`go run ./cmd/coopvectors`, test hlídá, že je soubor
aktuální); W je přehraje v S1, F v S6.

## Klient (W od S1, F v S6)

**Kdy je Spolu zapnuté:** build má adresu serveru (C12; W `VITE_COOP_SERVER`, F až v S6),
`coop.enabled`, vypínač v Nastavení (`metropole:coopOn` ≠ `0`), a stránka nemá `?solo`, `?bench`,
`?demo`, `?gallery`, `?mg`, `?skits` ani `?cars`. Ladicí `?coopsim=N` (jen s `?bench` nebo
`?debug`) místo serveru pustí N vymyšlených aut stejnou cestou (měření rozpočtu kap. 9);
s `&simtraces=K` (v5) k nim K vymyšlených stop kolem startu (čas snímku se stopami).
Na jednom zařízení drží Spolu jen jedna karta prohlížeče (W Web Locks `metropole-coop`; další
karty jedou bez Spolu, jinak by se stejné `id` navzájem odpojovalo).

**Spojení:** WebSocket `<server>/v1/ws` (`https` → `wss`) se otevře až po prvním vykresleném
snímku. Po zavření bez `Refused` zkouší znovu s prodlevou `reconnect_min_s · 2^k` (nejvýš
`reconnect_max_s`), `k` se nuluje po `Room`. Návrat sítě (`online`) a návrat karty do popředí
zkusí hned. Chyba spojení se nehlásí do konzole ani na obrazovku; stav ukazuje Nastavení.
`REFUSE_UPDATE` vypne Spolu do dalšího spuštění (`coopUpdate` jednou), `REFUSE_BAD_KEY`
vylosuje novou totožnost a zkusí znovu, `REFUSE_FULL` a `REFUSE_RATE` čekají jako výpadek.

**Totožnost:** W `localStorage` `metropole:coop` = JSON `{id, key, name: [adj, noun, num]}` (`id`,
`key` base64), čtení i zápis v try/catch; bez úložiště nová totožnost na každé načtení (jen v
paměti). Nové jméno se losuje z `crypto.getRandomValues` rovnoměrně (adj, noun z počtu slov
v `i18n`, num `1..name_num_max`). Jméno z `Welcome` a `NameSet` se uloží.

**Po `Welcome`:** `Join{city}` (index v `CityId`, bez party v S1). `Room` nahradí seznam peerů,
`PeerJoin` přidá nebo přepíše slot (přejmenování, nový vzhled), `PeerLeave` ho smaže.
`Welcome.server_ms` a `Pong.server_ms` dávají čas serveru (posun proti místním hodinám) pro město
dne a sraz.

**Vlastní poloha:** po `Room` `send_hz`× za sekundu, když `|rychlost| ≥ moving_mps` nebo se změnil
stav, jinak `idle_send_hz`×. `x_dm`, `y_dm` = `round(m · 10)`, `heading` = `round((π/2 − h) ·
512 / π) mod 1024` (h = směr ve hře, radiány proti směru hodin od východu), `speed_cms` = podélná
rychlost · 100, `layer`, `flags` (`BRAKE` při brzdění, `LIGHTS` v noci, `JUMP` ve vzduchu),
`status`: `PHONE` při pauze (`specs/pause.md`), `MINIGAME` + index při minihře, `STOPPED` pod
`moving_mps`, jinak `DRIVING`. `t_ms` = místní ms mod 65536. `Look` (car v pořadí `CarId`, paint,
wheels, decal z `specs/garage.md`) v `Hello` a znovu při změně. `Ping` po `ping_s`.

**Kreslení (P2):**
- Duch: auto podle `Look` (sprite svého auta s lakem, koly a polepem, není-li v atlasu města,
  tvar provozu v barvě laku), pod ním kroužek o poloměru `ring_radius_m` v barvě
  `color.coop.rings[color]` (člen party `color.coop.party`), průhlednost z prokládání; vidět jen
  ve stejné úrovni jako provoz (tunel / nad zemí).
- Jmenovka nad autem (`tag_lift_px` nad středem, písmo `tag_px`): jméno (`coopName`) a stav
  (`coopStatusDriving|Stopped|Phone|Playing`, hra jménem z katalogu), pozadí `color.coop.tagBg`,
  písmo `tagInk`, stav `tagMuted`. Nejvýš `tags_max` nejbližších, dál než `tag_range_m` bez jmenovky.
- Šipky na okraji obrazovky (`color.coop.arrow`): nejvýš `arrows_max` peerů mimo obrazovku do
  `arrows_range_m`, parta první, pak podle vzdálenosti; u šipky vzdálenost v m (`coopMeters`),
  šipka `arrow_px`, odsazení od okraje `arrow_margin_px`.
- Mapa v telefonu: tečky z `Dots` v barvě kroužku a jménem; peer s čerstvou polohou z prokládání.
- Úvodní karta: `specs/firstrun.md` v2. Nastavení v telefonu: vypínač `coopSetting`, jméno
  (`coopYourName`), `coopNewName` (`Rename`; `REFUSE_RENAME` → `coopRenameLimit`), stav
  (`coopConnected` s počtem lidí ve městě, `coopConnecting`, `coopOffline`).

**`GET /v1/cities`:** JSON `{serverMs, cityOfDay, cities: [{id, online, meet, meetStartS,
meetPhase}]}` (CORS `*`). Klient ho čte po prvním snímku s časovým limitem `cities_timeout_s`;
selhání = karta bez počtů, bez chyby v konzoli.

## Kontakty (v4, S2)
- `Contact{id, on: true}` = souhlas být v kontaktech s hráčem `id`. Server si ho uloží
  (`contact_wants`); když souhlas druhé strany už leží, vznikne kontakt (`contacts`, dvojice
  jednou), oba souhlasy se smažou a oba (jsou-li online) dostanou `Contacts`. Jinak druhý hráč,
  je-li ve stejné instanci a neblokuje, dostane `ContactOffer{from: slot, id}`.
- `Contact{id, on: false}` smaže kontakt i oba souhlasy; oba online dostanou `Contacts`.
- Nejvýš `contacts_max` kontaktů a souhlasů na hráče; nad limit se `Contact` zahodí. Sám se
  sebou ani s neznámým `id` kontakt nevznikne (zahodí se).
- `ContactsGet` → `Contacts`: kontakty a vlastní čekající souhlasy (`pending`), seřazené podle
  `id`. U kontaktu online v místnosti: `online`, `city`, `district` z `Where`, poslední `x_dm`,
  `y_dm`. Čekající souhlas polohu ani čtvrť nedostane. Poloha jde jen vzájemným kontaktům.
- `Where{district}`: index čtvrti v `districts.yaml` + 1 (0 = mimo čtvrti), klient ho pošle po
  `Room` a při změně. Index mimo seznam se zahodí.
- Lhůty: kontakt a souhlasy zmizí se smazáním profilu (`keep_profile_days`); souhlas starší než
  `keep_challenge_days` se smaže sám.

## Signály, parta a kontakty v klientovi (v4, S2, P2)

Čísla `coop.*` (S2 blok), texty `coop*`, barvy `color.coop` (`wheel`, `invite`, `party`).

**Klakson.** Se Spolu má HUD kulaté tlačítko klaksonu (`coopHorn`; W i klávesa H). Krátký stisk
troubí: zvuk v zařízení a `POSE_FLAG_HORN` v polohách na `horn_s`; klakson peera do `horn_hear_m`
je slyšet a jeho jmenovka ukáže 📯 (P2).

**Kolo signálů.** Klakson držený aspoň `wheel_hold_ms` otevře kolo signálů (kratší stisk troubí). Kolo je překryv ve třech skupinách: `coopWheelStanding` (osm stálých), `coopWheelInvites`
(pět pozvánek) a `coopWheelAfter` (tři po hře, jen do `after_game_s` po konci minihry).
Klepnutí pošle `Signal` a zavře kolo (`coopSignalSent`). Bez lidí v okruhu kolo ukáže
`coopWheelNobody`. Klient sám drží limit jednoho signálu za `signal_min_ms` (`coopSignalWait`).
- **Věc pozvánky** (bere se kolem auta, nejbližší v pořadí vzdálenosti do `invite_range_m`):
  `INVITE_GAME` nejbližší spot s minihrou, `INVITE_PHOTO` nejbližší fotomísto, `INVITE_RACE`
  nejbližší památka, `INVITE_MEET` památka srazu, když právě běží nebo se blíží (`meet`), jinak
  nejbližší památka, `INVITE_CONVOY` nejbližší jiná čtvrť (podle středu obrysu; vlastní čtvrť jen
  když jiná není). Bez věci je pozvánka v kole šedá.
- **Jmenovka:** klepnutí na jmenovku cizího auta otevře kartu člověka: kolo signálů jen pro něj
  (`Signal.to` = slot, `coopWheelTo`), `coopMute`/`coopUnmute`, `coopBlock`, `coopAddContact`
  (vidět po vzájemném signálu nebo společné hře v tomto spojení, nebo když od něj přišla nabídka).

**Příjem signálu.** Bublina `coopSignalFrom` pod jmenovkou odesílatele na `signal_show_s`
(mimo obrazovku jako krátká zpráva v HUD). Ztlumený hráč (seznam v zařízení, W `localStorage`
`metropole:coopMuted`) se nezobrazí vůbec. Text pozvánky dosadí věc jménem z dat města (`mg_<id>`,
jméno spotu, `lm_<id>_title` nebo `id` památky, jméno čtvrti).

**Pozvánka.** Pozvánka ukáže kartu `coopInviteFrom` s textem, `coopGo` a `coopNotNow` na
`invite_show_s`. „Jedu“ pošle `ACCEPT` (to = odesílatel) a spustí navigaci k věci; „Teď ne“ pošle
`DECLINE`. Kdo zval, si pamatuje poslední pozvánku a po `ACCEPT` spustí navigaci k téže věci
(`coopInviteGoing`), takže oba jedou na stejné místo. `DECLINE` ukáže `coopInviteDeclined`.
Cíl navigace: spot = jeho hrana a parkovací bod (jako karta feedu, dojezd spustí minihru jako
z feedu); památka a čtvrť (střed obrysu) = nejbližší ponechaná hrana do `nav.search_m · 10`,
navigace tichá.

**Blokování.** `coopBlock` přidá `id` (a jméno pro seznam) do `metropole:coopBlocked`, pošle
`Block{id, on}`; blokovaný zmizí z místnosti, šipek, mapy i kontaktů. Seznam `coopBlockedList`
v Nastavení s `coopUnblock`. Po každém `Room` klient pošle `Block` pro všechny ze seznamu.

**Parta.** Nastavení → Spolu → `coopParty`: `coopPartyNew` (jedno klepnutí → `PartyNew`), pak kód,
odkaz, QR kód odkazu a `coopPartyShare` (systémové sdílení, jinak schránka, `coopPartyCopied`),
`coopPartyLeave`. Odkaz party v S2 je adresa stránky hry z `location` (bez dotazu) s
`?party=<kód>` (žádná doména natvrdo; `/m/<kód>` a odkazy do appek až S6). Stránka otevřená
s `?party=` si kód uloží (`metropole:coopParty`) a parametr z adresy odstraní; kód se posílá
v každém `Join`. `Room.party` prázdné při poslaném kódu = `coopPartyBad` a kód se zapomene.
Člen party má zlatý kroužek a šipka k němu má přednost (S1).

**Kontakty v telefonu.** Aplikace Kontakty (`specs/phone.md` v6) má nahoře sekci `coopContactsTitle`:
každý kontakt se jménem, stavem (`coopContactOnlineIn` / `coopContactOnline` / `coopContactOffline`
/ `coopContactPending`), `coopFollow` a `coopContactRemove`. Seznam se ptá `ContactsGet` při
otevření a každých `contacts_refresh_s`. „Jedu za ním“: ve stejném městě tichá navigace k jeho
poslední poloze (nejbližší ponechaná hrana); v jiném městě `coopFollowCity` a otevře Cesty.
Nabídka `ContactOffer` přijde jako karta `coopContactOffer` s `coopContactAccept` a `coopNotNow`.

**Plácnutí a konvoj** (čistý detektor, vstup: vlastní poloha a rychlost, nakreslené polohy
a rychlosti peerů, čas): plácnutí = vzdálenost k peeru klesne pod `highfive_m` při vzájemné
rychlosti aspoň `highfive_min_mps`, nejvýš jednou za `highfive_cooldown_s` na peera. Konvoj = peer
do `convoy_m`, obě rychlosti aspoň `convoy_min_mps`; za každých `convoy_tick_s` nepřerušeně
spolu jedna odměna (přerušení vynuluje čas). Odměny jdou přes `specs/economy.md` v2 (`op: coop`,
`kind: highfive | convoy`, `peer` = hex `id`, `day` = UTC den z času serveru) se stropy;
nulová odměna (strop) se neukazuje. Peer bez polohy, v jiné vrstvě nebo ve hře se nepočítá.

**Společná minihra.** Když hráč dohraje minihru a během ní byl peer do `duo_range_m` se stavem
`MINIGAME` téže hry, je to společná hra: `op: coop, kind: duo` (bonus první společné hry dne,
strop v economy) a `coopAddContact` se pro toho peera zpřístupní.

**Stránka Lidé v Pasu.** Pas má záložku `coopPeopleTitle`: razítko za každého nového řidiče, který
byl poprvé do `meet_m` (seznam `{id, jméno, den}` v zařízení, W `localStorage` `metropole:coopPeople`,
mimo uložení města, `specs/passport.md` v1 se nemění), `coopPeopleCount`, odznaky podle
`people_badges` (P0 op `badges`: `badges` = počet prahů ≤ `met`, `next` = první vyšší práh nebo 0),
`coopBadgeNext`. Nové razítko ukáže `coopPeopleStamp`.

**Karta ve feedu.** Feed (`specs/phone.md` v6) ukáže nad balíčkem kartu `coopDistance` pro
nejbližšího viditelného peera do `feed_people_m` (vzdálenost zaokrouhlená na 10 m) s `coopGo`:
tichá navigace k němu. Pravidla balíčku (`specs/feed.md`) se nemění.

**Cesty.** Aplikace Cesty (`specs/cities.md` v3) ukáže u měst počet lidí z `GET /v1/cities`
(`coopCitiesOnline`) a zvýrazní město dne; dotaz po otevření, nejvýš jednou za `map_every_s`.

## Město žije i o samotě (v5, S3)

Čísla `coop.*` (S3 blok), texty `coop*`, barvy `color.coop` (`note`, `noteInk`, `trace`). Server nic
nerozhoduje (C7): jen meze a lhůty. Žebříčky světa nejsou.

**Rekordy a výzvy.** Po dohrané (ne vzdané) minihře na spotu klient pošle `Result{spot, stars, score,
ms, seed}` (`ms` = `MinigameResult.playedMs`, `seed` partie). Server ho zahodí, když spot nemá
minihru, `stars` > 3, `|score|` > `record_score_max`, `ms` = 0 nebo `ms` > `target_min` hry
z katalogu · `record_ms_factor` minut, nebo když od minulého `Result` neuběhlo `result_min_s`. Jinak
drží nejlepší výsledek spotu za UTC den a celkově a nejlepší výsledek hráče na spotu za týden
(výzva). Pořadí (P0 op `beats`): víc hvězd, pak vyšší `score`, pak kratší `ms`; shoda = starší zůstává.
Odpověď je `Board` (jako na `BoardGet`): `records` (spoty s rekordem, `day` a `all` se jménem)
a `challenges` (nejlepších `challenges_per_spot` výzev každého spotu se `seed` a stářím).
- Klient se ptá `BoardGet` po `Room` a při otevření feedu, nejvýš jednou za `board_refresh_s`;
  server dotaz kratší než `query_min_s` po minulém zahodí (i `NotesGet`, `TracesGet`).
- **Karty výzev** nad feedem (pod kartou Spolu): nejvýš `challenge_cards` výzev cizích lidí (ne
  vlastní, ne blokovaných), nejdřív kontaktů, pak k nejbližšímu spotu. Text `coopChallenge`
  (`name`, `game` = `mg_<id>`, `score`), štítek `coopChallengeLabel`, u kontaktu `coopChallengeContact`;
  kartu „hostuje“ člověk (kolečko v barvě kroužku s iniciálou místo postavy NPC, `specs/phone.md` v7).
  `coopGo` = přijetí spotu jako karta feedu; partie se pak hraje se `seed` výzvy (stejné zadání).
  Po hře na tom spotu: `beats(můj, výzva)` → `coopChallengeBeaten`, jinak `coopChallengeMissed`.
- Po `Board` na vlastní `Result`: rekord dne → `coopRecordDay`, rekord místa → `coopRecordAll`.

**Cedulky.** Kolo signálů má skupinu `coopWheelNotes`: šablony `NOTE_VIEW` `NOTE_BUMPY` `NOTE_TRAM`
`NOTE_MEET` `NOTE_SLOW` `NOTE_SHORTCUT` (bez věci, texty `coopNote_<druh>`) a `NOTE_GAME`
(nejbližší spot s minihrou), `NOTE_LANDMARK` (nejbližší památka), `NOTE_PHOTO` (nejbližší
fotomísto), každá do `note_thing_m`, jinak šedá. Klepnutí pošle `NotePut{kind, thing, x, y}` s polohou
auta (`coopNotePlaced`). Server: poloha do `note_place_m` od poslední polohy, věc podle druhu
(jako pozvánky), jedna za `note_min_s`; s `notes_max` cedulkami hráče (ve všech městech) zmizí
nejstarší. Odpověď `Notes`.
- `NotesGet` → `Notes`: živé cedulky města do `notes_range_m` od poslední polohy, nejbližších
  `notes_send_max` (blokovaní pryč) a k tomu všechny vlastní ve městě; `thanks` = počet díků,
  `thanked` = tento hráč už děkoval. Klient se ptá po `Room` a každých `notes_refresh_s`.
- Kreslí se nejvýš `notes_shown_max` nejbližších do `note_show_m`: cedulka (pozadí `color.coop.note`,
  písmo `noteInk`, `note_px`) s textem šablony (věc jménem z dat města), pod ním `coopNoteBy`
  (jméno, stáří `coopAgo*`) a u cizí neděkované do `note_thank_m` `coopNoteThankHint`.
- **Dík:** krátký klakson do `note_thank_m` od cizí, ještě neděkované cedulky pošle `NoteThank`
  pro nejbližší takovou. Server: cedulka žije, je ve městě místnosti, není vlastní ani od
  blokovaného, poslední poloha do 2 · `note_thank_m`, jednou za hráče. Děkující dostane
  `Thanks{given}`, autor `Thanks` hned, je-li v místnosti, jinak po příštím `Join`. Každý z nich
  zaplatí `op: coop, kind: thanks, peer` = id toho druhého (`specs/economy.md` v3, stropy na dvojici
  a den) a ukáže `coopNoteThanked` / `coopNoteThanksGot`.
- Nastavení → Spolu: `coopNotesMine` se seznamem vlastních cedulek ve městě a `coopNoteRemove`
  (`NoteDel`), `coopNotesHint`.

**Stopy.** Se Spolu a zapnutým vypínačem `coopSettingTraces` (W `localStorage` `metropole:coopTraces`
≠ `0`, výchozí zapnuto, K5) klient sbírá vlastní jízdu: vzorek `trace_hz`× za sekundu, když se auto
hýbe (`moving_mps`) a není pauza ani minihra. Stání nebo pauza delší než `trace_gap_s` ukončí úsek.
Každých `trace_part_s` (nebo po `trace_part_max` vzorcích) pošle `TracePart`: první vzorek celý
(`x_dm`, `y_dm`, `heading` 0–1023, `layer`), pak za každý další vzorek pět čísel v `d`: `dt_ds`
(desetiny sekundy, 1 … `trace_gap_s` · 10), `dx_dm`, `dy_dm`, `dheading` (nejkratší cestou,
−512 … 511) a `layer`; `gap_ds` = desetiny od posledního vzorku předchozí části (0 = nová stopa).
P0 op `trace`: `heading` se sčítá mod 1024, `t` od prvního vzorku.
- Server: každý vzorek v obdélníku města, krok nejvýš `max_speed_mps` · dt + 5 m, jinak se část
  zahodí; `gap_ds` mimo 1 … `trace_gap_s` · 10 nebo skok začne novou stopu. Drží posledních
  `trace_s`, od `trace_min_s` ji uloží (jedna na hráče a město, nahrazuje se, se vzhledem auta).
- `TracesGet` → `Traces`: stopy `traces_max` jiných lidí, které se přiblížily do `traces_range_m`
  k poslední poloze (nejbližší první); ne vlastní, ne blokovaných a ne lidí, kteří jsou právě ve
  stejném městě (jezdí živě). Klient se ptá po `Room` a každých `traces_refresh_s`.
- Přehrání: průsvitné auto (`trace_alpha`, vzhled z `Trace.look`, bez kroužku, není překážka provozu
  ani chodců) jede po vzorcích lineárně (směr nejkratší cestou), na konci počká `trace_pause_s`
  a jede znovu. Jmenovka: jméno a `coopTraceTag` (`ago` = stáří `coopAgo*`), vždy označené jako stopa.
- Vypínač vypnutý: nic se nesbírá ani neposílá, stopy se neukazují a klient pošle `TraceClear`
  (server smaže vlastní stopy).
- **Data:** vzorek je ~7 bajtů, `TracePart` ~0,2 kB za `trace_part_s`, `Traces` nejvýš
  `traces_max` · ~2,5 kB za `traces_refresh_s`; měření v `plans/M8_SPOLU.md`.

**Stáří** (`coopAgo*`): pod minutu `coopAgoNow`, pod hodinu minuty, pod den hodiny, jinak dny (dolů).

## Společné minihry (v6, S4)

Čísla `coop.*` (S4 blok), `economy.coop_win`, `coop_team`, `coop_arrive`, texty `coop*` (S4), barvy
`color.coop`. Server nic nerozhoduje (C7): drží zápas jen v paměti, losuje `seed`, dává společný
start, přepojuje průběh, výsledky a tahy, porovnává otisky stavu a hlídá hodiny tahu.

**Zápas.** Pozvánka `INVITE_GAME` nese `Signal.mode`: `MATCH_VERSUS` (proti sobě, výchozí),
`MATCH_TEAM` (v týmu), `MATCH_TABLE` (u jednoho stolu, jen hry `table_games`). Kolo signálů má nad
pozvánkami volbu `coopWheelMode` (`coopMode_versus|team|table`; stůl jen u spotu s hrou z
`table_games`), karta pozvánky ji ukáže (`coopInviteMode`). Klient zvoucího po `ACCEPT` od
pozvaného pošle `MatchNew{to, mode, spot, level}` (`level` = obtížnost, se kterou by zvoucí na spotu
hrál, `specs/loop.md`). Server ho zahodí, když nejsou oba v jedné instanci, blokují se, některý má
protokol starší než 4, spot nemá minihru, `level` není 1–5 nebo stůl není pro hru z `table_games`.
Jinak ukončí dosavadní zápasy obou (`END_REPLACED`), vylosuje `seed` (32 bitů z kryptografického
zdroje) a oběma pošle `Match`: místo 1 = zvoucí (hostitel), 2 = pozvaný (host), `peer` a `peer_name`
druhého. Hráč je nejvýš v jednom zápase. Klient ukáže `coopMatchOpen` a jede na spot.

**Sejdeme se na spotu.** Dojezd na spot (nebo „Hrát“ u něj) zápasu místo minihry spustí čekání:
klient pošle `MatchReady` (u stolu `fp` = otisk stavu `init(config, seed)`, jinak 0) a ukáže
`coopMatchWaitPeer` s `coopMatchLeave`; druhý dostane `MatchPeer{PEER_READY}` a ukáže
`coopMatchWaitsForYou`. Když jsou připraveni oba, server pošle oběma `MatchGo{start_ms}` =
čas serveru + `match_lead_ms`; u stolu nejdřív porovná `fp` obou (různé = `END_MISMATCH`). Klient
ukazuje `coopMatchStart` a minihru spustí v `start_ms` (místně `start_ms` minus posun hodin serveru
z `Welcome`/`Pong`). `coopMatchLeave` = `MatchLeave`; zápas nezačatý do `match_ready_s` skončí
`END_EXPIRED` (`coopMatchExpired`).

**Krok 1 – stejné zadání** (všechny hry z katalogu, pravidla beze změny). Oba hrají vlastní partii
proti AI se `seed` a `level` ze `Match` (smyčka je vezme místo náhodného `seed` a své obtížnosti).
Během hry klient posílá nejvýš každých `match_progress_s` `MatchProgress{step, score}` (`step` =
odehrané vteřiny, ve Sprintu projeté kontroly) a druhý ho vidí v pruhu nad hrou
(`coopMatchPeerPlaying`, ve Sprintu `coopMatchPeerStep`). Po konci `MatchDone{stars, score, ms,
aborted}` (vzdání = `aborted`); druhý dostane `MatchPeer{PEER_DONE}` (`coopMatchPeerDone`,
`coopMatchPeerGaveUp`). Oba výsledky = `END_DONE`. Po `match_play_s` od startu `END_EXPIRED`;
chybějící výsledek se pak bere jako přerušená hra. Kdo dohraje první, vidí `coopDuoWaitResult`.
Vyhodnotí každý klient sám (P0 „Výsledek dua“): proti sobě `versus` (`coopDuoWin`, `coopDuoLose`,
`coopDuoDraw`), v týmu `team` s `duo_team_goal_stars` (`coopDuoTeam`, `coopDuoTeamBonus`).

**Krok 2 – u jednoho stolu** (`table_games`: piškvorky, čtyři v řadě, reversi, dáma, mlýn, šachy;
kontrakt miniher v2, `specs/minigames/README.md`). Jedna partie `init(config, seed)` u obou:
hostitel hraje za stranu pravidel `player`, host za `ai`, `aiAction` se nevolá. UI bere vstup jen na
tahu vlastní strany (`yourTurn`, jinak `coopTablePeerTurn`) a tahy druhé strany kreslí z `MoveIn`.
- **Tah:** po vlastním tahu klient pošle `Move{ply, a, fp, next}`: `a` = tah jako čísla (níže),
  `fp` = otisk stavu po tahu, `next` = místo na tahu podle `turn` stavu (1 / 2), 0 = partie skončila
  (`result` ≠ `null`). Server vezme jen tah místa na tahu, `ply` v pořadí (1, 2, …), 1 …
  `table_move_max` čísel a jen po potvrzení předchozího tahu, a přepošle `MoveIn{ply, a}`. Druhý
  klient čísla převede na akci (`unmove`), použije `apply` a pošle `MoveAck{ply, fp, next}` se svým
  otiskem a místem na tahu (tah, který pravidla odmítnou, potvrdí s `fp` 0). Shoda `fp` i `next` =
  tah platí a na tahu je `next`; `next` 0 = `END_DONE`. Rozdíl = `END_MISMATCH`: partie je zrušená
  bez odměn (`coopTableVoid`). Po přijatém potvrzení server pošle tomu, kdo táhl, `MatchPeer{PEER_PROGRESS,
  step = ply}`. Tah, který do `table_resend_s` potvrzení nemá (ztracený rámec, mez četnosti), klient
  pošle znovu se stejným `ply`; server ho druhému přepošle znovu a ten potvrdí znovu (už použitý tah
  se nepoužije podruhé).
- **Hodiny tahu:** místo na tahu má `table_move_s` od potvrzení předchozího tahu (první tah od
  startu), jinak `END_TIMEOUT` s `loser` = místo na tahu (`coopTableTimeout`). Tah, který druhý
  připojený klient do `table_move_s` nepotvrdí, je `END_MISMATCH`. UI ukazuje
  `coopTableMoveTime` posledních 30 s tahu. Strop minihry (`time_cap_s`) u stolu neplatí, pauza
  hru nezastaví.
- **Odpojení a návrat:** server pošle druhému `MatchPeer{PEER_AWAY}` (`coopMatchPeerAway`) a hodiny
  tahu stojí. Kdo se do `table_away_s` vrátí (nové spojení se stejným `id` a `Join`), jde do
  instance soupeře (je-li v ní místo) a po `Room` dostane znovu `Match` se všemi tahy (`moves`:
  každý tah jako délka a čísla; tah druhého místa, který ještě nepotvrdil, přijde zvlášť jako
  `MoveIn`), druhý dostane `PEER_BACK` (`coopMatchPeerBack`) a hodiny tahu běží znovu od návratu.
  Klient stav složí přehráním tahů od `init(config, seed)` a hraje dál; zápas, který po `Room` do
  2 s nepřijde, skončil (restart serveru): `coopMatchCancelled`. Kdo se nevrátí včas, prohrává
  kontumačně (`END_FORFEIT`, `coopTableForfeit`).
- **Odchod:** Vzdát u stolu = `MatchLeave` = `END_LEFT` s `loser` = odcházející (`coopTableGaveUp`,
  druhému `coopMatchLeft`). Blokování ukončí zápas (`END_LEFT`, `loser` 0).
- **Výsledek pro smyčku:** `MinigameResult` z „Výsledku u stolu“ (`stars`, `score` 0, `playedMs` od
  startu); zrušená partie jde do smyčky jako přerušená (`aborted`, bez odměny).

**Tah jako čísla (P0, op `move` / `unmove`).** Akce hry u stolu bez `by` jako čísla:

| Hra | `a` |
|---|---|
| `piskvorky` | `[cell]` |
| `ctyri` | `[col]` |
| `reversi` | `[cell]` (−1 = pas) |
| `dama` | celá `path` (aspoň 2 pole) |
| `mlyn` | `[from, to, remove]` (−1 = žádné) |
| `sachy` | `[from, to]` |

Zpět: `by` = strana místa (1 → `player`, 2 → `ai`), pole podle tabulky. Jiný počet čísel, místo mimo
1–2 nebo jiná hra = žádná akce; `{by: "timeout"}` tahem není.

**Výsledek u stolu (P0, op `table`).** `end`: `done` (pravidla skončila; `winner` z `result`: strana
vlastního místa = výhra, druhá = prohra, `draw` = remíza), `left` / `timeout` / `forfeit` (`loser`
= vlastní místo = prohra, druhé = výhra, 0 = zrušeno), `mismatch` / `expired` / `replaced` =
zrušeno. `outcome` = `win` / `lose` / `draw` / `void`, `stars`: výhra 3, remíza 1, jinak 0.

**Krok 3 – jízda ve dvou.**
- **Sprint** (`INVITE_GAME` na spot se Sprintem, režim proti sobě): stejné zadání (`seed` → týž cíl,
  `level` → týž par) a společný start: odpočet Sprintu (`countdown_s`) skončí v `start_ms` a `go`
  jde v prvním snímku po něm. Soupeř je vidět jako duch (S1, nesráží se), pruh ukazuje jeho
  kontroly. Porovná se `versus` (stejný par, takže vyšší skóre = kratší čas).
- **Konvoj do čtvrti** (`INVITE_CONVOY`): po „Jedu“ (pozvaný) a `ACCEPT` (zvoucí) mají oba do
  `convoy_goal_s` cíl konvoje = střed čtvrti (`coopConvoyGoal`). Je-li vlastní auto do
  `convoy_goal_m` od středu a peer přitom do `convoy_m` (nakreslená poloha, stejná vrstva), dostane
  hráč jednou za pozvánku `op: coop, kind: arrive` (`coopConvoyArrived`). Každý klient počítá sám,
  server se nepodílí.

**Odměny** (`specs/economy.md` v4, stropy na dvojici a den, C10): po každé společné hře, která
nebyla zrušená, `duo` (první společná hra dne, beze změny), k tomu výhra proti sobě, u stolu nebo
ve Sprintu `win` a splněný cíl týmu `team` (oběma). Karta `coopDuo*` je nad výsledkem smyčky;
nulová odměna (strop) se v textu neukáže.

**Data:** `Match` ~40 B, tah ~15 B, potvrzení ~12 B, průběh ~10 B za `match_progress_s`; zápas je
jen v paměti serveru a s koncem zmizí (restart serveru zápasy ukončí). Měření v `plans/M8_SPOLU.md`.

## Srazy (v7, S5)

Čísla `coop.*` (S5 blok), `economy.coop_meet_per_car`, `coop_meet_cap`, texty `coop*` (S5), barvy
`color.coop` (`meet`, `meetInk`). Server nic nerozhoduje (C7): přepojí povel ke skupinové fotce a sčítá
kilometry party v konvoji; fotky zůstávají v zařízení a na server nejdou.

**Sraz v celou hodinu.** Památku a fázi počítá každý klient sám (P0 „Sraz“, kandidáti = `hero` památky
města, čas serveru z `Welcome`/`Pong`). Ve fázi `soon` a `on`:
- **Upozornění:** jednou za hodinu `H` karta `coopMeetSoon` (`minutes` do začátku, `landmark` = jméno
  památky) s `coopGo` a `coopNotNow`; kdo se připojí až během srazu, dostane `coopMeetNow`
  (`landmark`). „Jedu“ spustí tichou navigaci k památce (nejbližší
  ponechaná hrana, jako pozvánka `INVITE_MEET`). Ukáže-li `GET /v1/cities` (čte se při upozornění)
  jiné město, kde je víc lidí než ve vlastní místnosti a jeho sraz je taky `soon` nebo `on`, karta
  nabídne ještě `coopMeetElsewhere` (`city`, `count`): otevře Cesty. Karta počká, dokud hráč hraje
  minihru nebo je v zápase.
- **Ukazatel:** pilulka v HUD `coopMeetPill` (`landmark`, `when` = `coopMeetIn` s minutami do začátku /
  `coopMeetLeft` s minutami do konce, `meters` vzdálenost zaokrouhlená na 10 m); klepnutí = navigace.
  Šipka na okraji obrazovky k památce (barva `color.coop.meet`, jako šipky k lidem), na mapě telefonu
  bod památky v barvě `color.coop.meet` se štítkem `coopMeetMap` (`time`).
- **Úvodní karta a Cesty:** `specs/firstrun.md` v3 a `specs/cities.md` v4 (`meet`, `meetStartS`,
  `meetPhase` z `GET /v1/cities`, jméno památky `lm_<id>_title`, chybí-li, `id` s mezerami místo `_`).

Ladění: `?meetshift=<s>` (jen s `?debug`) posune čas srazu v klientovi o `s` sekund (kouřový test bez
čekání na celou hodinu; server hodinu nehlídá, proto to jde i proti nasazenému serveru beze změny).
Vektory `meet` mají od v7 i případ se skutečnými kandidáty čtyř měst (stejná památka pro stejnou
hodinu v Go, W a F).

**Skupinová fotka (plán 4.7).** Během fáze `on`, když je vlastní auto do `meet_photo_m` od kotvy
památky srazu, jede pomaleji než `meet_photo_speed_mps`, nehraje se minihra ani zápas a do
`meet_photo_m` od památky je aspoň jeden viditelný peer, HUD ukáže tlačítko `coopMeetPhoto`.
- Klepnutí pošle `MeetShot{landmark}`. Server zahodí: klienta protokolu < 5, památku mimo seznam nebo
  mimo kandidáty srazu města místnosti, poslední polohu dál než 1,5 · `meet_photo_m` od památky a
  druhý `MeetShot` na tutéž památku v instanci dřív než za `meet_shot_min_s` od minulého. Hodinu srazu
  server nehlídá (hlídá ji klient; C7). Jinak pošle `MeetShotGo{from, landmark, at_ms = čas serveru +
  meet_shot_lead_ms}` všem v instanci s protokolem ≥ 5, jejichž poslední poloha je do 1,5 ·
  `meet_photo_m` od památky a kteří se s odesílatelem neblokují (i odesílateli).
- Klient po `MeetShotGo` (vlastní auto do 1,5 · `meet_photo_m`, žádná minihra ani zápas, nefotí se už)
  otevře režim fotky (jako Foťák, `specs/photo.md`; pravidla `photo` a razítka Pasu se nemění): pauza druhu `photo`, kamera najede nad
  obdélník kolem kotvy památky, vlastního auta a viditelných peerů do `meet_photo_m` od památky
  (+ `meet_photo_margin_m` na každou stranu, šířka pohledu nejvýš `meet_photo_view_max_m`, nejméně
  `view_width_m.slow`), nahoře odpočet `coopMeetShotIn` (`seconds`, `name` toho, kdo fotí). V čase
  `at_ms` (místně `at_ms` minus posun hodin serveru) se vyfotí: **počet aut** = vlastní auto + peeři,
  jejichž nakreslená poloha je v záběru obrazovky. Záblesk, obrázek obrazovky (svět i jmenovky)
  zmenšený na šířku `meet_photo_px` jako JPEG zůstane jen v zařízení. Režim se zavře.
- **Pohlednice:** fotka s počtem aut ≥ 2 se uloží do Pasu jako pohlednice srazu
  `{kind: meet, t, city, landmark, cars, img}` (W `localStorage` `metropole:coopCards`, mimo uložení
  města, nejvýš `meet_photos_max` fotek, nejstarší pryč; bez místa v úložišti zůstane záznam bez
  obrázku). Toast `coopMeetPhotoSaved` (`cars`). Fotka jen s vlastním autem = `coopMeetPhotoAlone`,
  nic se neuloží.
- **Odměna:** první pohlednice srazu v hodině `H` zaplatí `op: coop, kind: meet, peer: "meet:<H>",
  cars` (`specs/economy.md` v5: roste s počtem aut, se stropem `coop_meet_cap`, pod denním stropem).
  Další fotky téže hodiny jsou jen pohlednice.

**Cíl party na týden (plán 4.3).** Server sčítá **kilometry party v konvoji** za UTC týden (od pondělí
00:00 UTC, P0 op `week`): přijatá poloha člena party (protokol nerozhoduje) přičte ujetou vzdálenost
od jeho předchozí polohy (jen při mezeře do 2 s), když je jeho rychlost aspoň `convoy_min_mps` a ve
stejné instanci je jiný člen téže party s polohou do 2 s starou, ve stejné vrstvě, s rychlostí aspoň
`convoy_min_mps`, do `convoy_m` a navzájem se neblokují. Každý člen tak přičítá svou vlastní
vzdálenost. Součet drží server v paměti a do SQLite (`party_weeks`) ho zapíše každých
`party_week_flush_s` a při vypnutí.
- `PartyWeek{week, dm, goal_dm}` (`goal_dm` = `party_week_km` · 10 000) dostane člen party
  s protokolem ≥ 5 po `Room` a po `PartyCode`, a během jízdy, když součet vzrostl, nejvýš jednou za
  `party_week_push_s` (všichni členové online). Nový týden začíná od nuly.
- Klient ukáže postup v Nastavení → Spolu → parta `coopPartyWeek` (`km` s jedním desetinným místem,
  `goal`, `days` do konce týdne) a v kartě party. Když `dm ≥ goal_dm` poprvé v týdnu `week` pro
  tento kód party, uloží pohlednici `{kind: week, t, week, km}` do `metropole:coopCards` a ukáže
  `coopPartyWeekDone` (`km`). Hotovost za cíl party není (odměna je pohlednice).

**Pas.** Stránka Pasu `coopCardsTitle` (pod stránkou Lidé, `specs/passport.md` v1 se nemění): pohlednice
srazů (obrázek, `coopCardMeet` s `landmark`, `date`, `cars`) a týdnů party (`coopCardWeek` s `km`, `from`,
`to`; obrázek kreslí klient: silnice a auta v barvách `color.coop.rings`), nejnovější nahoře;
bez pohlednic `coopCardsNone`.

**Data:** `MeetShot` 4 B, `MeetShotGo` ~12 B jednou za fotku, `PartyWeek` ~12 B nejvýš za
`party_week_push_s` jen během konvoje party. Plná místnost na srazu (24 lidí na jednom místě) je
nejhorší případ rozpočtu dat; od v7 `aoi_full` 4 (dřív 6), měření v `plans/M8_SPOLU.md`.

## Závody (v8, M28-R4)

Plán `Prompts/10-METROPOLE_RACES_PLAN.md` kap. 10 a serverová část kap. 6a, pod-plán `plans/M28_ZAVODY.md`.
Čísla `race.*` (server je bere z `metro gen`: skaláry `race` a `race.derby`, pásma `race.len_m`), texty
`race*`, barvy `color.race`. Server nic nerozhoduje o jízdě (C7, Z6): drží **jeden závod na místnost**
(instanci města, Z14, K12) jen v paměti a pouští na něm P0 modul `race` (`specs/race.md`, Go
`server/coop/internal/race`) **bez trati**: fáze, přihlášky, doplnění pole počítačem, rošt, meze
kontrol, poškození a nárazy derby a pořadí lidí. Jezdce počítače server nepočítá; každý klient je má
z `aiPos` (Z3). Čas P0 (`now`) je čas serveru v ms, závodní čas `ms = now − T0`.

**Zprávy** (`coop.proto`, jen protokol 6; zprávu od staršího klienta nebo mimo místnost server zahodí):

| Zpráva | Směr | Obsah a pravidla |
|---|---|---|
| `RaceNew{track, laps, collisions, fp, tier, ncp, len_dm}` | K → S | vypsání (tlačítko, pozvánka, odveta). Server balíčky nemá, proto klient pošle z `races.pb` počet kontrol `ncp` a celočíselnou délku kola `len_dm` (P0 „Trať“). Zahodí se: trať mimo `races.yaml` města, `laps` mimo 1…`race.laps_max`, `tier` > 4, `ncp` 0 nebo víc než `len_dm ÷ 10`, `len_dm` mimo pásmo `race.len_m.<druh trati>` × 10. Jinak P0 `announce` s `seed` z kryptografického zdroje (32 bitů); `alone` = v místnosti není jiný klient protokolu 6, se kterým se vypisující neblokuje (pak `T0 = teď + gather_s`, jinak `teď + offer_s + gather_s`). Všem v místnosti s protokolem 6 jde `RaceOpen`, vypisujícímu i `RaceField`. Je-li v místnosti závod ve fázi `open` až `run`, odpověď je `RaceRefuse{RACE_REFUSE_BUSY}` a `RaceOpen` běžícího. Ve fázi `done` (výsledky jsou rozeslané) nový `RaceNew` starý závod nahradí (odveta hned, kap. 3). |
| `RaceOpen{race, track, start_ms, from, laps, collisions, fp, phase, people}` | S → K | závod místnosti: při vypsání všem, při každé změně fáze a počtu přihlášených těm, kdo nejsou v poli, a každému, kdo do místnosti vstoupí, dokud závod trvá. `race` = id závodu na serveru (1…), `start_ms` = `T0`, `from` = slot vypisujícího. Konec závodu (místo je volné) = `RaceOpen{race, phase: RACE_NONE}` všem v místnosti. |
| `RaceJoin{race, fp, tier}` | K → S | přihláška (P0 `join`). Odmítnutí `RaceRefuse`: `RACE_REFUSE_CLOSED` (jiné `race`, fáze není `open`), `RACE_REFUSE_FULL` (lidí je `race.field`; **stejně** i když by se potkal s kýmkoli v poli, koho blokuje nebo kdo blokuje jeho, plán 07), `RACE_REFUSE_PACK` (jiný `fp` než vypisující: jiná verze balíčku, klient ukáže `raceUpdateCity`). Přijatá přihláška pošle všem v poli `RaceField`. |
| `RaceField{race, racers, ai, level, seed, start_ms, laps}` | S → K | pole všem v poli: po vypsání, každé přihlášce, odchodu ve fázi `open`/`gather`, změně roštu, při vstupu do `gather` (doplnění počítačem: `ai` = počet jezdců počítače `k = 0…ai−1`, `level` 1–5) a `lights` (rošt je úplný), a po návratu závodníka do místnosti. `racers` = lidé v pořadí přihlášek: `RaceRacer{id, slot, tier, grid, name}` (`slot` 0 = teď mimo místnost, `grid` −1 dokud nestojí). Index v `racers` je **index závodníka** zpráv `RaceState`, `RaceHit` a `RaceEnd`. P0 id člověka je `id` v hex (32 malých znaků). |
| `RaceReady{race}` | K → S | auto stojí v zóně roštu (P0 `ready`, kdo přijede dřív, stojí vpředu); změna místa pošle `RaceField`. |
| `RaceCp{race, lap, cp, ms}` | K → S | projetá kontrola (P0 `cp` s `now` = čas příchodu). Meze P0 (pořadí kontrol, čas klienta proti serveru do `race.clock_tol_ms`, kolo nejméně `len_dm · 1000 ÷ maxDms`) → `out = dnf`. Cíl = uzavření posledního kola (žádná zvláštní zpráva `RaceDone`). |
| `RaceLeave{race}` | K → S | vzdání (`raceGiveUp`, P0 `leave {why: gaveup}`); ve fázi `done` = hráč zavřel výsledky. |
| `RaceDmg{race, hp}` | K → S | derby: vlastní poškození (P0 `hp`: jen roste, nejvýš jedno zvýšení za `race.derby.dmg_rate_s`, nejvýš `race.derby.hp`); mimo meze se zahodí. |
| `RaceHit{race, k, ms, dv, by}` | obojí | derby: náraz do jezdce počítače `k` (P0 `hit`, nejvýš `race.derby.ai_hits_max` na jezdce). K → S s `by` = 1, když odesílatel do jezdce najel (útočník, počítá se sestřel), jinak 0; S → K všem v poli včetně odesílatele, v pořadí serveru, s `by` = index útočníka + 1 (0 = nikdo). Náraz, který P0 odmítne (pozdě, nad limit), server zahodí bez odpovědi. Klient drží seznam `hits` podle serveru (vlastní náraz jen do ozvěny), takže `aiPos` je u všech stejný. |
| `RaceState{race, rows}` | S → K | postup všech lidí (`RaceRow{i, lap, cp, cp_ms, ms, best, out, hp, td, w_cps, w_ms}` podle P0 `Entry`, `ms`/`best` −1 = zatím ne; `w_cps`, `w_ms` u zničeného, P0 `standings` podle nich řadí vraky), všem v poli nejvýš `race.state_hz`× za sekundu, když se něco změnilo, a hned před `RaceEnd`. |
| `RaceEnd{race, order, record, end_ms}` | S → K | fáze `done`: výsledné pořadí **lidí** jako indexy závodníků (P0 `standings` bez trati); jezdce počítače si klient zařadí sám z `aiPos` v čase `end_ms` (čas serveru při `done`, u všech stejný; `specs/raceworld.md` „Hostitel Spolu“). `record` = rekord trati po tomto závodě (tvar `Board.races`). |

**Průběh na serveru.** Každý krok `Tick` posune závod (P0 `tick`): přechody `open → gather → lights → run →
done` pošlou `RaceField` (gather, lights) a `RaceEnd` (done). Závodník, který z místnosti odejde (jiné město,
výpadek), má `race.away_s` na návrat (nové spojení se stejným `id` a `Join` téhož města jde do instance
závodu); po návratu dostane `RaceOpen`, `RaceField`, `RaceState` a všechny `RaceHit`. Kdo se nevrátí, je
P0 `leave {why: away}` (ve fázi `open` a `gather` vypadne z přihlášek). **Místo se uvolní**, když po
`RaceEnd` všichni lidé ze závodu zavřeli výsledky (`RaceLeave`) nebo odešli z místnosti, nejpozději P0
`tick` po `T0 + (time_cap_s + finish_window_s)·1000`, a s prázdnou místností. Restart serveru závod
ukončí (klient dojede proti počítači a výsledek je místní).

**Polohy v závodě.** Lidé v poli téhož závodu si od fáze `gather` do konce posílají polohy plnou
četností (`send_hz`) bez ohledu na `aoi_m` a `aoi_full`; jdou v `Poses` před ostatními. Rozpočet dat
(8 MB/h) měří `coopbots -race` (8 lidí, 5 minut, `plans/M28_ZAVODY.md`).

**Rekordy tratí** (Z9, plán kap. 8): kdo dojel (`ms ≥ 0`, bez `out`), zapíše P0 čas závodu a nejlepší kolo:
SQLite `race_records` (město, trať, `day` = UTC den nebo −1 pro celkový, `fp`, `id`, `ms`, `lap_ms`) drží
nejkratší čas dne a celkově; shoda = starší zůstává; záznam s jiným `fp` (jiná verze balíčku) přepíše
jakýkoli čas. Rekordy dne zmizí po `keep_challenge_days`, celkový se smazáním profilu. `Board` (na
`BoardGet`) má pro protokol 6 navíc `races`: `RaceRecord{track, day, all}` s `RaceBest{id, name, ms,
lap_ms}` u tratí města, které rekord mají. Klient ukáže `raceRecordDay` / `raceRecordAll`, když je v
`RaceEnd.record` jeho `id` s jeho časem.

**Pozvánka na závod** (v9, plán kap. 3 cesta 2): klient protokolu 6 posílá `Signal{INVITE_RACE,
thing: THING_RACE}` s tratí, kterou zároveň vypsal (`RaceNew`) nebo na kterou je v místnosti otevřený
závod; server pozvánku jen přepojí (pravidla výš, příjemci protokolu 6). Co klient s pozvánkou dělá,
popisuje `specs/raceworld.md` v3 „Pozvánka na závod“. Starší klient dál posílá `THING_LANDMARK` a
dostává jen takové pozvánky.

**Data:** `RaceOpen` ~30 B, `RaceField` ~40 B na člověka při změně, `RaceState` ~12 B na člověka nejvýš
`state_hz`× za sekundu, `RaceHit` ~12 B; převažují polohy plnou četností (7 cizích aut × `send_hz`).

**Přiznané meze.** Délku kola a počet kontrol zná server jen od vypisujícího (balíčky nemá); pásmo
`race.len_m` a shoda `fp` přihlášených brání zjevnému podvodu. Žebříček světa není (Z9).

## Mimo verzi 9
Vzkazy výsledků („překonal tvůj rekord“), propojení zařízení a oznámení přijdou s
fází S6 jako nová pole a zprávy (zpětně slučitelné) a vyšší `version` této specifikace. Hry
v reálném čase a karty a kostky proti sobě u jednoho stolu tento plán nemá (K9).


## Hraniční případy
- Server nedostupný, Spolu vypnuté, `?solo`: žádné spojení, žádná chyba v konzoli, hra stejná
  (W: neúspěšný pokus o spojení zapíše do konzole jen prohlížeč sám jako síťové hlášení, ne hra).
- Starší klient: `REFUSE_UPDATE`, Spolu vypnuté, hra jede.
- Plná instance: další instance téhož města; parta drží pohromadě, dokud je místo.
- Hodiny klienta mimo: město dne a sraz počítá klient z času serveru, jakmile ho zná.
- Seznam srazu s jednou památkou: pořád stejná (`n = 1`); se dvěma se střídají bez pravidla
  o opakování na hraně bloku.
