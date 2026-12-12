# Tvary aut ve 3D pohledech

**version: 1** · P2 (kreslení) · otázka 5 z dogfoodingu 2026-12-12 · parita F-208 · tvary
`content/car_shapes.yaml`, barvy `design/tokens.json` → `color.carShape`, číslo `cars.shape.detail_m`

## Účel
Za autem a z kokpitu je auto vidět z boku a zezadu. Dřív bylo každé jen kvádr s kabinou (F) nebo placatý
obrázek, v kokpitu kvádr (W), takže se místní vozidla lišila jen barvou. Teď má každé auto katalogu vlastní
prostorový tvar: kapota, kabina, okna, kola, světla, taxi lampa, patrový autobus, kokotaxi.
Shora (`topdown`, `high`) a v garáži se nic nemění (`specs/cars.md` „Kreslení“, `specs/art.md`).
Fyzika, kolizní obdélník a pravidla se nemění.

## Data
- `content/car_shapes.yaml`: `shapes` (díly karoserie, `base` = díly jiného tvaru navíc), `classes`
  (třída → tvar), `cars` (výjimky: tvar, barvy dílů, díly navíc), `traffic` (tvary provozu), `police`.
- Díl je těleso mezi spodním a horním obdélníkem: `x` v půldélkách auta (předek = 1), `y` v půlšířkách
  (vlevo = 1), `z` v metrech. Kolo je osmiúhelník. Tvar nesmí z kolizního obdélníku vyčnívat víc než o 6 %.
- Výšky se násobí `height_scale` (1,8), ne `car_scale` (2,5): auta jsou o něco nižší než skutečná, aby
  z kokpitu nezakryla ulici.
- Barva dílu: `paint` = lak auta (u hráče a jeho aut lak z garáže), jinak klíč `color.carShape`.
- `metro sync` tvary přeloží do `content/car_meshes.json` (Go `tools/metro/internal/carmesh`): pro každé
  auto seznam čtyřúhelníků (4 rohy, normála, barva). Oba klienti kreslí tatáž data, geometrii nepočítají.
  `metro validate` hlídá neznámý tvar, auto i barvu a rozpočet.
- Rozpočet: nejvýš `max_quads` čtyřúhelníků na auto zblízka a `max_far_quads` z dálky.

## Kreslení
Ve vrstvě, kterou hráč vidí (tunel zvlášť, `specs/camera.md`), se do dohledu detailu kreslí:
1. **Zaparkovaná auta** – tvar svého modelu, lak modelu nebo vlastní z garáže.
2. **Provoz** – tvar `traffic[barva mod počet]` v barvě `color.traffic.bodies`.
3. **Policie** – tvar `police` v `color.police.body`; na střeše maják, při pronásledování bliká
   (`specs/police.md`): svítí střídavě `lampRed` a `lampBlue`, zhaslá lampa je `lampOff`.
4. **Auto hráče** – za autem (v kokpitu ne), s výskokem, přetočením a zatmíváním po vyproštění.
5. **Duchové Spolu** – tvar modelu v laku hráče (F obecný tvar provozu), průhlednost jako dosud.

- Rohy: `x · půldélka`, `y · půlšířka` kolizního obdélníku, `z` v herních metrech od vozovky.
- Světlo plochy: svislá `0,74 + 0,26 · cos` úhlu ke slunci, vodorovná 1,08, mezi nimi podle svislé
  složky normály. Beze stínů na karoserii.
- Dál než `cars.shape.detail_m` od auta hráče se kreslí jen první díl seznamu (`far`), bez kol a drobností.
- Světla: `head` v noci `headNight`, `tail` při brzdění a v noci `brake`.
- Auto letící po nárazu tanku (`specs/ram.md`) se otáčí kolem středu tvaru; podlaha má barvu `under`.
- Všechna auta jsou jedna dynamická síť, tedy jedno kreslení navíc, ne jedno na model.

## Omezení
- Polepy a vlastní kola z garáže (`specs/garage.md`) 3D tvar neukazuje, jen lak.
- Tramvaje, lodě a chodci zůstávají jako dosud.
- Když `car_meshes.json` chybí, klient kreslí původní kvádry.
