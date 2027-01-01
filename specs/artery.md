# Tepny – rychlá jízda po okruzích a dálnicích

**version: 3** · P1 (±5 %) · čísla `drive.artery` v `content/tuning.yaml` · parita F-245 (jízda), F-246 (provoz), F-247 (navigace a mapa), F-248 (Zkratka)
· `traffic.artery`, `route.fast`, `phone.map_artery_px`
· M30, `Prompts/12-METROPOLE_ARTERIES_PLAN.md` · hrany `Edge.artery` ze `specs/citypack.md` v9

## Účel
Z ucpané ulice nájezdem na okruh a tam svižně. Rychlost patří silnici: na tepně jede auto samo 100 km/h
a s boostem až 220 km/h (Ol1n 2026-12-31). Mimo tepny platí `specs/drive.md` beze změny.

## Pravidla
Podíl `mix ∈ [0, 1]` se každý pevný krok posune o `dt / blend_s` nahoru, když je aktuální hrana auta
(`LayerTracker`) tepna, jinak dolů. V balíčku bez tepen je vždy 0 a jízda je přesně podle `specs/drive.md`.
- **Tempo bez vstupu:** `cruise = lerp(speed_mps.cruise, max(speed_mps.cruise, cruise_mps), mix)`.
- **Nejvyšší rychlost:** `top = lerp(min(speed_mps.top_default, top_speed), top_speed · top_scale, mix)`; strop
  `top_default` na tepně neplatí. Poškození a počasí násobí výsledek jako dosud.
- **Odpor** (krok 4 jízdy) `× lerp(1, drag_scale, mix)`.
- **Rejd** (krok 1 jízdy): `zámek = lerp(zámek, min(zámek, atan(steer_lat_mps2 · rozvor / v²)), mix)`, rozvor =
  2 · `axle_offset` · půldélka. Ve 220 km/h tak plný rejd auto neroztočí.
- **Bez skoků (v3):** na mostě a v tunelu tepny drží auto povrch hrany (`z = g`, `vz = 0`), i když ve 220 přejíždí hranu
  sjezdu. Jinak by na vjezdu přeletělo portál a dopadlo na terén nad tunelem. Na tepně po zemi skáče dál.
- **Sjezd jen schválně (v3):** sledování hrany bere nejbližší navazující silnici a sjezd začíná skoro ve stopě hlavního
  směru. Auto na tepně proto přejde na hranu, která tepna není, až když je o `layers.artery_keep_m` blíž než každá
  navazující tepna ve stejné výšce. Jedoucí rovně tak nespadne na sjezd.
- **Vybavení ulice:** na tepnu se nedávají lampy, koše ani zaparkovaná auta a nic z toho nestojí v jejím
  koridoru, ani když patří sousední silnici (směry dálnice leží blíž než šířka koridoru).

## Provoz (v2)
Doplňuje `specs/traffic.md`; bez tepen v balíčku se nic nemění.
- **Rychlost** auta na tepně je `traffic.artery.speed_mps` místo `class_speed_mps`.
- **Volný levý pruh:** na jednosměrné tepně s `n` pruhy auto při vzniku losuje pruh jen z
  `max(1, n − free_lanes)` krajních; na další hraně platí totéž omezení. Hráč má kudy předjíždět.
- **Bez semaforů:** uzel, ve kterém se potkává ponechaná tepna, semafor nemá.
- **Vznik dál před autem:** `r_min = max(spawn_min_m, mix · (v + speed_mps) · lead_s)`, `r_max = r_min +
  (spawn_max_m − spawn_min_m)`, `v` = rychlost hráče. Je-li `r_min > spawn_min_m`, auta vznikají jen v
  polorovině před hráčem. Mizí za `max(despawn_m, r_max + despawn_m − spawn_max_m)`. Ve 220 km/h je to
  520 m, protijedoucí auto je vidět aspoň 6 s předem.

## Navigace (v2)
Hledání trasy je `specs/route.md` beze změny, mění se jen ceny hran:
- **rychlejší** (výchozí): `route.class_cost`, na tepně `route.fast.artery_cost`;
- **kratší:** `route.fast.short_cost` pro každou hranu.
V balíčku bez tepen existuje jen dnešní trasa s `class_cost` a volba se neukazuje.
- **Čas** trasy = Σ délka / (`artery_mps` na tepně, jinak `city_mps`), v minutách zaokrouhlený nahoru.
- **Volba:** v aplikaci Mapa, když je cíl a obě trasy se liší: dvě tlačítka „Rychlejší · 6 min“ a „Kratší ·
  9 min“, vybrané je zvýrazněné. Volba platí i pro další cíle a přepočty, dokud ji hráč nezmění; neukládá se.

## Mapa v telefonu (v2)
Tepny se kreslí přes ostatní silnice barvou `color.phone.mapArtery` a šířkou `map_artery_px`.

## Zkratka (v3)
Denní výzva: dojet z památky na ostrůvek co nejrychleji, trasa je na hráči. Jen v městě s ostrůvky (spoty druhu
`island`, `specs/citypack.md` v10). Jen místní rekord, bez odměny.
- **Dvojice dne:** `h = (den · 2654435761) mod 2^32`, `den` = počet dní od 1. 1. 1970 místního data. Start =
  `památka[h mod n]`: památky s `hero` v pořadí `landmarks.pb`, které mají do `start_search_m` ponechanou pozemní silnici
  mimo tepny; parkovací bod je její nejbližší místo. Cíl = `island[(h >>> 8) mod m]` v pořadí `spots.pb`.
- **Zadání:** v Mapě, když neběží jiná navigace, tlačítko `shortcutOffer`. Stisk zavře telefon a naviguje na start.
- **Běh:** do `start_m` od parkovacího bodu startu čas stojí a navigace přejde na cíl; hodiny se rozběhnou, jakmile
  auto tento kruh opustí. HUD místo vzdálenosti ukazuje čas a cíl. Do `finish_m` od parkovacího bodu cíle hodiny
  stojí. Čas je herní: v pauze a pod telefonem neběží.
- **Výsledek:** hláška `shortcutDone`, při zlepšení `shortcutRecord`; rekord dvojice se pamatuje v zařízení (W
  `localStorage` `metropole:shortcut:<město>`, F `shortcut.json`; mapa `start>cíl` → ms).
- **Konec bez výsledku:** zrušení trasy, jiná navigace, přesun metrem nebo taxi, přepnutí města.

## Chybějící díl mapy (v3)
Když pod autem není načtený terén a auto je na silnici, jede po jejím výškovém profilu. Mimo silnici se výška bere od
nejbližšího uzlu a její skok auto nikdy nevymrští.

## Hraniční případy
- Nájezdy a rampy tepnou nejsou: auto na nich zpomalí k městskému tempu, `mix` klesá plynule.
- Zařazení na estakádu při startu nebo přesunu určí hrana (`spawn(…, edge)`), jinak by auto spadlo na
  ulici pod ní.

## Ověřeno (`web/test/arteries.test.ts`)
Bez boostu 100 km/h. S boostem nejrychlejší auto 220 km/h (ve městě 132), Regent 166 (125), nejslabší auta
pod 100; každé auto je na tepně rychlejší než ve městě. Pilot objede Městský okruh, C1 a C2 oběma směry
v základním tempu i s boostem bez vyproštění (jen s prototypovým balíčkem `citypack -arteries`).
