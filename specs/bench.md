# Benchmark D1 – autopilot a měření

**version: 4** · P1 (trasa a autopilot), P2 (čísla měření, demo záběr) · trasa `content/bench/<city>.json`,
další trasy `content/bench/<city>-<id>.json` (v2), demo `content/bench/demo-roadster.json` (v3)
(`schema/bench.schema.json`), výsledek `schema/bench_result.schema.json`, čísla `bench` v `content/tuning.yaml`

## Účel
Oba klienti projedou stejnou trasu bez lidského vstupu a změří výkon (DUALSTACK 10, D1). Plán mluví
o nahraných vstupech; autopilot po trase je stejný test, ale nezávisí na tom, že fyzika obou klientů
dá po minutách jízdy přesně stejnou polohu. Trasa: 42nd St od řeky k řece se smyčkou přes Times Square.

## Trasa
1. Křižovatka `{a, b}` = uzel grafu, ze kterého vede hrana pojmenovaná `a` i hrana pojmenovaná `b`.
   Víc takových uzlů → ten s nejmenším indexem. Žádný → chyba trasy.
2. Úsek `{via, to}` = nejkratší cesta (Dijkstra, délka hran) z konce předchozího úseku do `to`
   jen po hranách, jejichž jméno je ve `via`. Jednosměrky se ignorují (M0 nemá provoz), leda trasa
   má `oneway: true` (v2): pak se hrana s `oneway` 1 bere jen from → to, s −1 jen to → from.
   Při shodě délek vyhrává cesta přes uzel s menším indexem.
3. Lomená čára trasy = body hran v pořadí jízdy, bez opakování společných uzlů.

## Autopilot (každý pevný krok fyziky)
- Postup `s` = průmět auta na lomenou čáru, hledaný jen v [s − `search_back_m`, s + `search_ahead_m`].
- Cíl = bod trasy ve vzdálenosti s + `lookahead_m` + `lookahead_per_mps` · v.
- Chyba e = úhel k cíli − natočení auta (−π..π); steer = clamp(−`steer_gain` · e, −1, 1).
- Zatáčka: největší změna směru trasy mezi s a s + `corner_lookahead_m`; je-li > `corner_turn_rad`,
  chtěná rychlost = `corner_speed_mps`, jinak `speed_mps.cruise`.
- brake = clamp((v − chtěná) · `brake_per_mps`, 0, 1); bez boostu a ruční brzdy.
- Pomaleji než `stuck_mps` po dobu `stuck_s` → auto se postaví na trasu v s + `respawn_ahead_m`
  ve směru trasy a `respawns` se zvýší o 1.
- Konec: s ≥ délka − `arrive_m`.

## Měření
- Snímky prvních `warmup_s` se nepočítají.
- `fps_avg` = snímky / čas; `frame_ms_p50`, `frame_ms_p99` z délek snímků; `fps_1low` = 1000 / p99.
- `first_frame_ms`: web od `performance.timeOrigin`, aplikace od startu procesu (Dart `main`) do prvního
  snímku s načteným okolím auta.
- `memory_mb`: web `performance.memory.usedJSHeapSize` (jen Chrome), aplikace RSS procesu; jinak chybí.
- Teplotu a úbytek baterie měří Ol1n ručně (10 minut, opakované jízdy).
- `route` = `id` projeté trasy (D1 `midtown-42nd`, další trasy své `id`), `respawns` z autopilota.

## Další trasy (v2)
Soubor `content/bench/<city>-<id>.json` (stejné schéma, `id` = `<id>`, `city` = `<city>`) je ověřovací
trasa, ne benchmark: `<city>.json` zůstává jediným D1 měřením města. Kopce Prahy (L-S1, M5-S10):
`prague-petrin`, `prague-letna`, `prague-hradcany` s `oneway: true`, ulice jen ponechané
pozemní hrany (`kept`, ne schody ani tunel); popis a co sledovat v `docs/prague-hills.md`.
Kopce Ria (M10-S10): `rio-santa-teresa`, `rio-corcovado`, `rio-dona-marta`; trasa končí křižovatkou,
proto `rio-corcovado` a `rio-dona-marta` končí na rozcestí a slepou silnici k vrcholu a k vyhlídce
dojede test (`web/test/rioHills.test.ts`) a hráč podle `docs/rio-hills.md`.
- W `?city=<city>&route=<id>`: auto stojí na začátku trasy ve směru trasy a navigace (`specs/phone.md`)
  vede po lomené čáře trasy (ne GPS hledáním) k jejímu konci; cíl v HUD = ulice `b` posledního
  `to`; dojezd ukáže jen hlášku „Na místě“. Sjetí z trasy přepočítá navigaci GPS k témuž konci.
