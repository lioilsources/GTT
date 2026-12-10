# METROPOLE_GAMEPAD2_PLAN.md

**Stav:** inkrement po dogfoodingu ovladače (TestFlight 2026-12-09, Backbone na iPhonu). Doplňuje plán 08; kde se liší, platí tento (mapování z 08 kap. 4.1, rozhodnutí O2 a K5).
**Datum:** 2026-12-10
**Pro:** kódovací model (Opus, střední effort). **OVĚŘ** = ověř v kódu nebo měřením, než na tom postavíš kód. Kapitola 9: K1, K3, K4 a K5 potvrdil Ol1n 2026-12-10, u ostatních platí default, dokud nerozhodne.

---

## 1. Co dogfooding ukázal

| # | Nález Ol1na | Druh |
|---|---|---|
| D1 | Na šířku není v HUD vidět spodní sada ikon. | chyba (F) |
| D2 | V HUD a překryvech se nedá hýbat ovladačem (kříž). | chybí (plán 08, fáze J4) |
| D3 | Zrychlování a brzdění je na A/B, na levé páčce i na spouštích. Zbytečná duplicita. Chce plyn a brzdu jako v GTA, boost a ruční brzdu na levé páčce. | změna mapování |
| D4 | Z kokpitu naráží do aut, která nejsou vidět. V jiném pohledu vidět jsou. | chyba |
| D5 | Přání: auto hráče má být tank a všechno ostatní peří. Náraz hráče skoro nezpomalí, auta efektně odlétají (přetočí se na střechu, válí sudy, odletí jako kulečníková koule, odrážejí se dál) a cesta je volná. Tramvaj, autobus a policie zpomalí jen trochu. Dnes se hráč o auto provozu odrazí a zastaví. | nová funkce |

## 2. Rozhodnutí

| # | Rozhodnutí | Proč |
|---|---|---|
| P1 | **S ovladačem má hra plyn.** R2 je plyn, L2 brzda a pod `brake_min_mps` couvání. Bez plynu auto dojíždí (motor brzdí), samo se nerozjede. Dotyk a klávesnice mají dál automatické městské tempo. | Zadání Ol1na („jako GTA“), potvrzeno 2026-12-10 (K3). Mění O2 plánu 08 jen pro ovladač. |
| P2 | Plyn je plynulý: chtěná rychlost je `cruise × R2` (po mrtvé zóně), boost ji zvedá na `top` jako dnes. | Spoušť je analogová; ve městě jde jet pomalu. |
| P3 | **Levá páčka nese celé auto:** osa X řízení, nahoru boost, dolů ruční brzda. Osy Y mají vlastní práh `stick_y_on_pm` s hysterezí, aby je obyčejné zatáčení nespouštělo. | Otočka o 180° jedním palcem: nahoru, dolů a do strany. |
| P4 | Boost na páčce znamená i plný plyn (hráč nemusí držet R2). | Jinak by boost bez R2 nic nedělal. |
| P5 | Jedna akce = jedno tlačítko. A, B, L2 a R2 už nedublují boost a brzdu. | Zadání. |
| P6 | Změna pravidel jízdy jde přes `specs/drive.md` (vyšší verze, nové vektory `vectors/drive.json`) a `specs/gamepad.md` v2 (`vectors/gamepad.json`). | Invarianty repa. |
| P7 | Fáze J4 z plánu 08 (překryvy ovladačem) se dělá hned, jako fáze G3 níže. | D2. |
| P8 | **Auto hráče je tank, ostatní vozidla jsou peří** (kap. 5). Náraz hráče skoro nezpomalí, trefená auta efektně odlétají a vracejí se nepoškozená. | Zadání Ol1na 2026-12-10 (D5). R7 platí: nic se nerozbíjí, chodce nejde srazit. |

## 3. Nové mapování (potvrzeno 2026-12-10, K1)

