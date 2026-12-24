# Tvář města: ovzduší a světlo

**version: 1** · P2 (jen kreslení; pravidla, fyzika ani uložení hry se nemění, proto bez vektorů) ·
plán `Prompts/11-METROPOLE_CITYLOOK_PLAN.md` (T1–T15) · parita F-238 (ovzduší a světlo, v1)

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
  `style.shadow_ratio`, bez závoje). Noc se ve v1 nemění.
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

## Hraniční případy
- Přepnutí města nebo den/noc: jako změna palety, geometrie se přestaví.
- Risograf (Praha): počítá se z obrazu světa, závoj jde až přes něj jako počasí.
- Ladění: W `?look=0` vypne celou tvář města (porovnání snímků před a po), F přepínač `look` v tuningu.
- Výkon: žádný nový průchod přes obrazovku; závoj sdílí průchod s počasím a za jasna stojí jeden tah.
  p99 snímku nejvýš o 10 % horší než s `look.enabled: false`.

## Změny verzí
- 1 – ovzduší a světlo: obloha, opar celého světa, závoj, `ambient`, barva slunce, délka stínů.
