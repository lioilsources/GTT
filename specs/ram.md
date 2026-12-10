# Tank – auto hráče projede, trefená auta odlétají

**version: 1** · P0 losování stylu letu (`vectors/ram.json`, modul `ram`) · P1 fyzika (scénáře
`scenarios/ram/`, tolerance) · P2 oblouk, přetočení, stín, otřes, zvuk · plán
`Prompts/09-METROPOLE_GAMEPAD2_PLAN.md` kap. 5 (fáze G4, rozhodnutí K4 a defaulty K6–K10) · parita
F-167 (P0), F-168 (P1), F-169 (P2)

## Účel

Auto hráče je tank, ostatní vozidla jsou peří (zadání Ol1na 2026-12-10). Náraz hráče skoro
nezpomalí, trefená auta efektně odlétají, odrážejí se dál a vracejí se nepoškozená. Tramvaj
a policie zpomalí jen trochu. Čísla `content/tuning.yaml` → `ram`, barva spodku auta
`design/tokens.json` → `color.traffic.underside`.

Zásady (plán 5.1):
- Platí pro každé auto, které hráč zrovna řídí (vlastní, půjčené, taxi, kolo, koloběžka, rikša; K8).
- **Nic se nerozbíjí** (R7): žádné vraky, kouř, oheň ani díly. Odhozené auto dopadne, postaví se
  na kola a jede dál.
- **Chodce nejde srazit** ani letícím autem (R7): letící auta jsou v seznamu aut, kterým chodci
  uhýbají (`specs/pedestrians.md` v3).
- Budovy zůstávají pevné pro hráče i pro letící auta. Mosty a tunely: auto neopustí svou vrstvu.
- Následky nárazu zůstávají (K7): událost „auto trefené hráčem“ (`specs/traffic.md`) chodí dál,
  takže přestupek `crash` a hledanost u policie, srážka ze spropitného v taxi a trest ve sprintu
  platí beze změny.
- Spolu se nemění (cizí hráči jsou duchové). Skok (`specs/hop.md`) provoz ignoruje dál: hráč ve
  vzduchu nic neprobouzí ani neodpaluje. Autopilot měření (`traffic.solid = false`) jede duchem jako
  dnes; `?demo` a minihry v autě mají stejnou fyziku jako hráč.
- Autobus: ve hře zatím není (provoz má jen osobní auta). Třída `bus` v `ram.class_factor` je
  připravená pro budoucí autobusy a čte se stejně jako `police`.

## Pojmy

- **Třída cíle:** `car` (auto provozu), `parked` (zaparkované auto, `specs/cars.md`), `police`
  (auto provozu s příznakem hlídky včetně zátarasu, `specs/police.md`, `specs/roadblock.md`), `bus`
  (rezerva), `tram` (článek tramvaje). **Těžké** = `police`, `bus`, `tram`; ostatní **lehké**.
- **Hráč:** poloha `p`, natočení, polovina délky a šířky (už × `car_scale`, obdélník zvětšený
  o `drive.body_round_m` jako u nárazu provozu), rychlost **před krokem fyziky** `v₀`
  (`|v₀|` = rychlost hráče v pravidlech níže), hmotnost `m_p` (hmotnost tělesa).
- **Letící auto:** auto provozu nebo zaparkované auto ve stavu `fly` (níže). Počet letících
  `flying` = auta provozu + zaparkovaná auta ve stavu `fly`.

## Stav (navíc k autu provozu `specs/traffic.md` a zaparkovanému autu)

```
ram:     none | woken | fly | land      # režim tanku
wakeT:   s        # zbývá probuzení (woken)
flyT:    s        # jak dlouho letí (fly)
style:   ball | barrel | flip           # z losování (P0)
turns:   1..3     # počet přetočení (barrel)
dir:     0 | 1    # strana přetočení (barrel: 0 doleva, 1 doprava; flip: 0 přes čumák, 1 přes záď)
z, vz:   m, m/s   # výška a svislá rychlost oblouku (P2, jen kreslení)
roll, pitch: rad  # přetočení kolem podélné a příčné osy (P2, jen kreslení)
bounces: int      # odskoky po prvním dopadu
roofT:   s        # jak dlouho leží na střeše
stray:   bool     # skončilo mimo pruh, mizí
fade:    0..1     # průhlednost při mizení (P2)
```

