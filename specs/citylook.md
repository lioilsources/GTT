# Tvář města: ovzduší a světlo

**version: 7** · P2 (jen kreslení; pravidla, fyzika ani uložení hry se nemění, proto bez vektorů) ·
plán `Prompts/11-METROPOLE_CITYLOOK_PLAN.md` (T1–T15) · parita F-238 (ovzduší a světlo, v1),
F-239 (noc, v2), F-240 (podnebí, v2), F-241 (fasády, v3), F-242 (zeleň, v4), F-243 (střechy, v5),
F-249 (život ve vzduchu, v6), F-250 (detaily ulice, v7)

## Účel
Každé město má mít vlastní pocit, ne jen vlastní památky. Styly a palety `specs/style.md` zůstávají
základem, tvář města je další vrstva nad nimi. Verze 1 je **ovzduší a světlo**: barva oblohy, opar
v dálce, závoj přes obraz, kontrast stěn, barva slunce a délka stínů. Fasády, střechy, noc, podnebí,
zeleň a detaily ulice přijdou ve vyšších verzích (`plans/M29_TVAR_MESTA.md`).

Čísla `content/tuning.yaml` → `look`, barvy `design/tokens.json` → `color.city.<id>`:
`skyZenith`, `skyHorizon`, `haze`, `sun`.

## Kdy platí
- Jen ve **dne**, když `look.enabled` a `look.air.enabled` a město je v `look.air.haze_k` a má
  všechny čtyři barvy. Jinak přesně dnešní obraz (`color.world.sky`, `light.day`,
  `style.shadow_ratio`, bez závoje). Noc má vlastní pravidla („Noc“ níže).
- `h = look.air.haze_k.<id>` (0–1) říká, jak hustý vzduch město má.

## Obloha a opar (3D pohledy)
- **Obloha:** přechod `skyHorizon` → `skyZenith` místo `color.world.sky`. Těsně nad obzorem
  přechází z barvy `haze`, aby zamlžená dálka splynula s nebem: W `mix(haze, skyHorizon,
  smoothstep(0; 0,08; výška směru))`, F tři zastávky přechodu (zenit; `skyHorizon` v 88 % výšky
  k obzoru; `haze` na obzoru).
- **Opar:** podíl barvy `haze` je `clamp((d − z) / (k − z); 0; 1)²`, kde `d` je vzdálenost od oka,
  začátek `z = lerp(500, near_start_m, h)` a konec `k = lerp(1500, near_end_m, h)` metrů. Platí
  **pro celý svět**: budovy, silnice, auta, stromy, vodu i vzdálený prstenec. `h = 0` je dnešní mlha.
  Vzdálené siluety a lanovky mají dál vlastní opar (`specs/models.md`), jen barvou `haze`.
- Úroveň kvality s `haze: false` (`specs/quality.md`, jen pojistka CPU) nechá na blízkém světě
  a prstenci dnešní vzdálenosti 500 a 1500 m, barvy zůstávají.

## Závoj (všechny pohledy, i shora)
Přes svět a auta, pod HUD, v témže průchodu jako mlha počasí (`specs/weather.md`), která jde přes něj.
Barva `haze`, krytí `a = h × (tint + veil × smoothstep(veil_inner; 1; r))`, `r` = vzdálenost od středu
obrazovky ÷ polovina úhlopříčky. Největší krytí drží voda a parky dobře poznat (`specs/nature.md`).
V tunelu závoj není. Déšť a mlha z počasí ho nemění.

## Světlo
- `ambient` = `look.air.ambient.<id>` místo `light.day.ambient`: nízké = tvrdé světlo a kontrast
  (Sydney, Mexico City), vysoké = zataženo (Londýn).
- **Barva slunce** `sun` (po složkách) násobí jen osvětlenou část stěny a střechu běžných budov:
  stěna `barva × (ambient + (1 − ambient) · max(0, n · slunce) · sun)`, střecha `barva × sun` (k tomu
  `roofLight` a jitter jako dosud). Platí i pro hmoty vzdáleného prstence. Památky a jejich modely
  berou `ambient`, ale ne barvu slunce: jejich materiály mají vlastní barvy.
- **Délka stínů** = `look.air.shadow_ratio.<id>` místo `style.shadow_ratio`; strop `shadow_max_m` platí.
- **Směr slunce se nemění** (azimut 315° je upečený ve stínování terénu a střech).

