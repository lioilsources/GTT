# METROPOLE_GAMEPAD2_PLAN.md

**Stav:** inkrement po dogfoodingu ovladače (TestFlight 2026-12-09, Backbone na iPhonu). Doplňuje plán 08; kde se liší, platí tento (mapování z 08 kap. 4.1, rozhodnutí O2 a K5).
**Datum:** 2026-12-10
**Pro:** kódovací model (Opus, střední effort). **OVĚŘ** = ověř v kódu nebo měřením, než na tom postavíš kód. Kapitola 8: K1, K3 a K5 potvrdil Ol1n 2026-12-10, u K2 a K4 platí default, dokud nerozhodne.

---

## 1. Co dogfooding ukázal

| # | Nález Ol1na | Druh |
|---|---|---|
| D1 | Na šířku není v HUD vidět spodní sada ikon. | chyba (F) |
| D2 | V HUD a překryvech se nedá hýbat ovladačem (kříž). | chybí (plán 08, fáze J4) |
| D3 | Zrychlování a brzdění je na A/B, na levé páčce i na spouštích. Zbytečná duplicita. Chce plyn a brzdu jako v GTA, boost a ruční brzdu na levé páčce. | změna mapování |
| D4 | Z kokpitu naráží do aut, která nejsou vidět. V jiném pohledu vidět jsou. | chyba |
| D5 | Auto hráče se chová jako tank: všechno od něj odlétá a samo skoro nezpomalí, i o policejní auta. | vyladění |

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
| **G4 – Váha auta (D5)** | **OVĚŘ** dnešní stav: hmotnost auta hráče proti `traffic.mass_kg` (1400), policii a zaparkovaným autům, restituce, kolik rychlosti hráč nárazem ztratí. Cíl: náraz stojí rychlost úměrně hmotnostem a rychlosti (čelní náraz do stejně těžkého auta vezme zhruba polovinu rychlosti, ťuknutí skoro nic), sražené auto neodlétá, ale odsune se a zastaví; policejní auto je těžší než sedan a neuhne snadno; autobus a tramvaj skoro vůbec. Hmotnosti podle třídy auta v `content/` (auto hráče podle třídy, úpravy z garáže `weight_mass_step` platí dál). Jen čísla a případně jedno pravidlo ztráty rychlosti ve `specs/drive.md` / `specs/traffic.md` s vyšší verzí a scénářem. | Scénáře: čelní náraz, zadní náraz, škrtnutí, náraz do policie a autobusu s tolerancí na ztrátu rychlosti a odsun; W a F shodně. Honičky (`specs/police.md`) musí jít dál vyhrát: **OVĚŘ** scénářem úniku. |

Pořadí: G1 a G2 hned (souběžně), pak G3, G4 může běžet vedle G3. Po G2 build na TestFlight až na pokyn. Větve podle `metro.yaml`, párové PR hned po sobě. Postup: položky `M12-G1 … G4` v `plans/progress.yaml`, návody ve `plans/verify.yaml`, nová id parity od prvního volného.

## 5. Rizika

| Riziko | Řešení |
|---|---|
| Plyn mění P0 jízdy | Jen nový vstup; bez ovladače jsou vektory beze změny. Nové vektory jen přidat. |
| Boost nebo ručka se spustí při zatáčení | Práh osy Y 600 ‰ s hysterezí, k doladění na zařízení (ladicí řádek Ovladač). |
| Bez plynu auto stojí a hráč neví proč | Nápověda `throttleHintPad` po 3 s stání s ovladačem. |
| Minihry v autě (drift, sprint, taxi) a autopilot | Počítají s automatickým tempem: **OVĚŘ**, že s plynem z ovladače jdou dohrát; `?bench` a `?demo` ovladač ignorují. |
| Těžší protivníci zhorší honičky a taxi | Scénáře úniku a směny taxi v G4. |

## 6. Mimo rozsah

Minihry na šířku (plán 08, J5 a J6), Android (J7), přemapování hráčem.

## 7. Testy

Vše z plánu 08 kap. 11 platí. Navíc: přehrání nových vektorů jízdy a ovladače v obou klientech, widgetové testy HUD se skutečnými okraji zařízení, test viditelnosti těles v kokpitu, scénáře nárazů.

## 8. Otevřené otázky pro Ol1na

| # | Otázka | Stav |
|---|---|---|
| K1 | Sedí tabulka v kap. 3 (A, B, X, L1, R1, ⋯)? | **Potvrzeno 2026-12-10:** ano, beze změn. |
| K2 | Plyn plynulý, nebo jen zapnuto / vypnuto? | Default: plynulý. |
| K3 | Má auto s ovladačem bez plynu stát? | **Potvrzeno 2026-12-10:** ano, jako GTA. Dotyk a klávesnice jedou samy dál. |
| K4 | Jak moc má náraz brzdit? | Default: čelní do stejně těžkého auta zhruba polovina rychlosti. |
| K5 | Došla tlačítka ≡ a ⋯ do aplikace? | **Potvrzeno 2026-12-10:** ano, na iPhonu s Backbone obě do aplikace dojdou. ≡ zůstává telefon, ⋯ je Pas; záložní přesun HUD na dlouhý stisk R3 z plánu 08 není potřeba. |
