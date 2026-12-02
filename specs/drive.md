# Jízda – model auta (M0)

**version: 5** · P1 (±5 %) · scénáře `scenarios/drive/`, `scenarios/flow/`, `scenarios/nature/`, `scenarios/terrain/`
· brána otočky P0 (vektory `vectors/drive.json`, modul `drive`) · parita F-004, F-095

## Účel
Pocit z jízdy shodný v obou klientech. Čísla jsou v `content/tuning.yaml` (`drive`, `layers`,
`speed_mps`, `car_scale`) a v `content/cars/<id>.json`; v kódu žádná.

## Stav
2D tuhé těleso (Box2D v3 ve F, planck.js ve W): poloha, natočení, rychlost, úhlová rychlost;
úhel kol; vrstva −1/0/+1; aktuální hrana grafu.

## Krok (pevný 1 / `drive.step_hz`, `drive.substeps`)
1. **Řízení:** zámek = `steer_lock_rad − steer_lock_drop_rad · min(v / top, 1)`; cíl = −steer · zámek;
   při driftu (v > `countersteer_min_mps`, |β| > `countersteer_min_slip_rad`, |steer| < `countersteer_max_input`)
   + `countersteer_gain · β`; kola se natáčí rychlostí `steer_speed` z auta.
2. **Podélně:** chtěná rychlost `want` = `speed_mps.cruise` (městské tempo, v2: 14 m/s), s boostem `top`.
   Bez vstupu plyn do `want`, síla `power · (1 − (v/top)²)` na zadní nápravě; nad `want` + `overspeed_mps`
   brzdí `engine_brake_mps2`; brzda nad `brake_min_mps` = `brake`, pod ní couvání
   `power · reverse_power` do `reverse_max_mps`.
   **Držení tempa (v2):** při automatickém plynu (`throttle` = 0, `brake` = 0, bez boostu, ruční brzdy
   a `coast`) na zemi a při `v ≥ want` motor navíc ruší složku síly svahu ve směru jízdy:
   `hold = clamp(a_svah · směr, 0, cruise_hold_mps2)` (`a_svah` ze `specs/terrain.md` „Svah“ ze stejného
   kroku, na rovině a v balíčku bez výšek 0) a zrychlení motoru je `−hold` (v pásmu `want … want + overspeed`)
   nebo `−engine_brake_mps2 − hold` (nad pásmem). Z kopce tak auto drží `want` a nerozjíždí se; do kopce
   se nic nemění (složka je záporná, `hold` = 0; výkon motoru je omezen `power`).
3. **Ruční brzda:** zpomalení `handbrake_decel_mps2`, nad `handbrake_min_mps` úhlový impuls
   `−steer · I · handbrake_yaw · min(v / handbrake_yaw_ref_mps, handbrake_yaw_max) · dt`; zadní grip × `drift_bias`.
3b. **Otočka (v3, v4 smyk zádí, rychlé otočení o 180°):** před kroky 1–5 se krokuje brána otočky
   (P0, níže) se vstupem tohoto kroku. Když brána běží (`phase = "spin"`), kroky 2–5 se v tomto kroku
   nepočítají (krok 1 jen natáčí kola) a místo nich:
   - Při startu (`last = "start"`) si auto zapamatuje směr nosu `u0`, rychlost `v0` = podélná rychlost
     a otočení `rot = 0`.
   - `ω = dir · min(π / uturn.time_s, (π − rot) / dt)`, `rot += |ω| · dt`, `p = rot / π`;
     **v4: auto se točí kolem čepu vpředu**, ne kolem těžiště: čep leží na ose auta ve vzdálenosti
     `d = uturn.pivot · půldélky` před těžištěm (u přední nápravy). Čep klouže v původní ose
     rychlostí `vp = u0 · v0 · ((1 − p) − p · uturn.keep)` (zpomaluje a po půlotáčce jede opačně);
     úhlová rychlost tělesa = `ω`, rychlost těžiště = `vp + ω × (−d · nos)` (nos na začátku kroku),
     tj. `(vp.x + ω · d · nos.y, vp.y − ω · d · nos.x)`. Záď se tak vyhodí do strany a v druhé
     půlce otočky předběhne kapotu ve směru jízdy (smyk zádí, J-turn). Plyn, brzda, ruční brzda,
     odpor ani pneumatiky se nepočítají.
   - Smyk náprav pro stopy (v4) = |boční rychlost nápravy vůči nosu|: přední
     `|lat + ω · (axle − d)|`, zadní `|lat + ω · (−axle − d)|`, kde `lat = −vp.x · nos.y + vp.y · nos.x`
     a `axle = axle_offset · půldélky` (záď kreslí širší oblouk a výraznější stopy).
   - Vstup brány: `steerPm = round(steer · 1000)`, `speedCms = floor(podélná rychlost · 100)`,
     `rotMrad = floor(rot · 1000)` (mimo otočku 0), `hit` = rychlost tělesa na začátku kroku se od
     rychlosti nastavené v minulém kroku liší o víc než `uturn.abort_mps` (náraz), nebo auto mezitím
     letělo (`specs/hop.md`, skok `specs/terrain.md`).
   - `last = "turn"`: rychlost tělesa = nos · `keep · v0`, úhlová rychlost 0; kroky 1–5 pak běží
     normálně. `last = "abort"`: nic, kroky 1–5 běží normálně (fyzika pokračuje z toho, co je).
   - Mikrovozidla (`class = micro`) otočku nemají: brána se pro ně nekrokuje.
