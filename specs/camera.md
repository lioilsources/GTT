# Pohledy kamery – shora, výš, za autem, z kokpitu

**version: 5** · P2 (jen prezentace; pravidla, fyzika ani uložení hry se nemění, proto bez vektorů) ·
dogfooding 2026-12 (v2: 3D pohledy i ve F, fáze T4; v3: kokpit s horizontem pod středem, stromy v 3D; v5: za autem na šířku s horizontem v obraze) · parita F-096, F-074 · čísla `content/tuning.yaml` → `camera`, texty `i18n/` (`camera*`)

## Účel
Hráč si vybere, odkud se dívá: zblízka shora (výchozí), shora z větší výšky (vidí širší kus
města), šikmo za autem (3D) nebo z místa řidiče. Pohled mění jen kreslení; jízda, provoz, minihry
a uložení hry běží stejně.

## Pohledy
| id | Název (`i18n`) | Klient | Popis |
|---|---|---|---|
| `topdown` | `cameraTopdown` | F, W | kamera shora (`specs/terrain.md` „Jednotná zobrazená výška a kamera shora“), výchozí (K1 = A) |
| `high` | `cameraHigh` | F, W | kamera shora, šířka pohledu `× camera.high.view_scale` |
| `chase` | `cameraChase` | F, W | šikmý pohled za autem (`specs/terrain.md` „Šikmý pohled“, „Upřesnění T2“) |
| `cockpit` | `cameraCockpit` | F, W | první osoba z místa řidiče |

F kreslí 3D pohledy od v2 (fáze T4, `Prompts/02-METROPOLE_TERRAIN_PLAN.md` 7.3), viz „Klient F (3D)“.

### Výš (`high`)
- Stejná kamera shora, jen šířka pohledu je `view_scale`× větší: cíl zoomu podle rychlosti
  `view_width_m.slow + (fast − slow) · k` i `snap` se násobí `view_scale`. Výška kamery `H`,
  extruze budov a promítání reliéfu se nemění (budovy se nakloní stejně jako zblízka, jen jsou menší).
- Přepnutí mezi `topdown` a `high` není skok: šířka pohledu doplyne rychlostí `camera.zoom_follow_rate`.
- Všechno, co se počítá ze šířky pohledu (poloměr viditelnosti pro chodce a provoz, velikost ikon
  a popisků v pixelech na metr), se přepočítá samo. Streamování chunků se nemění: okno
  `streaming` (3 chunky vpřed, 1 vzad a do stran) pokryje i nejširší pohled
  (`view_width_m.fast × view_scale` = 221 m na šířku, na výšku ~490 m, z toho ~350 m před autem).

### Za autem (`chase`) na šířku (v5)
- Když je obrazovka širší než vyšší (`w > h`), platí místo `distance_m`, `height_m`, `look_ahead_m`
  a `fov_deg` hodnoty `distance_landscape_m`, `height_landscape_m`, `look_ahead_landscape_m`
  a `fov_landscape_deg` (zorný úhel dál platí pro kratší stranu, tedy svisle). Ostatní pravidla
  (`specs/terrain.md` „Upřesnění T2“: vyhlazení, zem pod kamerou, oddálení, třes, zprůhlednění) a pohled
  páčkou se nemění. Na výšku zůstává všechno jako dřív.
- Horizont na rovině leží v horní třetině obrazu (25–35 % výšky od horního okraje) a auto pod středem
  (70–85 %), takže je bez pravé páčky vidět silnice daleko před autem i obloha.
- *Proč v5 (dogfooding 0.4.0):* na šířku platil úhel 40° svisle a kamera mířila 26,6° dolů, horní okraj
  obrazu tak končil 6,6° pod horizontem a hráč musel držet pravou páčku nahoře, aby viděl před sebe.

### Z kokpitu (`cockpit`)
- **Oko:** `forward_m` před středem auta ve směru vyhlazeného směru kamery (`camera.heading_follow_rate`
  jako shora; při couvání se nedotáčí), ve výšce `z_auta + eye_height_m`, kde `z_auta` je výška
  vozovky pod autem včetně skoku (terén, `specs/terrain.md`) a výskoku (`specs/hop.md`, bez rotace).
  Oddálení na hraně a třes při dopadu (`specs/terrain.md`) kokpit nemá, oko je pevně v autě.
