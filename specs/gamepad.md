# Ovladač (gamepad)

**version: 1** · P0 převod surového stavu ovladače na vstup jízdy a akce (`vectors/gamepad.json`, modul
`gamepad`) · P1 skládání vstupu, aktivní zařízení, pojistka, odpojení · P2 pohled, HUD, orientace ·
plán `Prompts/08-METROPOLE_GAMEPAD_PLAN.md`, `plans/M12_GAMEPAD.md` · parita F-160 (P0), F-161 (P1),
F-162 … F-166 (P2)

## Účel

Hra jde hrát ovladačem (cíl: iPhone v ovladači Backbone, Safari i aplikace; počítač s ovladačem).
Ovladač je čtvrtý zdroj vstupu `ControlInput` vedle schémat A/B/C a klávesnice (`specs/controls.md`
v5); pravidla jízdy (`specs/drive.md`) se nemění. Převod surového stavu na vstup a akce je čistý
modul P0 jen s celými čísly, shodný v obou klientech. Čísla a přiřazení tlačítek jsou v
`content/tuning.yaml` → `gamepad`, texty v `i18n/` (`gamepad*`, `boostHintPad`, `uturnHintPad`),
barvy v `design/tokens.json` → `color.gamepad`. Nic natvrdo.

## Tlačítka

Tlačítka se jmenují podle polohy (A dole, B vpravo, X vlevo, Y nahoře), pořadí odpovídá standardnímu
mapování W3C Gamepad (`mapping === "standard"`):

| index | id | prvek |
|---|---|---|
| 0 … 3 | `a`, `b`, `x`, `y` | tlačítka vpravo |
| 4, 5 | `l1`, `r1` | horní tlačítka |
| 6, 7 | `l2`, `r2` | analogové spouště |
| 8 | `options` | Options (⋯), u jiných ovladačů View / Select / Share |
| 9 | `menu` | Menu (≡), Start |
| 10, 11 | `l3`, `r3` | stisk levé a pravé páčky |
| 12 … 15 | `up`, `down`, `left`, `right` | kříž |

Index 16 (Home, u Backbone tlačítko Backbone) a tlačítko Capture se nečtou: patří systému a
aplikaci výrobce. Osy: `lx, ly` levá páčka, `rx, ry` pravá; doprava a **nahoru kladně** (W3C má
nahoru záporně, klient W znaménko `ly`, `ry` obrátí). Osy i tlačítka v promile: osy −1000 … 1000,
tlačítka 0 … 1000 (digitální 0 nebo 1000, `l2` a `r2` plynule). Klient převádí `round(v · 1000)`
oříznuté do rozsahu.

## Config (P0, z tuningu)

```
G = gamepad
deadPm = G.stick_dead_pm, expoPm = G.steer_expo_pm, trigDeadPm = G.trigger_dead_pm
onPm = G.boost_on_pm, offPm = G.boost_off_pm
navOnPm = G.nav_on_pm, navFirstMs = G.nav_repeat_first_ms, navRepeatMs = G.nav_repeat_ms
map = {drive: [16], overlay: [16], minigame: [16]}   # G.map.<režim>.<id> v pořadí indexů 0 … 15
```

Akce v `map` (jiný řetězec = chyba configu):

| režim | držené | na hranu stisku |
|---|---|---|
| `drive` | `boost`, `brake`, `handbrake`, `horn`, `look_back` | `hop`, `ctx1`, `ctx2`, `view_next`, `view_prev`, `radio_next`, `radio_prev`, `phone`, `hud` |
| `overlay` | – | `confirm`, `back`, `close`, `tab_prev`, `tab_next`, `nav` |
| `minigame` | `pointer` | `pause`, `nav` |

`none` znamená nic. `nav` smí stát jen na indexech 12 … 15 (směr podle indexu). `init` selže, když
neplatí `0 ≤ deadPm < 1000`, `0 ≤ expoPm ≤ 1000`, `0 ≤ trigDeadPm < 1000`, `0 ≤ offPm ≤ onPm < 1000`,
`0 < navOnPm ≤ 1000`, `navFirstMs ≥ 1`, `navRepeatMs ≥ 1`, když některé pole `map` nemá 16 prvků,
obsahuje akci, která do režimu nepatří, nebo `nav` mimo kříž, nebo když chybí pole či není celé číslo.

## Stav (P0, modul `gamepad`)

```
state: {mode, down, blocked, navDir, navMs, steer, brake, boost, handbrake, horn, lookBack, pointer,
        lx, ly, rx, ry, actions}
```