Hráč navíc: `keepT` (s) a `keepMps` (m/s) – dorovnání rychlosti po nárazu.

## Losování stylu letu (P0, modul `ram`)

`seed = (imul(id, 2654435761) + tick) mod 2^32` (součin jen dolních 32 bitů, seed 0 → podle
`specs/prng.md`). `id` = id auta provozu (`TrafficCar.id`, od 1 v pořadí vzniku); u zaparkovaného
auta `(imul(floor(x₀), 73856093) xor imul(floor(y₀), 19349663)) mod 2^32`, kde `x₀, y₀` je jeho
vygenerovaná poloha (m). `tick` = `traffic.stepCount` (pevné kroky od startu) v kroku odpalu.

```
r = Prng(seed)
w = r.nextInt(W)                       # W = ball + barrel + flip (ram.styles, celá čísla)
style = ball, když w < ball; barrel, když w < ball + barrel; jinak flip
turns = 1 + r.nextInt(3)               # vždy se losuje (pořadí volání je pravidlo)
dir   = r.nextInt(2)
```

Výsledek `{style, turns, dir}`; stejné semínko dá v obou klientech totéž. Vektory: config
`{weights: [ball, barrel, flip]}`, `seed`, kroky `{action: {id, tick}, state: {style, turns, dir}}`
(semínko se počítá z akce; `seed` případu je informativní a rovná se semínku první akce).
Váhy `W = 0` jsou chyba konfigurace (W i F padnou v testu configu).

## Fyzika (P1, pevný krok `drive.step_hz`)

Pořadí v kroku: provoz `preStep` (`specs/traffic.md`) → **probuzení** → tramvaje `preStep` →
krok fyziky → provoz `postStep` s **odpalem, řetězem a letem** → tramvaje `postStep` →
**dorovnání rychlosti hráče** a **skluz po tramvaji** (spolu s odezvou na zeď `specs/flow.md`).

### 1. Probuzení (uvolnění předem)

Kinematické těleso by hráče při prvním dotyku zastavilo (ověřeno 2026-12-10: planck i forge2d
hráče odrazí, rychlost po nárazu < 0; dynamické těleso před dotykem hráče nezastaví). Proto se auto
uvolní ještě před dotykem:

- Hráč je pevný (`traffic.solid`), není ve vzduchu (skok), `flying < ram.max_flying`.
- Pro každé auto provozu (i hlídku a zátaras) a každé zaparkované auto ve vrstvě hráče, které není
  `fly` ani `land`: `û = v₀ / |v₀|` (při `|v₀| < ram.launch_min_mps` se nebudí nic), `d = c − p`,
  `lx = d·û`, `ly = d·n̂` (`n̂` levá normála `û`), přesah cíle podél `û`
  `a_c = hl·|cos θ| + hw·|sin θ|` a napříč `e_c = hw·|cos θ| + hl·|sin θ|` (θ = natočení cíle − směr
  `û`), přesah hráče podél `a_p` a napříč `e_p` stejně.
- Probudí se, když `0 < lx − a_p − a_c ≤ ram.wake_m` (nebo `lx > 0` a obdélníky se už překrývají),
  `|ly| < e_p + e_c + traffic.hit_margin_m` a relativní rychlost `(v₀ − v_c)·û ≥ ram.launch_min_mps`
  (`v_c` = rychlost auta v pruhu ve směru jeho natočení; zaparkované auto rychlost tělesa).