- **Směr (v3):** vodorovně ve směru kamery, bez sklonu, takže svislé hrany budov zůstanou svislé.
  Horizont leží ve `horizon_frac` výšky obrazovky od horního okraje: promítání je posunuté mimo osu
  (jako kotva auta shora, DUALSTACK 6.2), kamera se nenaklání. Ulice s budovami a obloha tak zaberou
  horních `horizon_frac` obrazu, vozovka jen zbytek a začíná až pár metrů před autem.
- **Zorný úhel (v3):** `fov_deg` vodorovně na výšku (`w ≤ h`), `fov_landscape_deg` vodorovně na šířku.
  Přední rovina ořezu `near_m`; auto nevjede do budovy, takže se vnitřky budov neukážou.
- *Proč v3:* ve v2 platil `fov_deg` pro kratší stranu (na šířku tedy svisle 66°, vodorovně ~98°) a
  kamera byla skloněná o 6° dolů. Na šířku tak dolních ~60 % obrazu zabrala vozovka těsně před autem.
- **Auto hráče se nekreslí** (karoserie, obrázek, stín, světla). Ostatní auta, chodci a stromy ano.
- **Blízko a daleko:** jako `chase`, jen hranice detailu je `near_world_m` (místo 300 m); dál
  prstenec `lod/`, mlha a obloha. Zprůhlednění budov mezi kamerou a autem se nepoužívá.
- **Stromy u oka:** viz „Stromy v 3D pohledech“.
- **Překryvy:** popisky, ikony, trasa GPS, jmenovky Spolu a šipky se promítají jako u `chase`
  (bod dál než hranice detailu nebo za okem se nekreslí). Šipky na okraji (Spolu, sraz) míří od
  kotvy auta na obrazovce podle směru kamery; dopředu je nahoru jako shora.

### Stromy v 3D pohledech (v3, `chase` i `cockpit`, F i W)
Shora se strom kreslí dál jako tečka kmene a placatá koruna ve výšce stromu (`specs/nature.md`). V 3D
pohledech (`specs/terrain.md` „Upřesnění T2“: kmeny do 150 m od auta):
- **Kmen:** čtyřboký sloupek o poloměru `nature.trunk_draw_radius_m` (jen kreslení; náraz dál počítá
  s `nature.trunk_radius_m`, `specs/flow.md`) od země do spodku koruny + 0,5 m.
- **Koruna:** dvojitý jehlan o 6 stranách. Spodek je v 35 % zobrazené výšky stromu, vrchol v
  zobrazené výšce, nejširší místo (poloměr `crown_r` velikosti) leží ve 45 % mezi spodkem a vrcholem.
  Zprůhlednění korun u auta (`nature.crown_fade`) a zatřesení po nárazu platí dál.
- **U oka:** kmen stromu, jehož střed je vodorovně blíž než `camera.tree_clear_m` k oku kamery, se
  nekreslí. Stromy jsou měkké (`specs/flow.md`), auto jimi projede a oko kokpitu by jinak bylo uvnitř
  kmene; koruna nad hlavou zůstává.
- *Proč v3:* W kreslil kmen 1,6 m široký až k placaté koruně ve výšce stromu, takže z kokpitu
  vypadaly stromy podél nábřeží jako obří hnědé sloupy.

## Klient F (3D)
F nemá v Flame hloubkový buffer, 3D pohledy proto kreslí přes Flutter GPU (Impeller) do vlastní
textury s hloubkovým bufferem a obrázek vloží pod HUD; shora se kreslí dál canvasem jako dosud.
- **Dostupnost:** Flutter GPU se zapíná v manifestech aplikace (`FLTEnableFlutterGPU` v Info.plist
  iOS/macOS, `io.flutter.embedding.android.EnableFlutterGPU` v AndroidManifest). Když kontext GPU
  nebo knihovna shaderů nejde vytvořit (Android bez Impelleru/Vulkanu, testy), cyklus je
  `topdown ↔ high`, Nastavení ukazuje jen tyto dva řádky a uložený 3D pohled se kreslí shora.