- `mode` – režim posledního kroku (`""` po `init`), `down` – bitová maska stisknutých tlačítek
  (bit `i` = index `i`), `blocked` – maska tlačítek, která se nepočítají, dokud je hráč nepustí,
  `navDir` – `""`, `up`, `down`, `left`, `right`, `navMs` – ms do dalšího opakování kroku fokusem.
- Výstup kroku: `steer` −1000 … 1000 (+ doprava), `brake` 0 … 1000, `boost`, `handbrake`, `horn`,
  `lookBack`, `pointer` (bool), páčky po mrtvé zóně `lx, ly, rx, ry` (−1000 … 1000) a `actions` –
  seznam akcí na hranu v tomto kroku.
- `init(config, seed)`: `mode = ""`, masky 0, `navDir = ""`, `navMs = 0`, výstupy nulové, `actions = []`.
  Modul nemá náhodu.

## Akce

Jediná, jedna za snímek herní smyčky:
`{by: "player", op: "step", dtMs, mode, axes: [lx, ly, rx, ry], buttons: [b0 … b15]}`

Nelegální (`IllegalAction`): jiné `by` nebo `op`, `dtMs` < 0 nebo ne celé číslo, `mode` mimo
`drive | overlay | minigame`, `axes` jiné délky než 4 nebo hodnota mimo −1000 … 1000, `buttons` jiné
délky než 16 nebo hodnota mimo 0 … 1000. `legalActions` = jeden krok v klidu (`dtMs` 16, `drive`,
nuly); `result` je vždy `null`, `aiAction` je chyba.

## Pravidla `step`

`isqrt(n)` = největší celé `r` s `r² ≤ n`; `trunc` = celočíselné dělení zaokrouhlené k nule.

1. **Stisk s hysterezí** pro každé tlačítko `i`: `v = buttons[i]`; `v > onPm` → bit `i` v `down`
   nastavit, `v < offPm` → smazat, jinak beze změny. (Digitální tlačítka 0 / 1000 hystereze
   neovlivní; u `r2` je to hystereze boostu z plánu.)
2. **Pojistka:** když `mode ≠ state.mode`: `blocked |= down`. Pak `blocked &= down` (puštěné tlačítko
   se uvolní). `live = down & ~blocked`. Hrana stisku = bit v `live` a ne v `down` předchozího kroku
   ani v `blocked`.
3. **Mrtvá zóna páček** (kruhová, pro levou i pravou zvlášť) z `(x, y)`: `len = isqrt(x² + y²)`;
   `len ≤ deadPm` → `(0, 0)`; jinak `L = min(1000, trunc((len − deadPm) · 1000 / (1000 − deadPm)))`,
   výsledek `(trunc(x · L / len), trunc(y · L / len))`. Výsledky `lx, ly, rx, ry` platí v každém
   režimu (osy pojistku nemají).
4. **Jízda** (`mode = drive`), jinak všechny výstupy jízdy 0 / `false`:
   - `steer`: `a = |lx|`, `s = trunc((a · (1000 − expoPm) · 1000 + expoPm · a · a) / 1 000 000)`,
     znaménko podle `lx`. Osa `ly` za jízdy nedělá nic.
   - `brake` = maximum přes tlačítka `i` s akcí `brake`, která nejsou v `blocked`: spouště `l2`, `r2`
     (indexy 6, 7) dají `trig(buttons[i])` bez ohledu na práh stisku (brzdí plynule už od své mrtvé
     zóny), ostatní 1000, když jsou v `live`, jinak 0; `trig(v) = v ≤ trigDeadPm ? 0 :
     trunc((v − trigDeadPm) · 1000 / (1000 − trigDeadPm))`. Bez takového tlačítka 0.
   - `boost`, `handbrake`, `horn`, `lookBack` = některé tlačítko v `live` má tuto akci.
5. **`pointer`** (jen `minigame`) = některé tlačítko v `live` má akci `pointer`.
6. **Akce na hranu:** pro indexy 0 … 15 vzestupně: hrana stisku a akce režimu je „na hranu“ a není
   `nav` → přidat do `actions`.