3c. **Donut (v5, točení na místě, japonské „donuts“):** brána (P0, níže) obsluhuje i donut. Když
   `phase = "donut"`, kroky 2–5 se nepočítají (krok 1 jen natáčí kola) a místo nich:
   - Při startu (`last = "donut"`) `rot = 0`. Cíl úhlové rychlosti `ω* = dir · donut.yaw_rad_s`,
     s boostem (plyn) `× donut.boost_yaw`; `ω = ω0 + clamp(ω* − ω0, ±donut.yaw_accel · dt)`, kde `ω0` je
     úhlová rychlost tělesa na začátku kroku (při změně směru řízení se auto plynule přetočí na druhou
     stranu); `rot += |ω| · dt`.
   - Čep `d = donut.pivot · půldélky` před těžištěm se plazí ve směru nosu rychlostí
     `vp = nos · donut.crawl_mps`; úhlová rychlost tělesa = `ω`, rychlost těžiště = `vp + ω × (−d · nos)`
     (jako v kroku 3b): předek kreslí malý kruh, záď se točí kolem něj a kouří. Smyk náprav pro stopy
     podle vzorce z kroku 3b (`lat` z `vp`).
   - Vstup brány jako u otočky; `rotMrad = floor(rot · 1000)` v donutu (mimo otočku a donut 0), `hit`
     stejně (náraz nebo let donut ukončí).
   - `last = "donutEnd"`: auto se chytí a jede, kam míří: rychlost tělesa = nos · `donut.exit_mps`,
     úhlová rychlost 0; kroky 1–5 pak běží normálně. `last = "abort"` z donutu: nic.
   - Mikrovozidla (`class = micro`) donut nemají (brána se pro ně nekrokuje).
4. **Odpor:** `m · (drag_linear + drag_quadratic · |v|) · v`.
5. **Pneumatiky:** na každé nápravě (vzdálenost `axle_offset · půldélky`) zrušit boční rychlost impulsem
   omezeným `grip · m/2 · dt`; přebytek = smyk.
6. **Vrstvy:** auto přejde jen na hranu sdílející uzel s aktuální (do `width/2 + layers.switch_margin_m`);
   jinak hledá hranu ve stejné vrstvě. Ve vrstvě ≠ 0 drží auto zábradlí (`rail_margin`, `rail_bounce`), budovy
   kolidují jen ve vrstvě 0.

## Brána otočky a donutu (P0, modul `drive`, v3; v4 jen čísla; v5 donut)

Config z `drive.uturn` (sekundy na pevné kroky `round(s · step_hz)`):
`{minSpeedCms = round(min_mps · 100), minSteerPm = round(min_steer · 1000), windowSteps = round(window_s · step_hz),
maxSteps = round(max_s · step_hz), turnMrad = turn_mrad, cooldownSteps = round(cooldown_s · step_hz),
donutMaxCms = round(donut.max_mps · 100), donutSteerPm = round(donut.min_steer · 1000), lapMrad = donut.lap_mrad}`
(v5: poslední tři z `drive.donut`).