- **Scéna:** stejná jako ve W (`specs/terrain.md` „Šikmý pohled“, „Upřesnění T2“): terén se stínováním,
  zem, zeleň a voda, silnice, mosty a estakády ve skutečné výšce (hloubkový buffer, proto bez
  artefaktů řazení), budovy jako hmoty od `base_z` do zobrazené výšky, stromy (kmen a koruna do 150 m),
  auta provozu, policie, zaparkovaná a duchové Spolu jako tvary (`specs/cars3d.md`), tramvaje jako kvádry, chodci jako sloupky,
  obloha, mlha a prstenec `lod/`. Stromy podle „Stromy v 3D pohledech“. Zprůhlednění budov mezi kamerou a autem jako W (rastr 4 × 4,
  pokrytí 0,3). Načtený chunk se zblízka kreslí do 300 m (kokpit `near_world_m`).
- **Značky na zemi:** všechno, co se shora kreslí do světa (trasa GPS, zóny miniher, kroužky budek a
  obchodů, smyky, sloupky zón, semafory, zastávky), se kreslí do průhledné textury shora kolem auta
  a ta se v 3D promítne na zem (vozovku) pod auty. Textura se překreslí, když se auto posune o
  40 m nebo po 1 s (rasterizace stojí pár ms); co se hýbe (duchové Spolu a jejich kroužky), je 3D,
  kolejnice jsou pruhy na zemi.
- **Překryvy:** body se promítají kamerou (`CameraRig.toScreen`); bod za okem nebo dál než hranice
  detailu leží mimo obrazovku ve směru, kam by mířil shora, takže šipky na okraji fungují beze změny.
- **Výkon:** rozpočet jako shora (snímek p99 ≤ 8,3 ms v profile buildu); když ho 3D pohled nedrží,
  F zkrátí jen v 3D pohledech dohled (hranici detailu, prstenec).

## Přepínání
- Pořadí v cyklu: `topdown → high → chase → cockpit → topdown` v obou klientech (F bez Flutter GPU:
  `topdown ↔ high`, viz „Klient F (3D)“).
- **Předchozí pohled** (v4): stejný cyklus pozpátku; kříž ↓ na ovladači (`specs/gamepad.md`), kříž ↑
  = další. Přepnutí ovladačem ukáže krátký toast se jménem pohledu (`camera*`, `nav.toast_s`),
  protože HUD může být skrytý.
- **Kulaté tlačítko v HUD** (W: dosavadní `btn-camera`, F: nové kulaté tlačítko vedle ostatních)
  přepne na další pohled; ikona ukazuje aktuální pohled, popisek (`title`, F `tooltip`) název dalšího.
- **Dvojí klepnutí dvěma prsty** (W, `specs/terrain.md`) a **klávesa C** (W, klávesnice) = další pohled.
- **Aplikace Nastavení** v telefonu: řádek pro každý pohled klienta, zvolený má ✓.
- Přepnutí za jízdy je okamžité (`high` doplyne šířkou pohledu).

## Pohled páčkou (v4)
Pravá páčka ovladače (`specs/gamepad.md`, výstup `rx, ry` v promile po mrtvé zóně) natáčí nebo posouvá
pohled. Je to jen prezentace; jízda, provoz ani streamování se nemění. Čísla `gamepad.look`.

| Pohled | Osa X | Osa Y | Pohled dozadu (R3 držet) |
|---|---|---|---|
| `chase` | natočení kamery kolem auta, cíl `rx/1000 · yaw_max_deg.chase` | sklon kamery o `ry/1000 · pitch_max_deg` (nahoru = víc nad obzor) | natočení 180° |
| `cockpit` | natočení pohledu, cíl `rx/1000 · yaw_max_deg.cockpit` | posun horizontu o `ry/1000 · horizon_shift` výšky obrazovky (promítání mimo osu, kamera se nenaklání, svislé hrany zůstanou svislé; nahoru = horizont níž) | natočení 180° |
| `topdown`, `high` | posun výřezu do strany o `rx/1000 · pan_frac` šířky pohledu | posun výřezu dopředu o `ry/1000 · pan_frac` šířky pohledu | výřez za auto (`−pan_frac`) |