- **Probuzené auto** (`woken`, `wakeT = ram.wake_hold_s`, obnovuje se, dokud podmínka platí):
  těleso je dynamické s hmotností `ram.mass_ratio · m_p` (hustota = hmotnost / plocha) a nulovým
  útlumem. Auto provozu jede dál po pruhu (krok 1–4 `specs/traffic.md`); místo kinematické rychlosti
  dostane jeho těleso rychlost z kroku 5 nastavenou přímo (`setLinearVelocity`, úhlová rychlost
  stejně). Zaparkované auto jen změní hmotnost.
- Když `wakeT` doběhne bez nárazu: auto provozu je zase kinematické (`s` = průmět na hranu jako po
  kroku 7), hmotnost `traffic.mass_kg`; zaparkované auto původní hmotnost.
- Tramvaj se nebudí (kinematická zůstává, viz 6).

### 2. Odpal (po kroku fyziky)

Začátek překryvu hráče s autem (test z `specs/traffic.md` krok 6 a u zaparkovaného auta stejný
test obdélníků) při **relativní rychlosti před krokem** `|v₀ − v_c| ≥ ram.launch_min_mps`
a `flying < ram.max_flying` = **odpal**. Pod prahem nebo při plném stropu se náraz řeší jako dnes
(odstrčení, `hit_stop_s`). Událost „auto trefené hráčem“ chodí jako dnes (její rychlost nárazu se
nemění) – i u odpalu, ale jen jednou: náraz do už letícího auta událost nedává ani auto znovu
neodpálí (jen fyzika).

```
k     = ram.class_factor[třída]
ĥ     = û (směr rychlosti hráče před krokem)
side  = +1, když ly ≥ 0 (auto vlevo od dráhy hráče nebo přesně na ní), jinak −1
dirL  = normalize((1 − side_bias) · ĥ + side_bias · side · n̂)
vL    = |v₀| · launch.speed_factor · k                  # m/s
ω     = launch.spin_rad_s · (|v₀| / 20) · clamp(ly / (e_p + e_c), −1, 1)   # rad/s, + = proti směru hodinek
```

- `k = 0` (tramvaj) se neodpaluje. Jinak auto přejde do `fly`: těleso dynamické, rychlost
  `vL · dirL`, úhlová rychlost `ω`, hmotnost `mass_ratio · m_p`, útlum lineární i úhlový
  `fly_linear_damping`, odrazivost fixture `fly_restitution`, `bullet` (bez tunelování budovami),
  kategorie `CAT_FLYING` (nový bit, níže), `flyT = 0`. U auta provozu `speed = 0`, `hitTimer = 0`,
  `pushTimer = 0`; auto bez příznaku hlídky ztratí `blocking`, zátaras hlídky ho drží (po dopadu
  stojí tam, kde skončil, a spravuje ho policie).
- Styl letu se vylosuje (výše) a nastaví se oblouk (P2).
- **Hráč je těžký:** `keepMps = |v₀| · keep.light` (lehký cíl) nebo `keep.heavy` (těžký);
  `keepT = ram.keep_s`. Víc odpalů v jednom kroku: platí nejmenší `keepMps`.
- **Otřes:** `|v₀ − v_c| ≥ ram.shake_min_mps` = otřes kamery jako tvrdý dopad (`specs/terrain.md`,
  0,3 s). Bez zpomalení času.
- **Zvuk:** rána (P2, `specs/audio.md` „Rána“) se silou `|v₀ − v_c|`.

### 3. Dorovnání rychlosti hráče

Po kroku fyziky a po odezvě na zeď, dokud `keepT > 0` (`keepT −= dt`): `v` = rychlost hráče; když
`|v| < keepMps`, pak `v ← v̂ · keepMps`, kde `v̂ = v / |v|` pro `|v| ≥ 0,1 · keepMps`, jinak směr
`û` posledního odpalu. Úhlová rychlost se nemění. Ve vzduchu, při potápění a při animaci vyproštění
se nedorovnává (`keepT = 0`).

### 4. Let a řetěz

