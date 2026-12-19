# M28 – Závody (pod-plán)

Plán: `Prompts/10-METROPOLE_RACES_PLAN.md` (Z1–Z15, odpovědi Ol1na K1–K8 a defaulty K7–K13
v kap. 15). Spec: `specs/race.md` (P0 modul `race`), dál `specs/economy.md`, `specs/save.md`,
`specs/coop.md` (protokol 6), `specs/citypack.md` (`races.pb`) ve vyšších verzích.
Postup v každé fázi: sdílená vrstva (`shared/…`) → W (`web/…`) → F (`flutter/…`), párové PR
hned po sobě; parita od prvního volného F-id v `parity.yaml`. Build na TestFlight a vydání jen na
pokyn Ol1na.

| Fáze | Obsah | Stav |
|---|---|---|
| R0 | vypínač provozu (auta, tramvaje, policie), Nastavení, oba klienti (kap. 11) | hotovo |
| R1 | tratě NYC a Prahy: `races.yaml`, schéma, stavba a validace v `citypack`, `races.pb`, náhledy (kap. 4) | todo |
| R2 | závod sám proti počítači (W, pak F): P0 `race` a vektory, rošt, semafor, čára, věž pořadí, výsledky, licence, odměna, uložení, aplikace Závody, mapa (kap. 3, 5–9) | hotovo (P0, W, F) |
| R3 | tratě zbylých 20 měst, nové balíčky (kap. 4.5) | todo |
| R4 | závody Spolu: protokol 6, server (jeden závod na město, plno, meze, rekordy tratí) (kap. 10) | hotovo (server, W, F); nasazení serveru Ol1n |
| R5 | výzvy a trofeje: `INVITE_RACE` s tratí, odveta, poháry, Pas, Polička, vypínač nabídek, pódium (kap. 8) | hotovo: trofeje, pozvánka na trať a odveta (W, F); server v9 nasazuje Ol1n |
| R6 | ladění: úrovně počítače, odměny, čitelnost čáry, výkon, ovladač | todo |
| R7 | srážky (derby): op `damage`, nárazy v `aiPos`, fyzika, HUD poškození, sestřely (kap. 6a) | todo |

Pořadí (kap. 13): R0 hned a samostatně; R1 → R2; R3 vedle R4; pak R5 a R7 (R7 sám proti
počítači smí hned po R2); R6 nakonec.

## Rozhraní mezi fázemi

- **Tvar trati pro P0** (R1 ↔ R2): uzavřená lomená čára v dm (`x, y` po bodech) s vrstvou
  každého bodu, kontroly jako indexy bodů čáry a kumulovaná délka v dm, počet kol. Kontrola 0 =
  startovní čára (bod 0). Přesný tvar vstupu P0 popisuje `specs/race.md`; `races.pb` (R1) ho
  musí dát beze ztrát.
- **Tvar trati v P0** (dohodnuto s R1): `track = {pts, layers, cps, laps}` přímo ze zprávy `Race`
  v `races.pb`: `pts` = `points` (uzavírací bod se zahodí), `layers`, `cps` = `checkpoints[].s_dm`.
  P0 si délku kola počítá sám celočíselně (`specs/race.md` „Trať“), `length_dm` je jen pro UI.
- **Server** (R4) používá Go implementaci P0 (`server/coop/internal/race`): fáze, pořadí, meze; bez
  trati mu stačí `ncp` a `lenDm` (seznam tratí z `metro gen`).
- **P0 API pro klienty** (R2, R4, R7): W `web/src/race/rules.ts`, F `package:game_loop` (`race.dart`):
  `Race(config)` + `apply({op, …})` (announce, join, ready, tick, cp, leave, close, damage, hp, hit),
  `standings(now, s?)`, `driver(k).at(ms)` (= `aiPos`), `raceAward`, `raceAiName`, `RaceLine.pointAt`.
  Config se skládá z tuningu `race` (+ `coop.max_speed_mps`, `race.grid_row_m` z R1) podle
  `specs/race.md` „Config“.

## Stav (2026-12-19)