- Nastavení `invertY` (`specs/gamepad.md`, výchozí vypnuto) obrátí znaménko `ry`.
- Pohled dozadu má přednost před osou X (v `topdown`, `high` před osou Y).
- Skutečný pohled `p` (úhel, sklon, posun) jde k cíli `c` exponenciálně: `p += (c − p) · (1 − e^(−k·dt))`,
  `k = look.follow_rate`, když je páčka mimo mrtvou zónu nebo se drží R3, jinak `look.return_rate`
  (cíl 0: po puštění se pohled sám vrátí). Natočení mezi 120° a 180° jde kratší cestou.
- **Srovnání:** při otevření překryvu (`specs/pause.md`), teleportu a přepnutí pohledu je pohled
  okamžitě nulový.
- Popisky, ikony, šipky a jmenovky se promítají přes kameru (`CameraRig.toScreen` ve F, kamera W),
  natočení tedy přeberou samy; šipky na okraji míří podle skutečného natočení.
- **Streamování:** okno `streaming` (3 chunky vpřed, 1 vzad, 1 do stran, `keep` 3) se nemění. Chunky
  projeté v posledních 3 chuncích zůstávají načtené, takže pohled dozadu za jízdy kreslí načtené
  město; těsně po startu nebo teleportu může být za autem v dálce vidět okraj (prstenec `lod/` a
  mlha ho kryjí). Posun výřezu shora nejvýš `pan_frac` · 221 m ≈ 77 m nepřekročí ani boční chunk.
  Klient to ověří snímkem; rozpočet snímku se nesmí zhoršit.

## Uložení volby
Volba je nastavení zařízení, ne hry: uložení hry (`specs/save.md`, P0) se nemění.
- W: `localStorage` `metro:camera` = id pohledu (dosud `topdown` / `chase`, nově i `high`, `cockpit`);
  neznámá hodnota = `topdown`. Ladění `?camera=<id>`.
- F: soubor `camera.json` v dokumentech aplikace, `{"mode": "<id>"}` (všechna čtyři id); chybí, nejde
  přečíst nebo neznámé id = `topdown`. Zařízení bez Flutter GPU uložené `chase` / `cockpit` kreslí shora.

## Dopady na ostatní moduly
- **Foťák** (`specs/photo.md`) a skupinová fotka (`specs/coop.md`): záběr se kreslí shora (3D pohledy
  čekají jako dosud u `chase`); šířka záběru je daná v metrech, takže `high` ji neovlivní. Návrat po
  záběru doplyne do pohledu, ze kterého hráč přišel.
- **Minihry na motoru:** drift (`specs/minigames/drift.md`) kreslí zónu v 3D pohledech jako kruh na zemi
  promítnutý kamerou (48 bodů), shora jako dosud. Sprint a taxi promítají body jako dosud.
- **Mapa v telefonu**, **pauza** (`specs/pause.md`) a karty: beze změny (mapa má vlastní pohled shora).
- **Výkon:** rozpočet je 120 Hz (snímek p99 ≤ 8,3 ms na `?bench`, Chrome s GPU); `high` kreslí víc
  chunků najednou, `cockpit` stejný prstenec jako `chase`.

## Hraniční případy
- Tunel v kokpitu: tmavá vrstva tunelu leží jako u `chase` pod okem.
- Teleport (metro, vyproštění, přesun města): kamera se srovná (`snap`) i s `view_scale`.
- Otevřený telefon, pauza: pohled zůstává.

## Změny verzí
- v5: pohled za autem má na šířku vlastní vzdálenost, výšku, cíl a zorný úhel (horizont v obraze).
- v4: pohled pravou páčkou ovladače (natočení, sklon, posun horizontu, posun výřezu, pohled dozadu),
  předchozí pohled, toast při přepnutí ovladačem.
- v3: kokpit bez sklonu s horizontem ve `horizon_frac` (posun promítání), zorný úhel vodorovně
  (`fov_deg` na výšku, `fov_landscape_deg` na šířku); stromy v 3D pohledech jako sloupek a dvojitý
  jehlan v obou klientech, tenčí kmen (`trunk_draw_radius_m`), kmen u oka se nekreslí.
- v2: 3D pohledy i ve F (Flutter GPU).
