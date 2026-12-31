# Tepny – rychlá jízda po okruzích a dálnicích

**version: 1** · P1 (±5 %) · čísla `drive.artery` v `content/tuning.yaml` · parita F-245
· M30 V0, `Prompts/12-METROPOLE_ARTERIES_PLAN.md` · hrany `Edge.artery` ze `specs/citypack.md` v9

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
- **Vybavení ulice:** na tepnu se nedávají lampy, koše ani zaparkovaná auta a nic z toho nestojí v jejím
  koridoru, ani když patří sousední silnici (směry dálnice leží blíž než šířka koridoru).

## Hraniční případy
- Nájezdy a rampy tepnou nejsou: auto na nich zpomalí k městskému tempu, `mix` klesá plynule.
- Zařazení na estakádu při startu nebo přesunu určí hrana (`spawn(…, edge)`), jinak by auto spadlo na
  ulici pod ní.

## Ověřeno (`web/test/arteries.test.ts`)
Bez boostu 100 km/h. S boostem nejrychlejší auto 220 km/h (ve městě 132), Regent 166 (125), nejslabší auta
pod 100; každé auto je na tepně rychlejší než ve městě. Pilot objede Městský okruh, C1 a C2 oběma směry
v základním tempu i s boostem bez vyproštění (jen s prototypovým balíčkem `citypack -arteries`).