| Prvek | Za jízdy |
|---|---|
| Levá páčka ←→ | řízení |
| Levá páčka ↑ | boost (drží se, dokud je páčka nahoře) |
| Levá páčka ↓ | ruční brzda |
| Pravá páčka | pohled (beze změny) |
| R2 (RT) | plyn, plynule |
| L2 (LT) | brzda, plynule; ze stání couvání |
| A | kontextová akce (Zvednout, Foťák, Koupit, Hrát, Přesednout, Metro, Na silnici) |
| B | Skok |
| X | rádio zapnout / vypnout |
| Y | HUD skrýt / ukázat |
| L1 (LB) | den / noc |
| R1 (RB) | druhá kontextová akce, když je vidět; jinak Mapa |
| Kříž ↑ ↓ | další / předchozí pohled kamery |
| Kříž ← → | předchozí / další stanice rádia (už bez polohy „vypnuto“, tu má X) |
| L3 | klakson (Spolu) |
| R3 | pohled dozadu |
| Menu (≡) | telefon = pauza |
| Options (⋯) | Pas |

V překryvech a minihrách platí plán 08 (A potvrdit, B zpět, kříž a levá páčka fokus, L1/R1 záložky, ≡ zavřít).

Tabulka v Nastavení → Ovladač, nápovědy (`boostHintPad`, `uturnHintPad`) a popisky písmen u tlačítek HUD se přepíšou podle ní. Texty jen v `i18n/`.

## 4. Fáze

| Fáze | Obsah | Akceptace |
|---|---|---|
| **G1 – Chyby** | **D1:** najdi, proč spodní řada HUD na šířku vypadne (**OVĚŘ** bezpečné okraje s indikátorem domovské obrazovky, pevné odsazení v násobcích šířky místo kratší strany, widgetový test z plánu 08 nejspíš běžel bez okrajů zařízení). Oprava + test s `MediaQuery.padding` skutečného iPhonu na šířku (výřez vlevo i vpravo, spodní okraj 21 px) na 852 × 393, 932 × 430, 667 × 375. Projdi stejně všechny vrstvy HUD (policie, navigace, taxi, drift, sprint, Spolu). **D4:** reprodukuj v obou klientech (kokpit, hustý provoz, zaparkovaná auta, policie). **OVĚŘ** podezřelé: přední rovina ořezu `near_m`, ořez pohledu při posunutém promítání (`horizon_frac`, rozhlížení páčkou), hranice `near_world_m`, filtr vrstvy a tunelu, auta těsně u oka. Pravidlo: co má kolizní těleso a je před okem do `near_world_m`, musí se v kokpitu kreslit. | D1: test + snímek. D4: test, který pro každé kolizní těleso v dohledu kokpitu ověří, že je ve scéně; popis příčiny v `plans/M12_GAMEPAD.md`. |
| **G2 – Mapování v2** | Kap. 2 a 3: `specs/drive.md` (plyn z ovladače, `coast` bez plynu), `specs/gamepad.md` v2, `content/tuning.yaml` (`gamepad.map`, `stick_y_on_pm`, `stick_y_off_pm`, mrtvá zóna plynu), vektory, oba klienti, Nastavení, nápovědy. Akce den/noc, rádio zap/vyp a Pas napoj na stávající funkce HUD. Zvuk motoru (`specs/audio.md`) bere zatížení z plynu: **OVĚŘ**, že bez plynu motor klesne na volnoběh. | Vektory v obou klientech; otočka jen levou páčkou projde ve scénáři; auto bez R2 stojí a s dotykem jede samo jako dřív. |
| **G3 – Překryvy ovladačem** | Plán 08 fáze J4 celá: fokus křížem a levou páčkou, A potvrdit, B zpět, L1/R1 záložky, viditelný rámeček fokusu. Telefon a jeho aplikace, karty, garáž, Pas, budka, obchod, metro, Foťák, Galerie, Spolu. | Každý překryv jde otevřít, projít a zavřít jen ovladačem (test na překryv). |
| **G4 – Tank (D5)** | Celá kap. 5: nový `specs/ram.md`, čísla `content/tuning.yaml` → `ram`, oba klienti, scénáře `scenarios/ram/`, scéna v `bench`. | Scénáře z kap. 5.5 projdou ve W i F; rozpočet snímku drží i v hromadné srážce; snímky a krátké video pro Ol1na. |

