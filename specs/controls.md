# Ovládání A/B/C

**version: 6** · P1 · čísla v `content/tuning.yaml` (`controls`, ovladač `gamepad`)

## Účel
Tři schémata pro jeden palec na výšku; výchozí je A. Vstup = dotyky v logických pixelech, výstup
`steer ∈ [−1, 1]` (+ = doprava), `brake ∈ [0, 1]`, `handbrake`, `boost`.

## A (výchozí)
- První prst: steer = (x − x0) / (`a_full_steer_width` · šířka), oříznuto na ±1.
- Tah dolů o víc než `a_dead_zone_height` · výška: brake = (dy − dead) / `a_full_brake_height`.
- Tah nahoru o víc než dead zone: boost.
- Každý další prst: handbrake. Když první prst zvedne, převezme řízení další.
- v3: tlačítko **Ruční brzda** vlevo dole, stejný obdélník jako v C (`left = 0,03 w`, `top = h − 0,3 w`,
  `0,17 w × 0,17 w`, přesah 8 px): prst, který na něm začne, je až do zvednutí handbrake, nikdy
  neřídí a řízení po něm nepřebírá (první prst jinde je dál řízení). Druhý prst kdekoli jinde zůstává
  handbrake jako dosud.

## B
Držení levé / pravé poloviny: steer −1 / +1. Obě poloviny: brake 1.
- v2: tlačítko **Boost** dole uprostřed (`left = 0,38 w`, `top = h − 0,28 w`, `0,24 w × 0,2 w`,
  dotyk s přesahem 8 px): prst, který na něm začne, je až do zvednutí boost a do polovin se nepočítá
  (druhým palcem se dál zatáčí). Prst, který začal v polovině, zůstává řízením i nad tlačítkem.
- v3: tlačítko **Ruční brzda** vlevo dole (obdélník jako v A a C): prst, který na něm začne, je až do
  zvednutí handbrake a do polovin se nepočítá. Pořadí zásahu: Boost, ruční brzda, poloviny.

## C
Volant dole uprostřed (střed x = w/2, y = h − 0,26 w, poloměr 0,2 w; chycení do 1,6 r):
steer = úhel / `c_max_wheel_rad`; pedál brzdy vpravo dole, ruční brzda vlevo dole.
- v2: tlačítko **Boost** vpravo nad pedálem brzdy (`left = 0,8 w`, `top = h − 0,64 w`,
  `0,17 w × 0,17 w`, přesah 8 px), drženo = boost. Pořadí zásahu: pedál, Boost, ruční brzda, volant.
Rozvržení v násobcích šířky obrazovky je prezentace (P2), mapování na vstup je P1.

## Na šířku a s klávesnicí (v4)
Hra je stavěná na výšku; W ale běží i na šířku (telefon otočený, okno počítače) a na počítači s
klávesnicí. Dotykové prvky nesmí zakrývat hru tam, kde je nikdo nepoužívá.
- **Rozvržení na šířku:** všechny vzorce výše počítají místo šířky `w` s kratší stranou
  `u = min(w, h)` (na výšku je `u = w` a nic se nemění). Tlačítka drží svůj okraj: vlevo
  `left = 0,03 u` (ruční brzda), vpravo `left = w − 0,2 u` (C: pedál a Boost), uprostřed střed
  `w / 2` (B: Boost `left = w / 2 − 0,12 u`, C: volant). Rozměry a odsazení od spodního okraje jsou
  v násobcích `u` (ruční brzda `top = h − 0,3 u`, `0,17 u × 0,17 u`; volant `y = h − 0,26 u`,
  poloměr `0,2 u`; …). A: plný rejd při posunu o `a_full_steer_width · u`. B: poloviny zůstávají
  poloviny šířky obrazovky.
- **Zařízení s klávesnicí** (W: primární ukazatel je jemný, `(pointer: fine)`; F: desktopová
  platforma): dotykové prvky (tlačítka, volant, pedál, poloviny B, kroužek A) se nekreslí, dokud
  hráč nesáhne na obrazovku (W: první `pointerdown` s `pointerType = touch`). Od té chvíle se
  kreslí jako na telefonu až do konce relace. Mapování vstupu se nemění, klávesnice platí vždy.

## Klávesnice (desktop)
Šipky/WASD: doleva/doprava steer ∓1, dolů brake 1, nahoru boost; mezerník handbrake.