Každý krok pro každé letící auto (`flyT += dt`):
- **Řetěz:** začátek překryvu letícího auta (obdélníky, rezerva `traffic.hit_margin_m`) s autem
  provozu nebo zaparkovaným autem, které není `fly` ani `land`, ve stejné vrstvě, při rychlosti
  letícího auta před krokem `|v_f| ≥ ram.launch_min_mps` a `flying < max_flying` = odpal toho auta
  jako výše, ale `vL = |v_f| · chain_factor · k`, `ĥ = v_f / |v_f|`, `ly` vůči dráze letícího
  auta, `ω` s `|v_f|` místo `|v₀|`. Bez události nárazu (není to náraz hráče), bez otřesu, zvuk
  × `sound.chain_gain`. Probuzení (1) platí i před letícím autem (s jeho rychlostí a obdélníkem),
  aby ho stojící auto nezastavilo.
- **Srážky:** auta provozu se navzájem nesrážejí jako dnes; letící auto (`CAT_FLYING`) se sráží
  s hráčem (stejná vrstva), auty provozu, jinými letícími, zaparkovanými auty, tramvajemi a ve
  vrstvě 0 s budovami. Maska auta provozu a zaparkovaného auta navíc obsahuje `CAT_FLYING`.
- **Most a tunel:** ve vrstvě ≠ 0 je `side_bias = 0` (auto letí podél mostovky) a auto, jehož
  střed je dál než polovina šířky své hrany od její osy, je `stray`.
- **Konec letu:** `|v| < ram.settle_mps` nebo `flyT ≥ ram.fly_max_s` → `land`: těleso dál
  dynamické s útlumem odstrčení (`traffic.push_*`), hmotnost `traffic.mass_kg` (zaparkované auto
  původní), kategorie zpět, `hitTimer = traffic.hit_stop_s` – ale odpočet začne, až je auto na
  kolech (P2: `roll = pitch = 0`, `z = 0`). Pak auto provozu přejde do kroku 7 `specs/traffic.md`
  (kinematické, průmět, návrat do pruhu přes `follow_rate`, případně skok v6); zaparkované auto
  zůstane zaparkované tam, kde je.
- **Mizení:** auto je `stray`, když při konci letu (a) je dál než `ram.despawn_m` od své hrany (auto
  provozu; nejbližší úsek), (b) jeho střed je ve vodě (`specs/nature.md`, ne `small`) nebo v obrysu
  budovy, (c) je mimo vrstvu (most, tunel výše). `stray` auto zmizí, jakmile je dál než
  `ram.vanish_view_m` od hráče, nejpozději po `ram.stray_max_s`; kreslení ho 0,4 s zprůhledňuje
  (`fade`). Provoz si ho doplní (vznik), zaparkované auto se nevrací.

### 5. Pomalu jako dnes

Pod `launch_min_mps` se nic nebudí ani neodpaluje: odstrkování z kroku 7 `specs/traffic.md`
(parkování, vytlačení z obklíčení) beze změny.

### 6. Tramvaj (K6)

Tramvaj nevykolejí ani neodletí (`class_factor.tram = 0`). Náraz hráče do článku s rychlostí
`≥ trams.hit_min_mps` je jako dnes událost a tramvaj stojí `trams.hit_stop_s`. Navíc (P2) se celá
tramvaj zhoupne: náklon `ram.tram_sway_rad · sin(2π · t / 0,6) · (1 − t / ram.tram_sway_s)` do
`tram_sway_s`. **Skluz:** po kroku fyziky, když se hráč dotýká článku (kontakt tělesa, normála `n`
od článku k hráči, rychlost před krokem `v₀`, `v₀·n < 0`), dostane při **každém úhlu** rychlost
`v' = t · max(|v₀ − (v₀·n)n|, keep.heavy · |v₀|)`, kde `t` je jednotkový směr osy článku se znaménkem
`v₀ · osa` (při nule směr článku). Natočení se dorovná k `t` jako klouzání po stěně
(`specs/flow.md`), úhlová rychlost × 0,5. Hráč tak po tramvaji sklouzne a projede; čelní odraz
z `specs/flow.md` se u tramvaje nepoužije. Tramvaj zůstává na kolejích (je kinematická).