7. **Pohyb fokusem** (`overlay`, `minigame`): směr `d` = první z `up, down, left, right`, jehož
   tlačítko je v `live` a má akci `nav`; jinak z levé páčky po mrtvé zóně: `m = max(|lx|, |ly|)`,
   `m ≥ navOnPm` → `|lx| > |ly|` ? (`lx > 0` ? `right` : `left`) : (`ly > 0` ? `up` : `down`); jinak `""`.
   - `d = ""` → `navDir = ""`, `navMs = 0`.
   - `d ≠ navDir` → akce `nav_<d>`, `navDir = d`, `navMs = navFirstMs`.
   - jinak `navMs −= dtMs`; když `navMs ≤ 0` → akce `nav_<d>`, `navMs += navRepeatMs`, a když je pořád
     `≤ 0`, `navMs = navRepeatMs` (za krok nejvýš jeden krok fokusem, nic se nedohání).
   V `drive` je `navDir = ""`, `navMs = 0`. Akce `nav_*` je v `actions` vždy poslední.
8. `state.mode = mode`, `state.down = down` (pro hranu v příštím kroku).

## Ve hře (P1)

- **Zdroj:** první připojený ovladač s rozšířeným profilem (F: `GCExtendedGamepad` přes balíček
  `gamepads`; W: první z `navigator.getGamepads()` s `mapping === "standard"`, jiné se ignorují).
  Stav se čte jednou za snímek herní smyčky (W `getGamepads()` vrací snímek, ne živý objekt; F
  adaptér drží poslední hodnotu každého prvku z událostí). Krok modulu před krokem jízdy téhož snímku,
  takže stisk se projeví nejpozději v příštím kroku simulace.
- **Režim:** `overlay`, když je otevřený překryv z `specs/pause.md` (registr překryvů), `minigame`,
  když běží minihra mimo auto; minihry v autě (drift, sprint, taxi) jsou `drive`.
- **Skládání vstupu** (jedno místo v klientovi, F nahradí `MetropoleGame._keyboard`): zdroje dotyk,
  klávesnice, ovladač; `steer` = hodnota s největší absolutní hodnotou (při shodě dřív v tomto
  pořadí), `brake` = maximum, `boost` a `handbrake` = logický součet. Dotyk a klávesnice platí i
  s připojeným ovladačem.
- **Aktivní zařízení** (`touch | keyboard | gamepad`) = zdroj posledního vstupu (ovladač: tlačítko v
  `down` nebo nenulová páčka po mrtvé zóně). Řídí jen prezentaci: nápovědy (`boostHintPad`,
  `uturnHintPad`), popisky tlačítek v HUD, kreslení dotykových prvků (`specs/controls.md` v5),
  rámeček fokusu.
- **Akce jízdy:** `hop` = Skok (`specs/hop.md`), `ctx1` / `ctx2` = první / druhé viditelné kontextové
  tlačítko v pořadí Zvednout > Foťák > Bar / Koupit > Hrát > Přesednout / Garáž > Metro / Trajekt >
  Na silnici; `ctx2` bez druhého tlačítka otevře telefon rovnou v aplikaci Mapa. `view_next` /
  `view_prev` = cyklus pohledů (`specs/camera.md` v4) a toast se jménem pohledu, `radio_next` /
  `radio_prev` = kulaté tlačítko rádia a jeho obrácení (`specs/radio.md` „UI“), `phone` = otevřít
  telefon (pauza), `hud` = skrýt / ukázat HUD, `horn` = klakson se Spolu (`specs/coop.md`; bez Spolu
  nic), `look_back` = pohled dozadu.
- **Překryv:** `confirm` = aktivovat prvek s fokusem, `back` = zpět (aplikace telefonu → domovská
  obrazovka) nebo zavřít, `close` = zavřít telefon / překryv, `tab_prev` / `tab_next` = záložky,
  `nav_*` = pohyb fokusem; pravá páčka (`ry`) posouvá seznam. Celé ovládání překryvů je fáze J4.
- **Minihra** (fáze J5, `specs/minigames/README.md` v3): levá páčka hýbe virtuálním kurzorem, `nav_*`
  po krocích, `pointer` = stisk ukazatele v místě kurzoru, `pause` = pauza minihry.
- **Připojení:** toast `gamepadConnected`. **Odpojení:** krátké výpadky do
  `gamepad.disconnect_grace_s` se ignorují; potom toast `gamepadDisconnected`, za jízdy otevřít
  telefon (pauza, auto nesmí jet bez řidiče), F na telefonu zpět na výšku, HUD vidět, nové `init`.
  Po návratu z pozadí klient znovu zjistí, jestli je ovladač připojený.
