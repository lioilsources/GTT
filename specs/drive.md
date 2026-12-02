# Jízda – model auta (M0)

**version: 3** · P1 (±5 %) · scénáře `scenarios/drive/`, `scenarios/flow/`, `scenarios/nature/`, `scenarios/terrain/`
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
3b. **Otočka (v3, rychlé otočení o 180°):** před kroky 1–5 se krokuje brána otočky (P0, níže) se vstupem
   tohoto kroku. Když brána běží (`phase = "spin"`), kroky 2–5 se v tomto kroku nepočítají (krok 1 jen
   natáčí kola) a místo nich:
   - Při startu (`last = "start"`) si auto zapamatuje směr nosu `u0`, rychlost `v0` = podélná rychlost
     a otočení `rot = 0`.
   - `ω = dir · min(π / uturn.time_s, (π − rot) / dt)`, `rot += |ω| · dt`, `p = rot / π`;
     úhlová rychlost tělesa = `ω`, rychlost tělesa = `u0 · v0 · ((1 − p) − p · uturn.keep)` (auto
     klouže v původní ose, zpomaluje a po půlotáčce jede nosem napřed opačným směrem). Plyn, brzda,
     ruční brzda, odpor ani pneumatiky se nepočítají; smyk obou náprav pro stopy = |boční rychlost|
     vůči nosu.
   - Vstup brány: `steerPm = round(steer · 1000)`, `speedCms = floor(podélná rychlost · 100)`,
     `rotMrad = floor(rot · 1000)` (mimo otočku 0), `hit` = rychlost tělesa na začátku kroku se od
     rychlosti nastavené v minulém kroku liší o víc než `uturn.abort_mps` (náraz), nebo auto mezitím
     letělo (`specs/hop.md`, skok `specs/terrain.md`).
   - `last = "turn"`: rychlost tělesa = nos · `keep · v0`, úhlová rychlost 0; kroky 1–5 pak běží
     normálně. `last = "abort"`: nic, kroky 1–5 běží normálně (fyzika pokračuje z toho, co je).
   - Mikrovozidla (`class = micro`) otočku nemají: brána se pro ně nekrokuje.
4. **Odpor:** `m · (drag_linear + drag_quadratic · |v|) · v`.
5. **Pneumatiky:** na každé nápravě (vzdálenost `axle_offset · půldélky`) zrušit boční rychlost impulsem
   omezeným `grip · m/2 · dt`; přebytek = smyk.
6. **Vrstvy:** auto přejde jen na hranu sdílející uzel s aktuální (do `width/2 + layers.switch_margin_m`);
   jinak hledá hranu ve stejné vrstvě. Ve vrstvě ≠ 0 drží auto zábradlí (`rail_margin`, `rail_bounce`), budovy
   kolidují jen ve vrstvě 0.

## Brána otočky (P0, modul `drive`, v3)

Config z `drive.uturn` (sekundy na pevné kroky `round(s · step_hz)`):
`{minSpeedCms = round(min_mps · 100), minSteerPm = round(min_steer · 1000), windowSteps = round(window_s · step_hz),
maxSteps = round(max_s · step_hz), turnMrad = turn_mrad, cooldownSteps = round(cooldown_s · step_hz)}`.

Stav: `{phase: "drive" | "spin", hb: bool, held, dir, spin, cool, turns, aborts, last: "" | "start" | "turn" | "abort"}`,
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
4. `phase = "spin"` (byla už před krokem): `spin += 1`; pak v tomto pořadí: `hit` → konec s
   `last = "abort"`, `aborts += 1`; jinak `rotMrad ≥ turnMrad` → konec s `last = "turn"`, `turns += 1`;
   jinak `spin ≥ maxSteps` → konec s `last = "abort"`, `aborts += 1`. Konec: `phase = "drive"`,
   `dir = 0`, `spin = 0`, `cool = cooldownSteps`. Start i konec se v jednom kroku nepotkají (krok 3
   platí jen pro `phase = "drive"` před krokem).

`legalActions` = `[{step, handbrake: false, steerPm: 0, speedCms: 0, rotMrad: 0, hit: false}]`;
`result` je vždy `null`; `aiAction` je chyba. Jiné `by`/`op`, chybějící nebo špatně typovaná pole,
`steerPm` mimo rozsah, záporné `rotMrad` → `IllegalAction`.

## HUD (P2)
`last = "turn"` ukáže na `uturn.toast_s` popisek `uturnDone` („Otočka!“) nad autem / pod rychlostí, barvy
z existujících tokenů HUD. Drift zóna (`specs/minigames/drift.md`) otočku nijak zvlášť nepočítá:
smyk při otáčení přijde v běžných vzorcích. Ekonomika ani skóre mimo minihry se nemění.

## Změny verzí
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
