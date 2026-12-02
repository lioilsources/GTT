# Pohledy kamery – shora, výš, za autem, z kokpitu

**version: 1** · P2 (jen prezentace; pravidla, fyzika ani uložení hry se nemění, proto bez vektorů) ·
dogfooding 2026-12 · parita F-096 · čísla `content/tuning.yaml` → `camera`, texty `i18n/` (`camera*`)

## Účel
Hráč si vybere, odkud se dívá: zblízka shora (výchozí), shora z větší výšky (vidí širší kus
města), šikmo za autem (3D) nebo z místa řidiče. Pohled mění jen kreslení; jízda, provoz, minihry
a uložení hry běží stejně.

## Pohledy
| id | Název (`i18n`) | Klient | Popis |
|---|---|---|---|
| `topdown` | `cameraTopdown` | F, W | kamera shora (`specs/terrain.md` „Jednotná zobrazená výška a kamera shora“), výchozí (K1 = A) |
| `high` | `cameraHigh` | F, W | kamera shora, šířka pohledu `× camera.high.view_scale` |
| `chase` | `cameraChase` | W | šikmý pohled za autem (`specs/terrain.md` „Šikmý pohled“, „Upřesnění T2“) |
| `cockpit` | `cameraCockpit` | W | první osoba z místa řidiče |

F nemá 3D kameru (F-074 čeká na T4), proto má jen `topdown` a `high`.

### Výš (`high`)
- Stejná kamera shora, jen šířka pohledu je `view_scale`× větší: cíl zoomu podle rychlosti
  `view_width_m.slow + (fast − slow) · k` i `snap` se násobí `view_scale`. Výška kamery `H`,
  extruze budov a promítání reliéfu se nemění (budovy se nakloní stejně jako zblízka, jen jsou menší).
- Přepnutí mezi `topdown` a `high` není skok: šířka pohledu doplyne rychlostí `camera.zoom_follow_rate`.
- Všechno, co se počítá ze šířky pohledu (poloměr viditelnosti pro chodce a provoz, velikost ikon
  a popisků v pixelech na metr), se přepočítá samo. Streamování chunků se nemění: okno
  `streaming` (3 chunky vpřed, 1 vzad a do stran) pokryje i nejširší pohled
  (`view_width_m.fast × view_scale` = 221 m na šířku, na výšku ~490 m, z toho ~350 m před autem).

### Z kokpitu (`cockpit`, jen W)
- **Oko:** `forward_m` před středem auta ve směru vyhlazeného směru kamery (`camera.heading_follow_rate`
  jako shora; při couvání se nedotáčí), ve výšce `z_auta + eye_height_m`, kde `z_auta` je výška
  vozovky pod autem včetně skoku (terén, `specs/terrain.md`) a výskoku (`specs/hop.md`, bez rotace).
  Oddálení na hraně a třes při dopadu (`specs/terrain.md`) kokpit nemá, oko je pevně v autě.
- **Směr:** vodorovně ve směru kamery, skloněný o `pitch_deg` dolů. `fov_deg` platí pro kratší stranu
  obrazovky (na výšku vodorovně) jako u `chase`. Přední rovina ořezu `near_m`; auto nevjede do budovy,
  takže se vnitřky budov neukážou.
- **Auto hráče se nekreslí** (karoserie, obrázek, stín, světla). Ostatní auta, chodci a stromy ano.
- **Blízko a daleko:** jako `chase`, jen hranice detailu je `near_world_m` (místo 300 m); dál
  prstenec `lod/`, mlha a obloha. Zprůhlednění budov mezi kamerou a autem se nepoužívá.
- **Překryvy:** popisky, ikony, trasa GPS, jmenovky Spolu a šipky se promítají jako u `chase`
  (bod dál než hranice detailu nebo za okem se nekreslí). Šipky na okraji (Spolu, sraz) míří od
  kotvy auta na obrazovce podle směru kamery; dopředu je nahoru jako shora.

## Přepínání
- Pořadí v cyklu: `topdown → high → chase → cockpit → topdown` (F: `topdown ↔ high`).
- **Kulaté tlačítko v HUD** (W: dosavadní `btn-camera`, F: nové kulaté tlačítko vedle ostatních)
  přepne na další pohled; ikona ukazuje aktuální pohled, popisek (`title`, F `tooltip`) název dalšího.
- **Dvojí klepnutí dvěma prsty** (W, `specs/terrain.md`) a **klávesa C** (W, klávesnice) = další pohled.
- **Aplikace Nastavení** v telefonu: řádek pro každý pohled klienta, zvolený má ✓.
- Přepnutí za jízdy je okamžité (`high` doplyne šířkou pohledu).

## Uložení volby
Volba je nastavení zařízení, ne hry: uložení hry (`specs/save.md`, P0) se nemění.
- W: `localStorage` `metro:camera` = id pohledu (dosud `topdown` / `chase`, nově i `high`, `cockpit`);
  neznámá hodnota = `topdown`. Ladění `?camera=<id>`.
- F: soubor `camera.json` v dokumentech aplikace, `{"mode": "<id>"}`; chybí, nejde přečíst nebo
  neznámé id (i `chase`, `cockpit`) = `topdown`.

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