- **Nastavení zařízení** (ne uložení hry, `specs/save.md` se nemění): `{rotate: bool, invertY: bool}`,
  výchozí `rotate = true`, `invertY = false`; W `localStorage` `metro:gamepad`, F `gamepad.json` v
  dokumentech aplikace. Nečitelné nastavení nebo pole = výchozí.
- `?bench`, `?demo` a autopilot ovladač ignorují (W i F).
- **Dvojí vstup:** událost klávesnice, která přišla z ovladače, se do klávesnice nepočítá (F na
  Androidu `KeyEvent.deviceType ≠ keyboard`; iOS ovladač do klávesnice nechodí, `plans/M12_GAMEPAD.md`).

## Pohled, HUD a orientace (P2)

- **Pohled pravou páčkou:** `specs/camera.md` v4 „Pohled páčkou“.
- **HUD:** akce `hud` přepíná HUD; skrytý HUD se neukládá, po startu a po odpojení ovladače je vidět.
  Skryté: kulatá tlačítka, štítky (rychlost, hotovost, ulice, auto) a dotykové prvky řízení. Zůstává:
  toasty a karty, kontextová výzva jako malý popisek s písmenem tlačítka, hledanost policie a
  navigační pokyn. Když je aktivní zařízení ovladač, kulatá tlačítka s akcí na ovladači dostanou
  malý popisek s písmenem (`gamepadBtn_<id>`, barvy `color.gamepad.badge*`).
- **Nastavení** v telefonu (`specs/phone.md` v9): oddíl `gamepadTitle` – stav (`gamepadNone` nebo
  jméno ovladače), přepínače `gamepadRotate` (jen F na telefonu) a `gamepadInvertY`, tabulka ovládání
  za jízdy z `map.drive` (řádek = `gamepadBtn_<id>` → `gamepadAct_<akce>`, plus `gamepadAct_steer` na
  levé páčce a `gamepadAct_look` na pravé).
- **Orientace (F):** čistá funkce `orientations(phone, connected, rotate)`: telefon s připojeným
  ovladačem a `rotate` → obě orientace na šířku, jinak jen na výšku jako dnes; tablet a desktop beze
  změny. Při startu s připojeným ovladačem se nastaví před prvním snímkem. Na šířku se skryje stavový
  řádek a indikátor domovské obrazovky (`SystemUiMode.immersiveSticky`), na výšku se vrátí.
  Rozvržení na šířku: `specs/controls.md` v4–v5 (kratší strana `u`), `specs/camera.md` v3
  (`fov_landscape_deg`), widgetové testy na 852 × 393, 932 × 430 a 667 × 375 bez přetečení.
- **W orientaci nevynucuje:** telefon s ovladačem držený na výšku dostane jednou za relaci toast
  `gamepadRotateHint`. Stisk tlačítka ovladače není pro prohlížeč gesto uživatele, zvuk se odemkne až
  dotykem nebo klávesou; při prvním vstupu z ovladače bez odemčeného zvuku toast `gamepadAudioHint`.
- **Ladění:** řádek „Ovladač“ v ladicím panelu (W `?debug`, F ladicí panel): jméno zařízení, surové
  osy a tlačítka (F i surové klíče událostí balíčku), režim, aktivní zařízení, výstup modulu.

## Testy

Oba klienti: vektory `vectors/gamepad.json`; config z tuningu (16 prvků v každém režimu, platné
akce). W: podvržené `getGamepads` (standardní i nestandardní mapování, odpojení uprostřed snímku),
headless jízda podvrženým ovladačem. F: adaptér z událostí balíčku (jména prvků iOS), falešný zdroj
pro orientaci (start s ovladačem, připojení, krátký výpadek, odpojení → pauza a na výšku), klávesnice
neřídí z událostí ovladače, pojistka po zavření karty, widgetové testy rozvržení na šířku.

## Hraniční případy

- Diagonála páčky nad 1000 (čtvercový rozsah ovladače): délka po mrtvé zóně se ořízne na 1000.
- Otevření a zavření překryvu tlačítkem: A, které zavřelo kartu, nezapne boost, dokud ho hráč nepustí.
- Ovladač připojený už při startu: první krok má `mode ≠ ""`, držená tlačítka se zablokují.
- Odpojení uprostřed snímku: klient pošle krok s nulami a pak `init`; nic nezůstane držené.
- Dva ovladače: čte se první připojený, druhý se ignoruje (druhý hráč mimo rozsah).

## Změny verzí

- v1: první verze (plán 08, fáze J1).