## Podívaná (P2)

Fyzika je 2D, výška a přetočení jsou jen kreslení. Krok oblouku (každý pevný krok, pro auta `fly`
a `land`, gravitace `ram.gravity_mps2`):

- Start při odpalu: `vz = launch.hop_mps · min(2, rychlost odpalu / (20 · launch.speed_factor))`;
  styl `ball` × `ram.ball_hop` (zůstane skoro na zemi). `z = 0`, `roll = pitch = 0`, `bounces = 0`.
- `z += vz · dt`, `vz −= g · dt`. Dopad (`z ≤ 0` a `vz < 0`): `z = 0`; když `bounces <
  ram.max_bounces` a `|vz| > 1`, `vz = −vz · ram.bounce`, `bounces += 1`, jinak `vz = 0`.
- Doba prvního oblouku `T = 2 · vz_start / g`. `barrel`: `roll` roste rovnoměrně o
  `turns · 2π` (znaménko podle `dir`) během `T` a po prvním dopadu je přesně 0 (na kolech).
  `flip`: `pitch` roste o `π` (znaménko podle `dir`) během `T`, po prvním dopadu je `±π` (na
  střeše); `roofT` počítá od dopadu, po `ram.roof_s` se za `ram.flip_back_s` přehoupne na `0`
  (lineárně) – teprve pak je auto na kolech. `ball`: přetočení 0, točí se fyzika (natočení tělesa).
- Při `T < 2 · dt` (slabý náraz) se `barrel` a `flip` kreslí jako `ball`.

**Pohledy shora** (F `app/lib/game/paint`, W pohled shora): obrys auta × `1 + z · ram.scale_per_m`
(zvětšení výškou), stín (tmavý obdélník, jako dnes, pokud ho auto má; jinak nový) posunutý o
`z · ram.shadow_per_m` ve směru `(+1, −1)/√2` a zmenšený `1 / (1 + z · ram.scale_per_m)`;
šířka obrysu × `max(0,15, |cos roll|)`, délka × `max(0,15, |cos pitch|)`; když
`cos roll · cos pitch < 0`, kreslí se spodek barvou `color.traffic.underside` místo karoserie
a bez světel.

**3D pohledy** (F `scene3d.dart`, W scéna Babylonu): kvádr auta se otočí o natočení, pak `pitch`
kolem příčné a `roll` kolem podélné osy (kolem středu kvádru) a zvedne o `z` nad terén (plus
polovina výšky tak, aby se při přetočení nepropadl); stín (je-li) zůstává na zemi.

**Kamera:** otřes jen u těžkých nárazů (výše, `shake_min_mps`), stejný mechanismus jako tvrdý dopad.

**Zvuk** (`specs/audio.md` „Rána“): krátká syntetická rána, hlasitost
`ram.sound.gain · min(1, rychlost / ram.sound.full_mps)` × hlasitost pneumatik, pod přepínačem
pneumatik; nejvýš jedna rána za `ram.sound.min_gap_s`.

## Výkon

Strop `ram.max_flying` dynamických těles navíc. Probuzení je jeden průchod auty provozu a
zaparkovanými auty do `wake_m + délky` před hráčem a před každým letícím autem (bez alokací v kroku).
Scéna `ram` v benchmarku (`specs/bench.md` v4) měří hromadnou srážku s `max_flying` letícími auty.

## Kategorie kolizí

`CAT_FLYING = 128` (W `web/src/drive/car.ts`, F `drive_core` car). Masky: letící auto
`CAT_CAR (stejná vrstva) | CAT_TRAFFIC | CAT_FLYING | CAT_PARKED | CAT_TRAM | CAT_BUILDINGS
(vrstva 0)`; auto provozu a zaparkované auto navíc `CAT_FLYING`; hráč navíc `CAT_FLYING`.