## Ovladač a skládání vstupu (v5)
Čtvrtý zdroj vstupu je ovladač (`specs/gamepad.md` v2): levá páčka řídí, nahoru boost, dolů ruční
brzda, R2 plyn, L2 brzda (obojí plynule). S aktivním ovladačem má auto plyn (`specs/drive.md` v8):
bez R2 stojí, dotyk a klávesnice jezdí dál automatickým tempem. Vstup se skládá z dotyku, klávesnice a ovladače na jednom místě:
`steer` = hodnota s největší absolutní hodnotou (při shodě dotyk, klávesnice, ovladač), `brake` =
maximum, `boost` a `handbrake` = logický součet. Klávesnice ignoruje události, které přišly z ovladače
(F na Androidu `KeyEvent.deviceType ≠ keyboard`).
- **Aktivní zařízení** (`touch | keyboard | gamepad`) je zdroj posledního vstupu a řídí jen
  prezentaci. Rozšiřuje pravidlo v4: dokud je aktivní ovladač, dotykové prvky řízení se nekreslí;
  po dotyku se kreslí zase. Kulatá tlačítka HUD zůstávají a s ovladačem nesou popisek tlačítka.
- **Otočka a donut ovladačem (v6):** levá páčka do strany a dolů (ruční brzda), jedním palcem.

## Otočka (v3)
Rychlé otočení o 180° (`specs/drive.md` v4 krok 3b) = ruční brzda + řízení do strany v jízdě aspoň
`drive.uturn.min_mps`: A – palec do strany a druhým prstem (nebo tlačítkem Ruční brzda) ťuknout;
B – držet polovinu a ťuknout Ruční brzdu; C – stočit volant a ťuknout Ruční brzdu; klávesnice –
šipka do strany + mezerník. Tlačítko ruční brzdy nese popisek `handbrakeButton`.

## Donut (`specs/drive.md` v5)
Točení na místě (`specs/drive.md` v5 krok 3c) = pomalu nebo ze stání ruční brzda + plný rejd, dokud se
drží: A – palec úplně do strany a druhý prst (nebo Ruční); B – držet polovinu a Ruční; C – volant
naplno a Ruční; klávesnice – šipka do strany + mezerník (šipka nahoru točí rychleji). Puštění ruční
brzdy nebo srovnání řízení auto chytí. Vstup se nemění, jen popis.

## Nápověda boostu (v2)
Městské tempo je jen `speed_mps.cruise` (`specs/drive.md` v2), rychleji jede jen boost, a ten
hráč sám nenajde. Nápověda je krátký toast (stejný jako toast trasy, `nav.toast_s`) s textem
podle aktivního ovládání: `boostHintA`, `boostHintB`, `boostHintC`; na zařízení s klávesnicí
(W: primární ukazatel je jemný, `(pointer: fine)`; F: desktopová platforma) `boostHintKeys`; když je
aktivní zařízení ovladač (v5) `boostHintPad`. Nápověda otočky stejně `uturnHintPad`.

Čistý modul `BoostHint(tuning, shown)` (`shown` = kolikrát už se ukázala na tomto zařízení),
`step(dt, speed, boost)` jednou za snímek s herním časem (pauza a minihra = 0) vrací
`show` | `used` | nic:
- `boost` → když `shown < boost_hint_max`: `shown = boost_hint_max`, vrátí `used` (hráč boost zná,
  nápověda už nikdy). Jinak nic.
- `shown ≥ boost_hint_max` nebo `dt = 0` → nic.
- `shown = 0` (první jízda) → `show` hned v prvním kroku s `dt > 0`.
- Jinak se sčítá čas jízdy s `|speed| ≥ boost_hint_min_speed_mps`; když součet od posledního
  zobrazení (nebo od startu) dosáhne `boost_hint_after_s` → `show`.
- `show`: `shown += 1`, součet = 0.

Po `show` i `used` klient uloží `shown` mimo uložení hry (nastavení zařízení, ne postup; formát
`specs/save.md` se nemění): W `localStorage` klíč `metropole:boostHint` (celé číslo jako text,
čtení i zápis v try/catch, bez úložiště se počítá od 0), F soubor `boost_hint.json`
(`{"shown": n}`) v dokumentech aplikace. Bez nápovědy jede autopilot (`?bench`, `?demo`).

## Změny verzí
- v6: mapování ovladače v2 (plán 09): plyn R2, brzda L2, boost a ruční brzda na levé páčce;
  otočka jen levou páčkou; nápověda `throttleHintPad` (`specs/gamepad.md` v2).
- v5: ovladač jako čtvrtý zdroj vstupu, skládání vstupu, aktivní zařízení, nápovědy `boostHintPad`
  a `uturnHintPad` (`specs/gamepad.md`).
- v4: rozvržení na šířku v násobcích kratší strany, na zařízení s klávesnicí se dotykové prvky
  kreslí až po prvním dotyku.
- v3: tlačítko ruční brzdy i v A a B (otočka `specs/drive.md` v4 jde ve všech schématech), popisek
  `handbrakeButton`.
- v2: tlačítka Boost v B a C, nápověda boostu.