- `?city=<city>&route=<id>&bench`: tutéž trasu jede autopilot a na konci ukáže měření.

### Ladění kopců (W, jen s `?debug`)
Tlačítko „Ladění“ v řadě kulatých tlačítek otevře panel s posuvníky klíčů `content/tuning.yaml`,
které klient čte každý krok nebo snímek, takže změna platí hned: `slope_physics.gravity`,
`slope_physics.slope_force_scale`, `slope_physics.suspension_travel`, `slope_physics.hard_landing`,
`speed_mps.cruise`, `camera.topdown.height_m`, `camera.chase.distance_m`, `camera.chase.height_m`,
`camera.chase.look_ahead_m`, `camera.chase.fov_deg`, `camera.heading_follow_rate`, `view_width_m.slow`,
`view_width_m.fast`. Popisky jsou klíče YAML (jako panel F); „Kopírovat tuning.yaml“ zkopíruje řádky
`klíč: hodnota` (desetinná čísla vždy s tečkou). Změna se neukládá. Čísla balíčku
(`terrain.exaggeration`, `terrain.max_grade`, `terrain.pipeline.shade_strength`) panel nemá: platí až
po novém `citypack build`.

## Scéna Tank (v4, `specs/ram.md`)
Měří hromadnou srážku. W `?city=nyc&bench=ram`, F ladicí panel → Benchmark → Tank. Auto stojí na
začátku trasy NYC (`content/bench/nyc.json`, první úsek) a autopilot ho rozjede na 25 m/s
(boost); `ram.max_flying + 3` aut provozu stojí v pruzích před ním ve třech řadách po 5 m
(`blocking`, bez hlídky). Měří se 6 s od prvního odpalu: `fps_avg`, `frame_ms_p50`,
`frame_ms_p99` (jako výše, bez zahřívání) a `flying_max` (nejvíc letících aut naráz, má dosáhnout
`max_flying`). Rozpočet: `frame_ms_p99` do 1,5 × p99 téže trasy bez scény (D1) a žádný snímek nad
50 ms. Výsledek `route = "ram"`.

## Spuštění
- W: `?bench` (volitelně `&scheme=…`); výsledek se ukáže na konci s tlačítkem Kopírovat.
- F: ladicí panel → Benchmark.
Výsledky se vkládají do `plans/BAKEOFF_REPORT.md`.

## Testy
Oba klienti: trasa NYC se sestaví (5 úseků, délka 3–5 km) a autopilot ji v simulaci bez vykreslování
dojede s `respawns` ≤ 2.
W (v2, `web/test/pragueHills.test.ts`, balíček Prahy): každá pražská trasa vede jen po ponechaných
pozemních hranách, autopilot ji dojede s 0 vyproštěními (`specs/flow.md`), 0 `respawns` a 0 pády do
vody a vystoupá aspoň 20 m (skutečných); test hlásí čas, rychlost min/max, největší sklon pod autem
(herní i skutečný) a počet skoků (`HILLS_REPORT=<soubor>` je zapíše jako JSON).

## Kouřový test mobilního webu (CI)

Plán `Prompts/05-METROPOLE_LAUNCH_PLAN.md` L-S6, jen W. `web/scripts/smoke.ts` (`npm run smoke`)
spustí headless Chromium (Playwright) proti `vite preview` buildu a projde kroky ve dvou mobilních
profilech: **Pixel 8a** 412 × 915, DPR 2,625 a **iPhone 12 mini** 375 × 812, DPR 3, oba
s dotykem. Čísla jsou `smoke` v `content/tuning.yaml`; chování klienta se nemění.

1. Kořenová URL s `?debug` se načte a `#loading` zmizí do `smoke.first_frame_ms`
   (`metro.timing().firstFrameMs` od `performance.timeOrigin`).