## Scénáře (`scenarios/ram/`, P1, tolerance v souboru)

**Trať:** syntetická trať `specs/flow.md` v2 (graf −200…200 m po ose x, šířka 20 m, stěna W
a blok B), auto `sedan_regent`, provoz s `density = 0` (žádný vznik, jen auta ze scénáře),
bez chodců (kromě `ram_peds`), krok `drive.step_hz`. Hráč startuje v `(x, −2,5)` s natočením 0
a počáteční rychlostí ve směru natočení; vstupy podle souboru (`boost` jako `wall_30`, aby jel
rychle). **Stojící auto** = `traffic.addCar(0, 1, s, 0)` + `setPose(x, y, 0)` + `blocking = true`
(bez příznaku hlídky; odpal `blocking` zruší). **Hlídka** = totéž a `police = true` (bez honičky).
Metriky se počítají jen z polohy a rychlosti (žádné náhodné hodnoty).

| scénář | start hráče (x, v) | auta | délka | metriky (akceptace) |
|---|---|---|---|---|
| `ram_car_20` | −190, 20 | stojící auto v (−150, −2) | 6 s | `keep_ratio` = nejmenší `|v|` hráče v 0,5 s od prvního kontaktu / `|v|` v kroku před ním (≥ 0,95); `clear_1s_m` = `|y_c + 2,5| − (hw_p + hw_c)` 1 s po kontaktu (> 0: mimo dráhu); `rest_m` = vzdálenost auta při konci letu (nebo na konci scénáře, letí-li ještě) od místa kontaktu (≥ 15) |
| `ram_row_5` | −200, 20 | pět stojících aut v x = −160, −145, −130, −115, −100, y střídavě −2, −3 | 7 s | `keep_end_ratio` = `|v|` hráče v x = −60 / `|v|` před 1. kontaktem (≥ 0,85); `chain` = počet odpalů letícím autem (≥ 2); `flying_max` |
| `ram_police_20` | −190, 20 | stojící hlídka v (−150, −2) | 6 s | `keep_ratio` (≥ 0,80); `moved_m` = posun hlídky na konci scénáře (≥ 3); `clear_1s_m` (> 0) |
| `ram_tram` | (−175, −2), natočení 20°, 20 | stojící tramvaj (jeden vůz, `trams.cars_per_tram` článků) na rovné koleji y = 12 od x = −165 ve směru +x; hráč najede pod 20° do jejího boku | 6 s | `keep_ratio` (≥ 0,80); `passed` = 1, když hráč do 6 s projede za konec tramvaje; `tram_offset_m` = největší vzdálenost článku od koleje (= 0) |
| `ram_tap_2` | −165, 2 (bez boostu, `throttle` 0,15) | stojící auto v (−150, −2) | 3 s | `launched` = 0; `flying_max` = 0; `pushed_m` = posun auta (odstrčení jako dnes, > 0) |
| `ram_10s` | −200, 20 (boost 1 s, pak bez vstupu) | stojící auta v x = −160, −120 (y −2), −80 (y −3) a v protisměru (−140, 2,5, natočení π) | do 10 s po posledním odpalu | `stray_10s` = počet odpalených aut, která 10 s po **vlastním** odpalu nejsou zpátky v pruhu (kinematická, do 1 m od bodu pruhu) ani nezmizela (= 0); `in_building` = počet kroků, kdy střed letícího auta leží v budově (= 0) |
| `ram_peds` | jako `ram_row_5` | jako `ram_row_5` + chodci (`pedestrians` z tuningu, aspoň 8 do 60 m od x = −130) | 7 s | `ped_hits` = počet kroků, kdy kruh chodce leží v obdélníku hráče nebo letícího auta (= 0); `ped_dodges` ≥ 1 |
| `ram_chase` | test policie | hledanost 1, honící hlídka proti hráči, 20 m/s | 12 s | `launched_police` ≥ 1; `wanted_up` = 1 (přestupek `crash` zvedl hledanost); `caught` = 1 (hráč pak stojí a dopadení proběhne jako dnes) |