## Noc (v2)
Platí v noci, když `look.enabled` a `look.night.enabled` a město je v `look.night.lit` a má barvy
`color.city.<id>.{nightTint, nightLitA, nightLitB, nightLamp, neon}`. Jinak společná noc.
- **Nádech:** barvy `color.world.night` (včetně fasád, `land`, vody) a noční oblohy × `nightTint` po složkách.
- **Okna:** noční textura oken svítí podílem `lit` (z 16 oken textury nejbližší celé číslo) v barvách od
  `nightLitA` do `nightLitB`. Vzor je stálý, mezi klienty se nemusí shodovat.
- **Lampy:** záře barvou `nightLamp` místo `color.props.lampGlow`.
- **Neon:** budova (ne památka ani model) nižší než `neon_max_h_m` s `((wall_seed >> 24) & 255) / 256 <
  neon_share` má podél koruny svítící pás barvy `neon[wall_seed mod počet]`: na střeše dovnitř a na
  stěně dolů, obojí široké `neon_edge_m`. Bez textu a bez blikání. Barva svítí naplno, bez osvětlení stěny.
- **Vzdálené domy** prstence jsou v noci × `color.facade.night.wall` jako blízké stěny, aby nesvítily.
- Závoj a opar z v1 v noci nejsou.

## Podnebí (v2)
Pravidla P0 (`specs/weather.md`) a vektory se nemění: druhy zůstávají `clear`, `rain`, `fog`, liší se jen jejich váhy a
**vzhled**. Přilnavost za deště platí pro každý vzhled stejně.
- **Déšť** kreslí `weather.rain_skins.<weather.rain_skin.<id>>` (`drops`, `len_px`, `width_px`,
  `speed_px_s`, `angle_deg`; `wet` = ztmavení vozovky): `rain`, `drizzle`
  (mrholení), `downpour` (lijavec), `snow` (padající vločky barvou `color.weather.snow`, vozovka se
  neztmaví, sníh na zemi neleží).
- **Mlha** má barvu podle `weather.fog_skin.<id>`: `fog` → `color.weather.fog`, `sea`, `smog`, `dust`,
  `haze` → `fogSea`, `fogSmog`, `fogDust`, `fogHaze`. Krytí stejné.
- **Toast** podle vzhledu: `weatherRain|Drizzle|Downpour|Snow`, `weatherFog|Sea|Smog|Dust|Haze`. Sníh
  má v HUD vlastní ikonu vločky, ostatní dosavadní ikony.
- Město s vahami, kde je nenulové jen `clear`, zůstává po celou dobu jasné (zatím žádné).

## Fasády (v3)
Malované fasády města místo společné mřížky oken. Platí ve dne i v noci, když `look.enabled` a
`look.facade.enabled` a balíček má `assets/cities/<id>/facade/{layout.json, day.webp, night.webp}`.
Jinak (i než se načtou) kreslí klient dosavadní texturu oken.
- **Atlas** vyrábí `tools/art/facade_atlas.py` z `content/looks.yaml`, palety a vybraných obrázků
  (`tools/art/facades_pick.json`). Je to jedna textura: vodorovně se opakuje
  (`u` = délka po stěně), svisle leží nad sebou **pruhy** s 8 px okrajem. Barva zdi je už namalovaná,
  barva vrcholu nese jen osvětlení (`ambient`, slunce města, jitter), v noci jen jitter.
- **`layout.json`** (`version` 1): `width`, `height` (px), `plain` (pruh, kde levá polovina je bílá: střechy,
  atiky, neon; pravá polovina je v noci tmavá stěna) a `archetypes[]`: `id`, `classes`, `weight`, `districts`,
  `tileM` (délka celé šířky v metrech), `bays` (polí na šířku), `bodyM`, `groundM`, `crownM` a `variants[]` =
  barvy, každá s pruhy `body`, `ground`, `crown` jako `[v0, v1]` v px shora.
- **Výběr** (čistá funkce, oba klienti stejně, `web/test/facades.test.ts` a `facades_test.dart` mají stejné příklady):
  `a` = plocha vnějšího prstence, `h` = výška. Třída `hall`, když `a ≥ hall_area_m2` a `h ≤ hall_max_h_m`,
  jinak `low` (`h < low_m`), `high` (`h ≥ high_m`), `mid`. Kandidáti = archetypy s touto třídou, jejichž `districts`
  je prázdné nebo obsahuje čtvrť středu půdorysu (`manifest.districts`); bez kandidátů všechny archetypy bez
  čtvrti, jinak první. Los `r = ((seed >> 24) & 255) · Σ váhy / 256` jde kandidáty popořadě. Barva =
  `variants[seed mod počet]`. Stejně se vybere i památka bez modelu.
