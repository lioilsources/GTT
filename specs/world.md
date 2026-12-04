# Pohled na svět M0 – vytažení budov, kamera shora, den a noc

**version: 1** · P2 (jen kreslení; pravidla, fyzika ani uložení hry se nemění, proto bez vektorů) ·
METROPOLE_PLAN kap. 6 · parita F-003 · čísla `content/tuning.yaml` (`extrusion`, `view_width_m`,
`car_anchor`, `camera`), barvy `design/tokens.json` (`color.world.<day|night>`, `light.<day|night>`,
`color.facade`, `color.props`, `color.car`), text `dayNight`

## Účel
Základní obraz hry z M0: město z balíčku shora, budovy vytažené do výšky, mapa se točí za autem a
hráč si přepne den a noc. Dokument sepisuje, co oba klienti kreslí stejně; podrobnosti mají vlastní
specifikace: reliéf a šikmý pohled `specs/terrain.md`, pohledy `specs/camera.md`, palety měst
`specs/style.md`, mosty a tunely `specs/citypack.md`, provoz `specs/traffic.md`, chodci
`specs/pedestrians.md`, tramvaje `specs/trams.md`, modely památek `specs/models.md`.

## Kamera shora
- Mapa se otáčí, auto míří vždy nahoru a stojí na `car_anchor` (podíl šířky a výšky obrazovky).
  Směr mapy dobíhá směr auta exponenciálně rychlostí `camera.heading_follow_rate`; při couvání
  se nedotáčí.
- Šířka záběru v metrech: cíl `view_width_m.slow + (fast − slow) · k`,
  `k = clamp(v / max(speed_mps.top_default, 1), 0, 1)`; šířka cíl dobíhá exponenciálně rychlostí
  `camera.zoom_follow_rate`.
  Teleport (metro, vyproštění, přepnutí města) kameru srovná okamžitě (`snap`).
- Výška kamery a promítání: `specs/terrain.md` „Jednotná zobrazená výška a kamera shora“
  (`H = camera.topdown.height_m`); pohled Výš `specs/camera.md`.

## Vytažení budov (2,5D)
- Měřítko vytažení budovy výšky `h` (m): `h_eff = h` pro `h ≤ knee_m`, jinak
  `knee_m + (h − knee_m)^exp`; `s = min(1 + k · h_eff, max_scale)` (`extrusion`).
- Zobrazená výška = `H · (1 − 1 / s)`, `H = 1 / extrusion.k` (rovná se `camera.topdown.height_m`,
  obojí 250 m; změna jednoho čísla bez druhého je chyba). Kamera ve výšce `H` nad zemí tak budovu promítne přesně jako
  vzorec `p' = VP + (p − VP) · s` z plánu (kap. 6.2): W staví sítě v této výšce, F promítá body.
  Spodní hrana části budovy (`minHeight > 0,5 m`) leží ve zobrazené výšce `minHeight`; části se
  kreslí jako hranoly na sobě.
- **Stěny:** barva fasády `facades[seed mod len]` (památka `landmark`), odstín podle světové strany
  `ambient + (1 − ambient) · max(0, n · slunce)`, kde `n` je vnější normála stěny a slunce
  `(sunX, sunY)` z `light.<day|night>`, krát jitter budovy `0,94 + ((seed >> 8) & 255) / 255 · 0,12`.
  Na stěně je textura oken (u podél stěny, v podle výšky), barva vrcholu se jí násobí.
- **Střecha:** předtriangulovaný půdorys v zobrazené výšce, barva fasády × `roofLight` × jitter
  (ve stylu A podle `specs/style.md` v2).
- Pořadí kreslení shora podle plánu kap. 6.3 (země, voda a parky; silnice a značení; tunel jen
  s hráčem v něm; stíny, mobiliář, chodci a vozidla ve vrstvě 0; budovy; mosty a vozidla na nich;
  popisky a HUD). W kreslí s hloubkovým bufferem, F řadí budovy od nejvzdálenější vůči VP; obraz
  musí odpovídat tomuto pořadí, ne konkrétní technice.

## Den a noc
- Kulaté tlačítko v HUD (`dayNight`, W `btn-night`) přepíná den ↔ noc okamžitě, bez přechodu.
  Stav je nastavení hry `settings.night` (`specs/save.md`); výchozí je den.
- **Den:** paleta města (`specs/style.md`), světla `light.day`.
- **Noc:** paleta `color.world.night`, světla `light.night`; skin města, risograf, vržené stíny a
  zebry se nekreslí (`specs/style.md` „Hraniční případy“), textury povrchů slábnou
  (`surface.night_scale`).
  - Fasády: noční textura (`color.facade.night`): stěna `wall`, okna `dark`, část oken svítí
    (`litA`…`litB`); vzor oken je stálý (seedovaný), nebliká. Modely památek noční role a textury
    (`specs/models.md`).
  - Lampy (mobiliář, ne poražené): kruh záře `color.props.lampGlow` o poloměru 10× poloměr lampy.
  - Auto hráče: kužel světel `color.car.headlightCone` před autem, lichoběžník s rohy
    (hl, ±0,6 hw) a (hl + 14 hw, ±4 hw) v souřadnicích auta (hl, hw = poloviční délka a šířka);
    světla auta `headlightNight` (ve dne `headlightDay`). Skútr a kolo (`specs/cars.md`) kužel
    nemají; za výskoku (`specs/hop.md`) a při skoku z hrany s mezerou nad zemí ≥ 0,05 m
    (`specs/terrain.md` „Skok“, jen s reliéfem) kužel není.
  - Provoz: sprity se světly celé (ve dne jen zadní při brzdění, `specs/art.md`), hustota ×
    `traffic.night_factor` (`specs/traffic.md`); chodci strop a hustota × `pedestrians.night_factor`
    (`specs/pedestrians.md`); tramvaje svítí okny `color.trams.windowLit` (`specs/trams.md`).
  - Šikmé pohledy: obloha a mlha noční barvou (`specs/terrain.md`).
- Přepnutí den ↔ noc přestaví geometrii v nové paletě; poloha, jízda a provoz běží beze změny.

## Testy
- W: `web/test/world.test.ts` – měřítko vytažení a zobrazená výška (koleno, strop `max_scale`),
  odstín stěn podle strany a jitter, noční paleta a světla, kužel světel, záře lamp jen v noci,
  noční faktor provozu a chodců.
- F: `packages/world_engine/test/world_engine_test.dart` (extruze), `relief_test.dart` (promítání),
  `palette_test.dart` (noční paleta), `view3d_test.dart` (zobrazená výška ve 3D);
  `app/test/world_view_test.dart` – kužel světel a záře lamp jen v noci.

## Hraniční případy
- Budova nižší než `knee_m` roste lineárně; věž nad `max_scale` se dál nezvětšuje.
- Neznámé město: den `color.world.day`, noc `color.world.night`.

## Verze
- 1 – sepsání stavu M0 obou klientů (F-003): kamera shora, vytažení budov, den a noc.