Pořadí: G1 a G2 hned (souběžně), pak G3, G4 může běžet vedle G3. Po G2 build na TestFlight až na pokyn. Větve podle `metro.yaml`, párové PR hned po sobě. Postup: položky `M12-G1 … G4` v `plans/progress.yaml`, návody ve `plans/verify.yaml`, nová id parity od prvního volného.

## 5. Tank (fáze G4)

Zadání Ol1na 2026-12-10: „moje auto je tank, vše ostatní je peří, které mě ani nezpomalí, a odrazy jsou efektní (otočení na střechu, válí sudy, odletí jak kulečníková koule, auta se odráží dál a já mám volnou cestu). Tramvaje, autobusy a policie mě zpomalí jen trochu, mám superpower.“

### 5.1 Zásady

- Platí pro auto, které hráč zrovna řídí (vlastní, půjčené, taxi; K8).
- **Nic se nerozbíjí** (R7, `specs/police.md`): žádné vraky, kouř, oheň, výbuchy ani odlétající díly. Odhozené auto dopadne, postaví se na kola a jede dál.
- **Chodce nejde srazit** ani odhozeným autem (R7, `specs/pedestrians.md`): chodci před letícím autem uskočí stejně jako před jedoucím.
- Budovy, zábradlí mostů a tunely zůstávají pevné pro hráče i pro odhozená auta.
- Následky nárazu zůstávají: přestupek `crash` a ujetí u policie, srážka ze spropitného v taxi, trest ve sprintu (K7).
- Spolu se nemění: cizí hráči jsou duchové, provoz si každý klient simuluje sám.

### 5.2 Fyzika (P1, dva enginy, shoda ve scénářích s tolerancí)

Dnes je auto provozu kinematické těleso (`specs/traffic.md` krok 5), takže se o něj hráč při prvním dotyku odrazí. Volné (dynamické) je až po nárazu (krok 7) a má silný útlum.

- **Uvolnění předem:** auto provozu, policie nebo zaparkované auto, ke kterému se hráč blíží relativní rychlostí aspoň `ram.launch_min_mps` a je do `ram.wake_m` před ním ve směru jízdy, se stane volným ještě před dotykem. **OVĚŘ** v planck i forge2d, že změna typu tělesa mimo krok fyziky stačí a první kontakt už hráče nezastaví.
- **Hráč je těžký:** po nárazu má hráč aspoň `ram.keep.light` své rychlosti před nárazem (osobní auta, zaparkovaná auta), u těžkých `ram.keep.heavy` (autobus, policie, tramvaj). Řeš poměrem hmotností, a kde nestačí, dorovnáním rychlosti po kroku fyziky.
- **Odpal:** trefené auto dostane rychlost `rychlost hráče × ram.launch.speed_factor × faktor třídy` ve směru od místa dotyku, s příměsí do strany od dráhy hráče (`side_bias`), a rotaci podle toho, jak daleko od středu bylo trefené. Za letu má malý útlum (`fly_linear_damping`) a vysokou odrazivost (`fly_restitution`) od budov i od jiných aut.
- **Řetěz:** letící auto uvolní a odpálí další auto provozu, do kterého narazí (`chain_factor` z jeho rychlosti). Dnes se auta provozu navzájem nesrážejí; nově jen letící proti ostatním. Naráz letí nejvýš `ram.max_flying` aut, další nárazy se řeší jako dnes.
- **Pomalu jako dnes:** pod `launch_min_mps` zůstává odstrkování z kroku 7 (parkování, vytlačení z obklíčení).
- **Tramvaj** nevykolejí (K6): stojí `trams.hit_stop_s`, zhoupne se a hráč po ní sklouzne dál s `keep.heavy` rychlosti (**OVĚŘ** skluz po stěně ze `specs/flow.md`).
- **Návrat:** když se auto zastaví (pod `settle_mps`) nebo po `fly_max_s`, postaví se na kola, počká `traffic.hit_stop_s` a vrátí se do pruhu jako dnes. Když skončí dál než `despawn_m` od svého pruhu, mimo vrstvu nebo ve vodě, zmizí mimo záběr a provoz si ho doplní.
- **Skok** (`specs/hop.md`) provoz dál ignoruje, autopilot (`?bench`, `?demo`) a minihry v autě se nemění, jen pro ně platí stejná fyzika.