- **Stěna** odshora: koruna `crownM`, tělo, přízemí `groundM` (jen část stojící na zemi, `min_height ≤ 0,5`).
  Stěna nižší než `groundM + crownM + bodyM / 2` má jen tělo. Tělo se opakuje `max(1, round(výška / bodyM))`×
  a roztáhne se na celý počet. Hranice pruhů leží na zobrazené výšce ve stejném poměru jako na skutečné.
- **Vodorovně:** pole široké `tileM / bays`. Stěna dlouhá aspoň `snap_min` pole má celý počet polí
  `max(1, round(délka / pole))` a začíná polem `(seed >> 16) & 3`; kratší (oblouky, zkosení) navazuje podle délky.
- Modely památek, jejich střešní plány a vzdálený prstenec se nemění.
- Vzory v noci: svítí `look.night.lit` polí těla, vybraných při výrobě atlasu.

## Zeleň (v4)
Tvary stromů po městech, když `look.enabled` a `look.trees.enabled`; jinak všude dnešní koruna (`round`).
Mění se jen kresba: poloha, poloměr koruny pro hru (`crown_r`), průhlednost u auta i náraz zůstávají.
- **Losování:** `p = ((jitter · 37 + velikost · 11) mod 64) · 100 / 64` jde podíly `look.trees.shapes.<id>` v pořadí
  `round, palm, umbrella, column, conifer, wide, blossom`. Kmen je světlý (`color.green.trunkPale`), když
  `((jitter · 29 + 7) mod 64) · 100 / 64 < pale_trunk.<id>`. Strom tak vypadá pořád stejně.
- **Koruna** je rotační těleso o 6 stranách: spodek, nejširší místo a vrchol v podílech zobrazené výšky
  stromu, poloměr v podílech `crown_r`:

| tvar | spodek | nejširší | poloměr | vrchol | shora |
|---|---|---|---|---|---|
| `round`, `blossom` | 0,35 | 0,6425 | 1 | 1 | dnešní kruh |
| `umbrella` (pinie) | 0,78 | 0,86 | 1,1 | 1 | kruh × 1,1 |
| `column` (cypřiš, topol) | 0,08 | 0,35 | 0,38 | 1,15 | kruh × 0,38 |
| `conifer` | 0,12 | 0,2 | 0,72 | 1,15 | osmicípá hvězda × 0,72 |
| `wide` (banyán, fíkovník) | 0,35 | 0,6 | 1,2 | 0,85 | kruh × 1,2 |
| `palm` | – | – | 0,85 | 1 | sedm listů |

- **Palma:** kmen do 0,96 výšky, 7 listů od vrcholu ke špičkám ve výšce 0,8 a vzdálenosti 0,85 `crown_r`,
  list je kosočtverec široký 0,22 `crown_r`. Shora tatáž hvězda listů v rovině koruny.
- **Barvy:** `color.green.crown`, město smí mít vlastní `color.city.<id>.crown` (Sydney šedozelená); `blossom`
  barvou `color.city.<id>.blossom`, nejvýš 20 % stromů města (rozhodnutí Ol1na 24. 12.). Plochy zeleně se nemění.
  V noci mají všechny koruny barvu nočního parku jako dosud.

## Střechy (v5)
Malované střechy, když se kreslí fasády města (atlas je načtený), `look.roof.enabled` a `layout.json` má
`roofs`. Jinak dosavadní barva `roof` s mapou detailu. Památky a modely se nemění.
- **V atlasu** jsou pruhy materiálů (`roofs[]`: `id`, `classes`, `weight`, `districts`, `ridge`, `tileM` = délka
  šířky atlasu v metrech, `stripM` = výška pruhu v metrech, `strip`, `items` = váhy vybavení) a obrázky vybavení
  shora s průhledností (`items`: `id` → `u0, u1` v podílech šířky, `strip`, `w`, `h` v metrech).