Stav: `{phase: "drive" | "spin" | "donut", hb: bool, held, dir, spin, cool, turns, aborts, donuts, lap, laps,
last: "" | "start" | "turn" | "abort" | "donut" | "lap" | "donutEnd"}` (v5: `donuts`, `lap`, `laps` a fáze donut),
po `init` `phase = "drive"`, `hb = false`, `last = ""`, čísla 0. Hra nemá náhodu (`seed` se nepoužije).

Akce (jediná): `{"by": "player", "op": "step", "handbrake": bool, "steerPm": int, "speedCms": int,
"rotMrad": int, "hit": bool}`, jedna za pevný krok jízdy; `steerPm ∈ [−1000, 1000]`, `rotMrad ≥ 0`,
`speedCms` celé se znaménkem.

`step`:
1. `last = ""`, `cool = max(0, cool − 1)`.
2. `held` = při `handbrake`: 0, když `hb` bylo false (stisk v tomto kroku), jinak `min(held + 1,
   windowSteps + 1)`; bez `handbrake` 0. Pak `hb = handbrake`.
3. `phase = "drive"`: start, když `handbrake` a `held ≤ windowSteps` a `cool = 0` a `speedCms ≥
   minSpeedCms` a `|steerPm| ≥ minSteerPm` → `phase = "spin"`, `dir = steerPm > 0 ? −1 : 1`
   (řízení doprava točí po směru hodin, jako ruční brzda), `spin = 0`, `last = "start"`.
   v5: jinak donut, když `handbrake` a `cool = 0` a `|speedCms| ≤ donutMaxCms` a `|steerPm| ≥
   donutSteerPm` → `phase = "donut"`, `dir` jako u otočky, `lap = 0`, `donuts += 1`, `last = "donut"`
   (pomalu nebo ze stání; ruční brzda nemusí být čerstvě stisknutá). Otočka chce `minSpeedCms` >
   `donutMaxCms`, takže se nepotkají.
4. `phase = "spin"` (byla už před krokem): `spin += 1`; pak v tomto pořadí: `hit` → konec s
   `last = "abort"`, `aborts += 1`; jinak `rotMrad ≥ turnMrad` → konec s `last = "turn"`, `turns += 1`;
   jinak `spin ≥ maxSteps` → konec s `last = "abort"`, `aborts += 1`. Konec: `phase = "drive"`,
   `dir = 0`, `spin = 0`, `cool = cooldownSteps`. Start i konec se v jednom kroku nepotkají (krok 3
   platí jen pro `phase = "drive"` před krokem).
5. v5: `phase = "donut"` (byla už před krokem), v tomto pořadí: `hit` → `phase = "drive"`, `dir = 0`,
   `last = "abort"`, `aborts += 1`, `cool = cooldownSteps`; jinak bez `handbrake` nebo s `|steerPm| <
   donutSteerPm` → `phase = "drive"`, `dir = 0`, `last = "donutEnd"` (bez cooldownu); jinak `dir =
   steerPm > 0 ? −1 : 1` (řízení na druhou stranu točí donut opačně) a když `rotMrad ≥ (lap + 1) ·
   lapMrad` → `lap += 1`, `laps += 1`, `last = "lap"` (celé kolo).

`legalActions` = `[{step, handbrake: false, steerPm: 0, speedCms: 0, rotMrad: 0, hit: false}]`;
`result` je vždy `null`; `aiAction` je chyba. Jiné `by`/`op`, chybějící nebo špatně typovaná pole,
`steerPm` mimo rozsah, záporné `rotMrad` → `IllegalAction`.

Ovládání donutu: pomalu (do `donut.max_mps`) nebo ze stání držet ruční brzdu a plný rejd; boost (plyn)
točí rychleji; puštění ruční brzdy nebo srovnání řízení auto chytí. Plyn není podmínkou: auto má
automatický plyn a ve schématech B a C by boost znamenal třetí prst.

Pořadí stisku a řízení je libovolné: řízení napřed a pak ruční brzda (start v kroku stisku), nebo
ruční brzda a do `window_s` od stisku strhnout řízení. Ruční brzda držená déle bez řízení je obyčejný
smyk (krok 3), ne otočka.