2. Úvodní karta (`specs/firstrun.md`), pokud je vidět, se zavře tlačítkem `introGo`.
3. Dotyk: jeden prst tažený o `smoke.drag_px` nahoru a držený `smoke.drive_s`; auto ujede aspoň
   `smoke.min_drive_m` (vzdálenost `metro.drive.car`).
4. Tlačítko telefonu otevře feed; tah nahoru o `smoke.swipe_px` přepne kartu (jiné jméno
   uprostřed feedu) a tah dolů vrátí původní kartu.
5. Přepnutí měst New York → Praha → Tokio (`?city=<id>&debug&nointro`): každé se načte do
   `smoke.first_frame_ms`.
6. Konzole bez chyb (`console.error`, nezachycené výjimky) v celém průchodu; varování nevadí.

Rozpočet `first_frame_ms` je změřený na CI runneru (softwarové WebGL) se zálohou; na telefonu
platí cíle z D1 a M0-A1.

## Demo záběr (v3, jen W)

Plán `Prompts/05-METROPOLE_LAUNCH_PLAN.md` L-S9. `?demo=roadster` je scénovaný záběr pro post
a náhled odkazu; hratelnost ani F se nemění. Čísla a jména jsou `demo` v `content/tuning.yaml`,
trasa `content/bench/<demo.route>.json` (formát tras v2).

- **Parametry:** město `demo.city` (stránka v jiném městě se jednou přenačte s `?city=`), auto
  `demo.car` (i když uložená hra jezdí jiným), pohled `demo.camera`, počasí jasno, bez úvodní karty,
  bez Spolu, bez ladicího HUD (`#perf`, `?debug` se ignoruje). Poslední město se neukládá.
- **Pevný snímek:** svět krokuje `1 / drive.step_hz` za vykreslený snímek, ne podle hodin; dva běhy
  tak dají stejný svět ve stejném demo čase. Po `demo.duration_s` svět stojí.
- **Scéna:** auto stojí na začátku trasy v pravém pruhu (`demo.lane_m` vpravo od osy trasy).
  Tramvaj (`addTram`) stojí na pravé koleji s hlavou v `demo.tram_at_m` a čeká `demo.tram_hold_s`
  jako na zastávce; za ní `demo.queue_cars` aut provozu (`addCar`, pruh 0) s mezerou
  `demo.queue_gap_m`. Provoz a tramvaje nejsou pro auto pevné (jako u autopilota).
- **Pilot** (každý pevný krok, cíl jako autopilot, ale na čáře posunuté o `offset`):
  1. `approach`: pravý pruh, `demo.speed_mps` (boost pod ní).
  2. `pull`: do `demo.pull_m` od konce kolony se čára posouvá do protisměru (−`lane_m`) rychlostí
     `demo.lane_shift_mps`; v `demo.hop_gap_m` od konce kolony **Skok** (`specs/hop.md`).
  3. `air`: bez vstupu až do dopadu.
  4. `pass`: protisměr, dokud zadek auta není `demo.pass_m` před hlavou tramvaje.
  5. `back`: zpět do pravého pruhu, `demo.cruise_mps`.
  6. `stop`: brzdí na nulu do `demo.stop_m` (chtěná rychlost √(2 · `stop_mps2` · zbývající m),
     brzda aspoň `demo.stop_min_brake`).
  7. `done`: stojí na ruční brzdě.
- **Nahrání:** `web/scripts/demo.ts` (`npm run build && npm run demo`) nahraje v headless Chromiu
  na výšku `demo.video_w × demo.video_h` do `run/media/demo_roadster.webm` (mimo git) a snímek na
  šířku `demo.og_w × demo.og_h` v polovině skoku (nebo v `demo.og_at_s`) do `web/public/og.png`.
  `--runs 2` nahraje dvakrát a spadne, když poloha auta v 10. sekundě dema není stejná.
- **Test:** `web/test/demo.test.ts` na balíčku Prahy: kolona stojí, skok, dopad po `hop.air_s`,
  zastavení před koncem a stejná poloha v 10. sekundě ve dvou bězích.

## Verze
- 3 – demo záběr `?demo=roadster` (L-S9), trasa `demo-roadster`, `demo` v `tuning.yaml`.
- 2 – další trasy `<city>-<id>.json`, `oneway`, `?route=<id>` s navigací po trase, panel „Ladění kopců“, test pražských kopců.
- 1 – trasa NYC, autopilot, měření.