Hodnoty nahrává vedoucí klient (W); F musí projít akceptací ze sloupce a hodnotami v toleranci
souboru (enginy se liší, proto širší tolerance než `scenarios/flow`). `ram_chase` a `ram_peds`
jsou testy klienta (policie, chodci) se stejnými metrikami.

## Testy

Oba klienti: vektory `vectors/ram.json`; config z tuningu (váhy, typy); scénáře výše; probuzení
(kinematické auto vs. probuzené: hráč při 20 m/s v prvním kroku kontaktu neklesne pod 0,95 ×);
strop `max_flying` (13. náraz se řeší jako dnes); kreslení: oblouk `barrel` končí na kolech,
`flip` na střeše a po `roof_s + flip_back_s` na kolech; vodu a budovu u mizení.
Benchmark scéna `ram` (`specs/bench.md` v4).

## Upřesnění v1 z klientů (F-168, F-169)

- Délky scénářů: `ram_car_20` a `ram_police_20` 6 s (let končí až po `fly_max_s`), `ram_row_5`
  a `ram_peds` 7 s (hráč z x = −200 nedojede do x = −60 za 5 s). `ram_10s` měří každé auto 10 s po
  jeho vlastním odpalu (návrat trvá až 8,5 s: let 4 s, střecha 1,5 s, přehoupnutí 0,5 s,
  `hit_stop_s` 2,5 s, a odpaly řetězem přicházejí až ~3 s po prvním).
- Chodci (`specs/pedestrians.md` krok 5, pojistka): vytlačení z obdélníku auta se opakuje nejvýš
  4× za krok, aby chodec vytlačený z letícího auta neskončil v obdélníku hráče.
- Benchmark Tank: `flying_max` se jen vypisuje (ladicí log / konzole `[metro bench ram]`), schéma
  výsledku se nemění. F tlačítko scény má popisek `benchStart` + `ram`.
- Kreslení (P2): zaparkovaná auta létají ve fyzice, ale W je kreslí bez oblouku a přetočení
  (statická síť); F zhoupnutí tramvaje kreslí jen ve 3D pohledech; W otřes kamery jen tam, kde běží
  kód reliéfu (jako tvrdý dopad).
- Ověření probuzení: test porovnává s kinematickým autem s `traffic.hit_margin_m = −0,8` (s běžnou
  rezervou se auto při nárazu uvolní o krok dřív a srovnání by nic neměřilo).
- Hodnoty scénářů nahrál W; F se liší u vzdáleností o 10–100 % (planck vs. forge2d), proto široké
  tolerance. Akceptace ze sloupce platí v obou klientech beze změny.

## Hraniční případy

- Hráč couvá do auta: `û` je směr rychlosti, ne natočení – couváním jde odpálit taky.
- Dvě auta naráz: obě se odpálí, `keepMps` je menší z obou.
- Auto na semaforu v koloně: probudí se jen auta před hráčem v jeho pásu; ostatní stojí kinematicky.
- Letící auto dopadne na hráče: fyzika (je lehké), žádná událost.
- Hráč stojí u letícího auta: odpal ani dorovnání nenastane (rychlost pod prahem).
- **Hráč projíždí už letícím autem** (upřesnění v1 z klientů): začátek překryvu s letícím autem při
  relativní rychlosti ≥ `launch_min_mps` nastaví `keepMps = |v₀| · keep.light` (`keep.heavy` pro
  hlídku) a `keepT = keep_s` jako odpal, bez události a bez nového odpalu. Jinak pomalejší letící auto
  na dráze hráče zbrzdí (F `ram_row_5` jen 11 m/s).
- Přesun hráče (vyproštění, metro, teleport provozu) zruší `keepT`; letící auta dál dopadnou.
- Zaparkované auto, do kterého hráč nastoupí (`specs/cars.md`), nesmí být `fly` ani `land`
  (nabídka Přesednout se ukáže až po dopadu).