- **Výběr** jako u fasád (třída, čtvrť, vážený los), ale los bere bity 16–23 `seed`.
- **Osa střechy** = směr nejdelší strany vnějšího prstence; je-li půdorys v této ose kratší než napříč, osy se
  prohodí. `p` = metry podél od okraje, `q` = metry napříč od středu.
- **Hřeben** má střecha s `ridge: true`, bez dvorů, s plochou ≥ `ridge_fill` × plocha opsaného obdélníku a šířkou
  nejvýš `ridge_max_m`. Strana přivrácená slunci × `ridge_light`, druhá × `ridge_dark`. Atiku nemá.
- **Kresba:** střešní trojúhelníky se rozříznou na pásy široké `stripM` (se hřebenem od hřebene na obě strany,
  jinak od okraje) a u hřebene podle něj; `u = p / tileM`, `v` v pruhu podle polohy v pásu. Šířka přes `wide_m`:
  materiál dvakrát větší. Barva vrcholu = světlo střechy (slunce města, jitter), mapa detailu se nepoužije.
- **Vybavení** jen na střechách bez hřebene: počet `min(items_building, ⌊plocha / item_area_m2⌋)`, na chunk
  nejvýš `items_chunk`. Generátor `s = (s · 1664525 + 1013904223) mod 2³²`, začíná `seed`, číslo 0–1 = `s / 2³²`. Na kus se
  berou čtyři čísla: druh podle vah, `p`, `q` v opsaném obdélníku, natočení po 90°. Kus, jehož kruh opsaný
  (+ `inset_m`) přesahuje půdorys nebo se kryje s jiným, se vynechá; pokusů je
  trojnásobek počtu. Úroveň kvality bez textur povrchů kreslí střechy
  bez vybavení.
- V noci noční atlas (ztmavené).

## Život ve vzduchu (v6)
Ptáci, plátky květů, pára z kanálů, sprška vln a třpyt na vodě. Jen kresba: nic nekoliduje, nic se neukládá.
Platí, když `look.enabled`, `look.life.enabled`, auto není v tunelu a úroveň kvality má `life`. Čísla `look.life`,
barvy `color.life`. Město, které v mapě druhu chybí, ho nemá.
- **Jen za jasna:** síla `1 − (déšť + mlha) / clear_min`, omezená na 0–1, násobí krytí všeho. Při 0 se nic nepočítá.
- **Strop** `max` kusů v okruhu `radius_m`, plní se v pořadí ptáci, pára, sprška, plátky, třpyt.
- Poloha je **čistá funkce** času hry, místa a náhody z místa. Pauza tedy vše zastaví a nic se neukládá mezi snímky.
  Klienti se v přesné poloze nemusí shodovat.
- **Ptáci** (jen ve dne): svět je rozdělený na čtverce `bird_cell_m`; čtverec má skupinu s pravděpodobností města.
  `gulls` (racci, bílí) plachtí po protáhlé osmičce, `kites` (káně, tmavé) krouží po kružnici s křídly v klidu,
  `pigeons` (holubi) letí v hejnu `flock` kusů po elipse. Výška `bird_z_m` nad terénem i nad autem (mosty), rozpětí `bird_span_m`.
- **Plátky** padají z kvetoucích stromů („Zeleň“, tvar `blossom`) do `petal_radius_m` od auta: `petals` na strom,
  od koruny k zemi za `petal_fall_s`, s kýváním do stran.
- **Pára** stoupá z poklopů (v7 „Poklop“): `steam_puffs` měkkých obláčků do výšky `steam_h_m`, rostou a mizí. I v noci.
- **Sprška:** místa po `spray_step_m` na hlavních a rušných ulicích, kde je `6 m` za okrajem koridoru moře
  (`WATER_SEA`). Vlna se přes zeď přelije jednou za `spray_period_s`, vystříkne do `spray_h_m` a padá do vozovky. I v noci.
- **Třpyt** (jen ve dne): body mřížky `glitter_cell_m` na moři, řece a jezeře blikají krátkými hvězdičkami.

## Detaily ulice (v7)
Dráty, praporky, tabule, markýzy, slunečníky, čára u obrubníku, kanálky, promenáda a oblečení chodců. Jen kresba,
auto jimi projede. Platí, když `look.enabled`, `look.details.enabled` a úroveň kvality má `details`; přepnutí kvality
geometrii nestaví znovu, jen ji skryje. Čísla `look.details`, barvy `color.details`. Vše je stálá geometrie chunku.
- **Ulice:** jen `kept` hrany celé ve vrstvě 0, ne tunel, most, schody ani tepna. `half` = polovina koridoru,
  `carr = half − sidewalk_width_m`. Úzká = `TERTIARY, RESIDENTIAL, SERVICE`; rušná = `PRIMARY, SECONDARY, TERTIARY`;
  hlavní = `TRUNK, PRIMARY, SECONDARY`.