| Fáze | PR | Stav |
|---|---|---|
| R0 | #793, #794, #795 | hotovo |
| R1 | shared/races-tracks, web/races-tracks-test | čeká na Ol1na (náhledy, K10) |
| R2 | shared/race-p0, shared/race-world-spec (#803), web/race-solo (#804), flutter/race-solo (#810) | hotovo: P0, W i F (`specs/raceworld.md` v1, scénáře `scenarios/race/` přehrané v obou klientech, parita F-226–F-229 done) |
| R3 | shared/races-tracks-europe, shared/races-tracks-r3-asia, shared/races-r3-tehran-bangkok, shared/races-r3-mumbai-sydney-miami-cairo-seoul | hotovo, čeká na Ol1na (náhledy, K10): všech 20 měst, 60 tratí (Havana, Paříž, Londýn, Berlín, Řím; Tokio, Moskva, Istanbul, Rio, Hongkong; Teherán, Jakarta, Buenos Aires, Mexiko, Bangkok; Bombaj, Sydney, Miami, Káhira, Soul), autopilot 0 respawnů a 0 vyproštění, nové balíčky a city bundly |
| R4 | #809, #811, shared/races-coop (#812), web/races-coop (#815) | hotovo: server, W i F (`specs/coop.md` v8, `specs/raceworld.md` v2 „Závod Spolu“, flutter/races-coop #820, parita F-230 done). Místní server + živý test F (`app/test/race_spolu_live_test.dart`) + prohlížeč W (`smoke:race --external`): stejné pořadí. Nasazení serveru dělá Ol1n (`docs/coop.md`) |
| R5 | shared/races-r5-trophies (#814), shared/races-invite (#817), flutter/races-coop (#820), web/races-invite (#823), web/races-r5-trophies (#818), flutter/races-r5-trophies (#819) | trofeje hotové v W i F (`specs/racecups.md` v1, parita F-231, F-232): poháry, Mistr města, Grand Tour, počítadla, Pas, Polička, fotka z pódia; pozvánka na trať hotová (`specs/coop.md` v9 `THING_RACE`, `specs/raceworld.md` v3, parita F-086 a F-233 done, `smoke:race --invite` stejné pořadí), odveta vypisuje přes server v obou klientech. Server v9 nasazuje Ol1n |
| R6 | – | todo |
| R7 | – | todo |

## R2 ve W – poznámka pro port do F

W hotov (`web/src/race/`, spec `specs/raceworld.md` v1, parita F-226–F-229). Rozdělení, které se
vyplatí převzít:

- `track.ts` – trať z `races.pb` (zahodit opakované body), `TrackGeom.project` v okně
  `race.project_window_m`, poloviční šířka kontroly z nejbližší hrany grafu. Čisté, do
  `packages/game_loop` vedle `race.dart`.
- `host.ts` – `RaceHost` (announce, ready, cp, leave, damage, hit, advance, now). Sám = herní
  hodiny (pauza stojí); Spolu (R4) dodá druhou implementaci se serverovými časy.
- `session.ts` – celý průběh hráče (rošt, světla, kontroly, mimo trať / špatný směr / minutá
  kontrola, návrat, konec sám = min(strop, první + okno, poslední počítač), derby nárazy, sestřely,
  zpomalení). Čisté, události přes `drain()`. Scénáře `scenarios/race/*` jsou zapsané hodnotami W;
  F je musí přehrát stejně (běžec ve `web/test/raceWorld.test.ts`).
- `results.ts` – výsledek, licence přes všechna města, rekordy, poháry, `raceTime`/`gapText`.
- `index.ts` (shell) – vypsání (aplikace, kontextové tlačítko u startu, ladění, `?race=`), střih na
  nájezd, potlačení provozu, jezdci jako duchové Spolu (auto `(3k+1) mod N`, lak `k mod 6 + 1`),
  derby jako kinematická tělesa (kategorie tramvaje, maska až po `derby.grace_s`), Mapa, Nastavení.
- `hud.ts`, `draw.ts`, `race.css` – pilulka, věž (na výšku `tower_rows_portrait`), výsledky s
  pódiem kresleným kódem, čára s šipkami, pruh kontroly, startovní pruh se světly.
- Pasti z W: mimo trať se porovnává **skupina** vrstvy (nájezd na most); jména jezdců bez opakování
  přídavného jména (spec „Jméno jezdce“); záporný odstup ve věži se neukazuje; během závodu Pas
  ukazuje razítko jen toastem (pohlednice by zakryla trať); záchrana a pád do vody v závodě =
  poslední kontrola bez odtahu.
- Ladění: `?debug&race=<id>[&derby]&racepilot&racex=N` – závod rovnou na roštu, autopilot
  a N× rychlejší čas; tak se ve W projely všechny tratě NYC a Prahy.

## R2 v F – hotovo

Port podle poznámky výše: čistá část v `packages/game_loop/lib/src/race_world.dart` (geometrie,
`LocalRaceHost`, `RaceSession`, výsledky, texty HUD), těla jezdců derby v
`packages/drive_core/lib/src/race_bodies.dart` (kategorie tramvaje, háček `onTramTouch`),
`Car.topScale` pro zpomalení, shell `app/lib/race/` (controller, HUD, kreslení, tón semaforu).
Ladění: `--dart-define=RACE=<id|index>`, `RACE_DERBY=true`, `RACE_PILOT=true` (autopilot) a
tlačítka tratí v ladicím panelu. Test `app/test/race_test.dart` projede všech 6 tratí NYC a Prahy
(bez `races.pb` v balíčku se přeskočí).

## R4 – závody Spolu (server)

Protokol 6 (`specs/coop.md` v8 „Závody“), server `server/coop/internal/hub/race.go` nad Go P0
`internal/race` bez trati, rekordy `race_records` (`internal/store/s6.go`), vektory `encode` v
`vectors/coop.json`. Rozhodnutí v rámci specifikace:

- Jeden závod na **místnost** (instanci města). Instance má až `room_max` lidí, takže v praxi na město.
- Server nemá balíčky: `RaceNew` nese `ncp` a `len_dm` z `races.pb` vypisujícího; server je hlídá
  pásmem `race.len_m.<druh>` (druh z `races.yaml` přes `metro gen` → `City.RaceKinds`) a shodou `fp`
  přihlášených.
- `RaceGrid` z plánu je součástí `RaceField` (pole se pošle znovu při každé změně roštu);
  `RaceDone` není, cíl je uzavření posledního kola v `RaceCp`.
- `RaceEnd.end_ms` = čas serveru při `done`: všichni klienti řadí jezdce počítače ke stejnému času.
- Ve fázi `done` nový `RaceNew` starý závod nahradí (odveta hned); `RaceLeave` v `done` = zavřené výsledky.
- Sestřely mezi lidmi se ve verzi 8 nepočítají (server dostává jen `hp`).

**Měření `coopbots -race`** (místní server, 8 botů, trať 0 NYC, 2 kola, 2026-12-19):

| běh | MB/h na bota (bez TLS) | pole | `RaceEnd` | stejné pořadí | dojeli |
|---|---|---|---|---|---|
| `-d 330s` (5 min + rampa) | 5,86 | 8 | – (konec po běhu) | – | 4 |
| `-d 400s` | 5,75 | 8 | 8 | ano | 4 (zbytek podle postupu) |

Polohy plnou četností: 52,7 přijatých poloh za sekundu na bota (7 soupeřů × 8 Hz). S TLS (~+10 %)
zhruba 6,3 MB/h, pod rozpočtem 8 MB/h. Test `internal/bots` `TestRaceBotsEightPeople` totéž hlídá
v procesu (stejné pořadí u všech, rozpočet, žádné zahozené zprávy).

**Dva prohlížeče** (`npm run smoke:race`, místní server, NYC Midtown, 2 kola, autopilot
`?racepilot`): karta nabídky 13–15 s po vypsání, rošt, semafor po 101 s, konec z `RaceEnd`. Bez srážek
i s derby skončily oba prohlížeče se stejným pořadím všech 8 aut (6 počítač, 2 lidé), bez chyb v konzoli.
Derby smoke našel dvě rozcházení (pořadí vraků, pořadí nárazů) a opravilo je `RaceRow.w_cps/w_ms` a
seznam nárazů podle serveru (`race.derby.hit_echo_ms`).

### Poznámka k portu do F (adaptér Spolu)

Vzor je W (`web/src/race/spolu.ts` hostitel, `web/src/race/index.ts` nabídka, pilulka, derby lidí);
pravidla jsou v `specs/raceworld.md` v2 „Závod Spolu“ (parita F-230), zprávy v `specs/coop.md` v8.

1. `coop_core`: zprávy `raceOpen/Refuse/Field/State/Hit/End` do fronty a událost (dnes je ignoruje
   `default` ve switchi), `serverProtocol` z `Welcome`, `raceOpen` (poslední, `RACE_NONE` = žádný,
   po `Room` smazat), odeslání závodních zpráv jen při `joined` a protokolu ≥ 6.
2. Hostitel Spolu nad Dart `Race` s tratí: zrcadlo podle specifikace, `now()` = čas serveru,
   `done` jen z `RaceEnd` a výsledky v čase `end_ms` (jinak se pořadí jezdců počítače rozejde).
   `RaceHost.endAt` (volitelné) čte session při konci.
3. Id hráče v závodě = `id` zařízení v hex (32 malých znaků), stejně jako `RaceRacer.id`.
4. `damage` posílat jako `RaceDmg{hp}` nejvýš jednou za `race.derby.dmg_rate_s`. `hits` zrcadla =
   seznam serveru v pořadí příchodu + vlastní nárazy bez ozvěny (`RaceHit{by: 1}` jako útočník);
   bez ozvěny do `race.derby.hit_echo_ms` vlastní náraz zahodit. `RaceRow.w_cps/w_ms` přepsat i
   u vlastního řádku (pořadí vraků). Bez toho se pořadí jezdců počítače v derby rozejde.
5. Derby lidí: těleso soupeře z poslední přijaté polohy (`PeerTrack.latest`, čas příchodu) posunuté
   nejvýš o `extrap_ms`; starší než `stale_ms` = duch bez masky.
6. Kontrola: dvě instance proti místnímu serveru (`go run ./cmd/coop`), stejné pořadí ve výsledcích;
   W smoke `web/scripts/raceSmoke.ts` ukazuje, co porovnat.

## R5 – trofeje (bez pozvánky)

`specs/racecups.md` v1: souhrn trofejí je čistá funkce nad částmi `race` uložení všech měst
(seznam tratí po městech generuje `metro gen` jako `raceTrackIds`), takže W i F nic nového neukládají
do uložení měst. Fotka z pódia se kreslí znovu z dat (barvy aut, konfety z PRNG se seedem času), proto
v zařízení zabere pár bajtů. Polička je jen zobrazení (`shops` beze změny). Počítadlo „Držitel
rekordu“ ve W přičítá toast rekordu dne/trati Spolu (`noteDayRecord`); F má háček
`RaceController.noteDayRecord` a zapojí ho port R4. Pozvánka `INVITE_RACE` s tratí běží zvlášť
(`specs/raceworld.md` v3, parita F-233, #817).