## Nápověda otočky (P2, v4)
Otočka se hráči ukáže sama, když ji zkouší: čistý modul `UturnHint(tuning, shown)` (`shown` = kolikrát
už se ukázala na tomto zařízení), `step(dt, handbrake, speed, turned)` jednou za snímek s herním časem
(pauza a minihra = 0; `turned` = brána je ve `spin` nebo hráč už v této jízdě otočku dokončil) vrací
`show` | `used` | nic:
- `turned` → když `shown < uturn.hint_max`: `shown = hint_max`, vrátí `used` (otočku zná). Jinak nic.
- `shown ≥ hint_max` nebo `dt = 0` → nic.
- Stisk ruční brzdy (bez ní v minulém snímku) při `|speed| ≥ uturn.min_mps` spustí odpočet; dokud se
  ruční brzda drží, sčítá se `dt`; puštění odpočet zruší. Když součet dosáhne `uturn.hint_after_s`
  → `show` (`shown += 1`, odpočet zrušen; další až po novém stisku).

Text toastu (`nav.toast_s`) podle ovládání jako nápověda boostu (`specs/controls.md`): `uturnHintA`,
`uturnHintB`, `uturnHintC`, na zařízení s klávesnicí `uturnHintKeys`. Uložení `shown` stejně jako
u boostu: W `localStorage` klíč `metropole:uturnHint`, F soubor `uturn_hint.json` (`{"shown": n}`);
bez úložiště od 0. Bez nápovědy jede autopilot.

## HUD (P2)
v5: `last = "lap"` s `lap = 1` ukáže na `donut.toast_s` popisek `donutDone` („Donut!“) stejně jako otočku.
`last = "turn"` ukáže na `uturn.toast_s` popisek `uturnDone` („Otočka!“) nad autem / pod rychlostí, barvy
z existujících tokenů HUD. Drift zóna (`specs/minigames/drift.md`) otočku ani donut nijak zvlášť nepočítá:
smyk při otáčení přijde v běžných vzorcích. Ekonomika ani skóre mimo minihry se nemění.

## Změny verzí
- v5 (dogfooding 2026-12, „driftování / otáčení na místě jako v Japonsku“): donut – krok 3c, brána v5
  (fáze `donut`, stav `donuts`, `lap`, `laps`, config `donutMaxCms`, `donutSteerPm`, `lapMrad`, nové
  vektory), `drive.donut`, i18n `donutDone`. `uturn.pivot` 0,8 → 0,62 (čep na přední nápravě, menší
  oblouk zádi – v úzkých ulicích Prahy záď otočky z 0,8 často zavadila o dům).
- v4 (dogfooding 2026-12, „otočka se nepodařila nikde“, „zadek má předběhnout kapotu“): otočka
  i v městském tempu bez boostu a s volnějším vstupem (`uturn.min_mps` 16 → 10, `min_steer` 0,8 → 0,5,
  `window_s` 0,25 → 0,5; pravidla brány beze změny, nové vektory); rotace kolem čepu vpředu
  (`uturn.pivot`) se smykem zádí a stopami podle nápravy; nápověda otočky (`uturn.hint_*`, i18n
  `uturnHint*`); ruční brzda má tlačítko ve všech schématech (`specs/controls.md` v3).
- v3 (dogfooding 2026-12): rychlé otočení o 180° (krok 3b, brána P0 s vektory `vectors/drive.json`,
  `drive.uturn`). Bez změny pravidel ostrší jízda čísly: `steer_lock_rad` 0,62 → 0,70,
  `steer_lock_drop_rad` 0,42 → 0,34, `angular_damping` 1,2 → 0,6, `power` a `steer_speed` všech aut
  v `content/cars/` × 1,3 (zaokrouhleno na 0,1); scénáře `flow`, `nature`, `terrain` nahrané znovu (W).
- v2: `speed_mps.cruise` 25 → 14 m/s (bez vstupu auto jezdí městským tempem, rychleji jen s boostem do
  `top`), držení tempa z kopce (`drive.cruise_hold_mps2`). Scénáře `flow`, `nature` a `terrain`, které
  jedou automatickým plynem, se nahrály znovu (vede W). `flow/wall_30` a `terrain/uphill_launch` jedou s boostem
  (kontrola při 20 m/s je nad městským tempem); vstup scénáře `boost` (1 = boost) čtou oba klienti.

## Scénáře (D1, nahraje F)
Rozjezd na cestovní rychlost, maximální rychlost, brzdná dráha, poloměr ustáleného zatáčení při 15 m/s,
úhel driftu po ruční brzdě při 20 m/s, čas kola na testovací dráze.