- **Náhoda** (oba klienti stejně): `s₀ = (x · 73856093) xor (y · 19349663)` mod 2³² z prvního bodu hrany v decimetrech, dál
  generátor střech. První čtyři čísla: dráty, praporky, čára, poklop; páté strana (`< 0,5` = vlevo). Budova začíná `wall_seed`:
  tabule, markýza, barva, místo na stěně.
- **Volno:** prvek se vynechá, když jeho střed leží v `carr` jiné ulice téhož chunku. Blíž než `clear_m` ke konci
  ulice nic není. Prvek patří chunku, ve kterém leží jeho střed.
- **Dráty** (úzké): sloupy po `pole_step_m` na kraji chodníku (`half − 0,7`), mezi nimi dva prověšené dráty tlusté podle
  `wire_bundle`, od každého druhého sloupu drát přes ulici.
- **Praporky** (úzké): po `flag_step_m` šňůra přes celý koridor ve výšce `flag_h_m`, na ní trojúhelníky v barvách `flags`,
  nakloněné, aby byly vidět i shora.
- **Slunečníky** (rušné): po `umbrella_step_m` na obou chodnících (`half − 2,2`), pod nimi pult stánku.
- **Čára** (úzké i rušné) 0,3 m široká, 0,5 m od obrubníku. **Kanálek** (hlavní) `canal_w_m` široký hned za obrubníkem.
- **Poklop** uprostřed délky ulice s podílem `look.life.steam`, kotouč 0,5 m ve čtvrtině vozovky.
- **Promenáda:** strana ulice, kde je 6 m za okrajem koridoru moře nebo písek, má chodník se dvěma tmavými vlnami na světlém.
- **Tabule a markýzy** na budovách bez památky, stojících na zemi, vysokých aspoň 6 m: stěna dlouhá aspoň 4 m, přivrácená
  k ulici a nejblíž jejímu koridoru (nejvýš `wall_reach_m`). Tabule stojí kolmo ke stěně, **bez textu**, barva z `neon` města;
  vyšší než 3 m začíná 4 m nad zemí, jinak 6,5 m. Markýza je pruhovaná, ve výšce `awning_z_m`.
- **Chodci** mají barvy oblečení `color.city.<id>.clothes` (bez nich `color.pedestrians.shirts`). Nezávisí na kvalitě.
- **Noc:** barvy × `night_k`, plocha tabule svítí naplno.

## Hraniční případy
- Přepnutí města nebo den/noc: jako změna palety, geometrie se přestaví.
- Risograf (Praha): počítá se z obrazu světa, závoj jde až přes něj jako počasí.
- Ladění: W `?look=0` vypne celou tvář města (porovnání snímků před a po), F přepínač `look` v tuningu.
- Paleta města je pro celou hru **jedna a tatáž**: změna kvality, počasí ani mokro nesmí stavět znovu domy
  (jen silnice a stíny, kterých se týká). Příprava fasád a střech nového chunku se rozkládá do více snímků.
- Výkon: žádný nový průchod přes obrazovku; závoj sdílí průchod s počasím a za jasna stojí jeden tah.
  p99 snímku nejvýš o 10 % horší než s `look.enabled: false`.

## Změny verzí
- 1 – ovzduší a světlo: obloha, opar celého světa, závoj, `ambient`, barva slunce, délka stínů.
- 2 – noc: nádech, podíl a barvy oken, lampy, neonové koruny; podnebí: váhy a vzhled počasí po městech.
- 3 – malované fasády: atlas města, druhy budov podle výšky, plochy a čtvrti, přízemí, patra a koruna.
- 4 – zeleň: tvary korun, kvetoucí stromy a světlé kmeny po městech.
- 5 – střechy: malované materiály, hřeben se stínováním, vybavení.
- 6 – život ve vzduchu: ptáci, plátky, pára, sprška, třpyt.
- 7 – detaily ulice: dráty, praporky, tabule, markýzy, slunečníky, čáry, kanálky, poklopy, promenáda, oblečení.