### 5.3 Podívaná (P2)

Fyzika je 2D, přetáčení je jen kreslení. Každé odpálené auto dostane styl letu vylosovaný z `ram.styles` (PRNG ze `specs/prng.md`, semínko z id auta a tiku nárazu, aby oba klienti a opakovaný test dali totéž):

| Styl | Co je vidět |
|---|---|
| koule | auto zůstane na kolech, odletí po zemi a točí se kolem svislé osy |
| sudy | letí obloukem a valí se kolem podélné osy, jeden až tři přetočení |
| salto | přetočí se přes čumák nebo záď a dopadne na střechu |

- Výška letu je balistický oblouk (`hop_mps` podle síly nárazu, tíha, jeden až dva odskoky).
- Auto na střeše leží `roof_s`, pak se přehoupne zpátky na kola.
- **3D pohledy:** kvádr auta se skutečně otáčí a zvedá (F `scene3d.dart`, W scéna Babylonu), stín zůstává na zemi.
- **Pohledy shora:** auto se s výškou zvětšuje, stín se odsune a zmenší, přetočení je vidět zúžením obrysu a spodkem auta v tmavé barvě (nový token v `design/tokens.json`).
- Krátký otřes kamery jen u těžkých nárazů (stejný mechanismus jako tvrdý dopad ve `specs/terrain.md`), žádné zpomalení času.
- Zvuk: krátká syntetická rána podle síly nárazu (`specs/audio.md`, vyšší verze; hlasitost pod přepínačem pneumatik), bez nahrávek (K9).

### 5.4 Čísla (výchozí, k doladění)

```yaml
ram:
  launch_min_mps: 6.0          # slower contact = today's pushing
  wake_m: 6.0                  # cars this far ahead become loose before contact
  keep: {light: 0.97, heavy: 0.85}   # fraction of the player's speed kept after a hit
  launch:
    speed_factor: 1.4          # struck car speed = player speed × this × class factor
    side_bias: 0.35            # share of the launch pushed sideways off the player's path
    spin_rad_s: 6.0
    hop_mps: 5.0               # vertical speed of the visual arc at a 20 m/s hit
  class_factor: {car: 1.0, parked: 1.0, police: 0.7, bus: 0.5, tram: 0.0}
  chain_factor: 0.7
  max_flying: 12
  fly_linear_damping: 0.6
  fly_restitution: 0.7
  fly_max_s: 4.0
  settle_mps: 1.0
  roof_s: 1.5
  despawn_m: 60.0
  styles: {ball: 50, barrel: 30, flip: 20}   # weights
  shake_min_mps: 15.0
```

### 5.5 Scénáře (akceptace G4)

| Scénář | Musí platit |
|---|---|
| 20 m/s čelně do stojícího osobního auta | hráč má po nárazu aspoň 95 % rychlosti; auto je do 1 s mimo jeho dráhu a skončí aspoň 15 m daleko |
| průjezd řadou pěti aut | hráč má na konci aspoň 85 % rychlosti; aspoň dvě další auta odpálil řetěz |
| autobus a policie | hráč aspoň 80 % rychlosti; těžké auto se odsune aspoň 3 m a uhne z dráhy |
| tramvaj | hráč aspoň 80 % rychlosti a projede; tramvaj zůstane na kolejích |
| ťuknutí 2 m/s | nic neodletí, chování jako dnes |
| po 10 s | každé odpálené auto je zpátky v pruhu nebo zmizelo; žádné není v budově |
| chodci u nárazu | žádný chodec není trefen hráčem ani letícím autem |
| honička | policii jde odhodit, hledanost za náraz roste a dopadení stojícího hráče funguje dál |
| výkon | hromadná srážka s 12 letícími auty drží rozpočet snímku (`specs/bench.md`, nová scéna) |

