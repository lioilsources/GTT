# Úrovně kvality obrazu (adaptivní)

**version: 4** · P2 (kreslení, hustota kulis a v2 rozpočet CPU; pravidla ani uložení hry se nemění,
proto bez vektorů; v2 „10 fps i na Q0“ iPad 6. gen.) · výkon na slabém zařízení 2026-12 (iPad 6. gen., A10, 2 GB: „dost se seká“) · parita
F-114 · čísla `content/tuning.yaml` (`quality`)

## Účel
Na slabém zařízení má hra jet plynule i za cenu efektů. Klient měří snímky a sám sníží úroveň
kvality, když FPS dlouho nestačí; když se zlepší, zkusí ji vrátit. Hráč nic nenastavuje, v ladicím
panelu jde úroveň vynutit.

## Úrovně
Tři úrovně: **2 plná** (výchozí, obraz jako dosud), **1 střední**, **0 nízká**. Každá úroveň má
v `quality.low`, `quality.medium` a `quality.full` tyto položky; plná úroveň nic nemění:

| klíč | význam |
|---|---|
| `risograph` | risograf (`specs/style.md`) smí běžet; `false` = vypnutý i ve městech, která ho mají |
| `cast_shadow` | stíny budov (`specs/style.md` v2) smí běžet |
| `surface` | textury povrchů (`specs/style.md` v3) smí běžet |
| `haze` | opar města i na blízkém světě (`specs/citylook.md`); `false` = jen v dálce jako dřív |
| `life` | v4: život ve vzduchu (`specs/citylook.md` v6) |
| `details` | v4: detaily ulice (`specs/citylook.md` v7) |
| `msaa` | 3D pohledy kreslí s vícevzorkováním (4×), když ho zařízení umí |
| `dpr_3d` | nejvyšší poměr pixelů 3D obrázku (fyzické px / logické), obrázek se pak roztáhne |
| `peds` | násobek `pedestrians.max_count` (zaokrouhleno dolů) |
| `traffic` | násobek cílového počtu aut provozu (`specs/traffic.md` „Hustota“, zaokrouhleno) |
| `trees` | násobek limitu kreslených stromů (shora i ve 3D) |
| `max_steps` | v2: nejvýš tolik pevných kroků fyziky za snímek (`specs/drive.md` „Snímek a pevný krok“ má 6); zbytek `dt` snímku propadne, svět se zpomalí |
| `substeps` | v2: sub-kroky Box2D v jednom kroku (místo `drive.substeps`) |
| `peds_every` | v2: chodci se počítají každý n-tý snímek se sečteným `dt` |

**Pojistka CPU (v2, úroveň −1, `quality.guard`):** pod úrovní 0, jen automaticky. Okno s FPS <
`quality.guard_fps` na úrovni 0 ji zapne; zvýšení zpět na 0 podle běžného pravidla. Ubere chodce,
většinu provozu a stromů, 2 kroky fyziky za snímek a 2 sub-kroky. Overlay ukazuje `Q0!`; ukládá se
jako 0 (pojistka se v každém běhu rozhoduje znovu, po startu do ~4 s). Vynutit ji nejde.

Proč `max_steps`: pomalý snímek (100 ms) chce 6 kroků fyziky a provozu, ty snímek dál zpomalí
(spirála). S `max_steps` 2–3 stojí pomalý snímek nejvýš tolik kroků a hra zůstane ovladatelná.

Úroveň mění kreslení, počty kulis (chodci, auta provozu) a v2 rozpočet fyziky; při snížení se nic
neodstraní naráz: auta provozu nová nevznikají, dokud jich není méně než cíl, nadbyteční chodci mizí mimo
výhled jako při setmění. Pravidla, policie a minihry se nemění; méně sub-kroků jen trochu zhorší
přesnost kontaktů, scénáře a vektory běží s `drive.substeps`.

## Měření a rozhodnutí
- Měří se interval mezi snímky herní smyčky (`dt` před ořezem `drive.max_frame_dt_s`), jen když hra
  běží (ne v pauze, `specs/pause.md`) a aplikace je v popředí.
- **Klid:** po startu jízdy, změně pohledu kamery, změně města, návratu z pozadí, změně dne/noci
  a po každé změně úrovně se `quality.settle_s` neměří (kompilace shaderů, načítání chunků).
- **Okno:** průměrné FPS = počet snímků / součet `dt` za `quality.window_s` sekund měření.
- **Snížení:** okno s FPS < `quality.down_fps` → úroveň − 1 (nejníž 0).
- **Zvýšení:** `quality.up_after_s` sekund měření bez přerušení s každým oknem ≥ `quality.up_fps`
  → úroveň + 1 (nejvýš 2). Když po zvýšení přijde snížení dřív než za `quality.relapse_s`, vyšší
  úroveň se do konce běhu aplikace už nezkouší (bez kmitání).
- **Paměť:** dosažená úroveň se uloží (F soubor `quality.json` `{"level": n}`, W `localStorage`
  klíč `metropole:quality`) a další start začne na ní; bez úložiště od `quality.start_level`.
- `quality.auto` = `false` vypne rozhodování (zůstane `start_level`).

## Ladicí panel
Řádek „Kvalita“: Auto / 2 / 1 / 0. Vynucená úroveň platí do konce běhu a neukládá se; Auto vrátí
rozhodování. FPS overlay ukazuje u FPS úroveň (`Q2`, `Q1`, `Q0`, s `*` když je vynucená).

## Klient W
Platí vše výše; rozdíly dané prohlížečem a Babylon.js:
- Měří se interval `requestAnimationFrame` herní smyčky před ořezem; neměří se v pauze, během minihry
  (svět nekreslí) ani ve skryté záložce.
- `msaa`: vyhlazení se volí při vytvoření enginu a za běhu změnit nejde, W ho ignoruje.
- `dpr_3d`: ve 3D pohledech (`specs/camera.md`) strop poměru pixelů enginu (`setHardwareScalingLevel`);
  shora se nemění.
- `substeps`: planck.js sub-kroky nemá; použije se `drive.velocity_iterations × substeps / drive.substeps`
  (zaokrouhleno, nejméně 1) iterací rychlosti.
- `cast_shadow`: změna přestaví chunky naráz (jako přepnutí dne a noci).
- Ladicí panel je panel „Ladění“ s parametrem `?debug`.

## Hraniční případy
- Zařízení bez MSAA nebo bez Flutter GPU: `msaa` a `dpr_3d` se ignorují.
- `dpr_3d` větší než poměr pixelů displeje nic nezvětšuje (bere se menší z obou).
- Minihry a telefon (překryvy) běží s pauzou světa, neměří se.
- Snížení během 3D pohledu se projeví od dalšího snímku; textury povrchů se jen nekreslí, stíny
  jsou ve 3D součástí sítě chunku, a proto se chunky postupně přestaví (jako po změně palety).

## Změny verzí
- v1: tři úrovně, rozhodování podle oken FPS, paměť úrovně, ladicí řádek.
- v2: položky CPU `max_steps`, `substeps`, `peds_every`; pojistka CPU (úroveň −1, `Q0!`).
- v3: položka `haze` (`specs/citylook.md`), vypíná ji jen pojistka CPU.
- v4: položky `life` a `details` (`specs/citylook.md` v6 a v7): nízká a pojistka bez obou, střední bez detailů.