W a F mají různé enginy, proto tolerance místo přesných čísel (jako `scenarios/flow`).

## 6. Rizika

| Riziko | Řešení |
|---|---|
| Plyn mění P0 jízdy | Jen nový vstup; bez ovladače jsou vektory beze změny. Nové vektory jen přidat. |
| Boost nebo ručka se spustí při zatáčení | Práh osy Y 600 ‰ s hysterezí, k doladění na zařízení (ladicí řádek Ovladač). |
| Bez plynu auto stojí a hráč neví proč | Nápověda `throttleHintPad` po 3 s stání s ovladačem. |
| Minihry v autě (drift, sprint, taxi) a autopilot | Počítají s automatickým tempem: **OVĚŘ**, že s plynem z ovladače jdou dohrát; `?bench` a `?demo` ovladač ignorují. |
| Tank udělá z honiček procházku | Odhození hlídky zvedá hledanost a pokuty zůstávají; scénář honičky v kap. 5.5. Vyvážení pokut až po dogfoodingu. |
| První dotyk s kinematickým tělesem hráče zastaví | Uvolnění předem (kap. 5.2), ověřit v obou enginech před zbytkem G4. |
| Letící auta v budovách, ve vodě, pod mostem | Kolize s budovami a zábradlím zůstávají, pojistka `despawn_m`, scénář „po 10 s“. |
| Hodně dynamických těles naráz | Strop `max_flying`, scéna v `bench`. |

## 7. Mimo rozsah

Minihry na šířku (plán 08, J5 a J6), Android (J7), přemapování hráčem, poškození a vraky aut, srážení chodců, srážky mezi hráči ve Spolu.

## 8. Testy

Vše z plánu 08 kap. 11 platí. Navíc: přehrání nových vektorů jízdy a ovladače v obou klientech, widgetové testy HUD se skutečnými okraji zařízení, test viditelnosti těles v kokpitu, scénáře z kap. 5.5, test losování stylu letu (stejné semínko = stejný styl v obou klientech).

## 9. Otevřené otázky pro Ol1na

| # | Otázka | Stav |
|---|---|---|
| K1 | Sedí tabulka v kap. 3 (A, B, X, L1, R1, ⋯)? | **Potvrzeno 2026-12-10:** ano, beze změn. |
| K2 | Plyn plynulý, nebo jen zapnuto / vypnuto? | Default: plynulý. |
| K3 | Má auto s ovladačem bez plynu stát? | **Potvrzeno 2026-12-10:** ano, jako GTA. Dotyk a klávesnice jedou samy dál. |
| K4 | Jak se má auto hráče chovat při nárazu? | **Rozhodnuto 2026-12-10:** tank, kap. 5. Původní návrh (náraz bere polovinu rychlosti) neplatí. |
| K5 | Došla tlačítka ≡ a ⋯ do aplikace? | **Potvrzeno 2026-12-10:** ano, na iPhonu s Backbone obě do aplikace dojdou. ≡ zůstává telefon, ⋯ je Pas; záložní přesun HUD na dlouhý stisk R3 z plánu 08 není potřeba. |
| K6 | Tramvaj: má taky odletět? | Default: ne, zůstane na kolejích, zhoupne se a hráč po ní sklouzne. |
| K7 | Tresty za náraz (hledanost, spropitné v taxi, 2 s ve sprintu) | Default: zůstávají. |
| K8 | Platí tank i pro kolo, koloběžku a rikšu? | Default: ano, pro každé vozidlo hráče stejně. |
| K9 | Zvuk nárazu | Default: ano, krátká syntetická rána. |
| K10 | Síla odpalu a podíl stylů (koule, sudy, salto) | Default: čísla z kap. 5.4, doladit po zahrání. |
