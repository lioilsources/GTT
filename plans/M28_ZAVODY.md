# M28 – Závody (pod-plán)

Plán: `Prompts/10-METROPOLE_RACES_PLAN.md` (Z1–Z15, odpovědi Ol1na K1–K8 a defaulty K7–K13
v kap. 15). Spec: `specs/race.md` (P0 modul `race`), dál `specs/economy.md`, `specs/save.md`,
`specs/coop.md` (protokol 6), `specs/citypack.md` (`races.pb`) ve vyšších verzích.
Postup v každé fázi: sdílená vrstva (`shared/…`) → W (`web/…`) → F (`flutter/…`), párové PR
hned po sobě; parita od prvního volného F-id v `parity.yaml`. Build na TestFlight a vydání jen na
pokyn Ol1na.

| Fáze | Obsah | Stav |
|---|---|---|
| R0 | vypínač provozu (auta, tramvaje, policie), Nastavení, oba klienti (kap. 11) | todo |
| R1 | tratě NYC a Prahy: `races.yaml`, schéma, stavba a validace v `citypack`, `races.pb`, náhledy (kap. 4) | todo |
| R2 | závod sám proti počítači (W, pak F): P0 `race` a vektory, rošt, semafor, čára, věž pořadí, výsledky, licence, odměna, uložení, aplikace Závody, mapa (kap. 3, 5–9) | todo |
| R3 | tratě zbylých 20 měst, nové balíčky (kap. 4.5) | todo |
| R4 | závody Spolu: protokol 6, server (jeden závod na město, plno, meze, rekordy tratí) (kap. 10) | todo |
| R5 | výzvy a trofeje: `INVITE_RACE` s tratí, odveta, poháry, Pas, Polička, vypínač nabídek, pódium (kap. 8) | todo |
| R6 | ladění: úrovně počítače, odměny, čitelnost čáry, výkon, ovladač | todo |
| R7 | srážky (derby): op `damage`, nárazy v `aiPos`, fyzika, HUD poškození, sestřely (kap. 6a) | todo |

Pořadí (kap. 13): R0 hned a samostatně; R1 → R2; R3 vedle R4; pak R5 a R7 (R7 sám proti
počítači smí hned po R2); R6 nakonec.

## Rozhraní mezi fázemi

- **Tvar trati pro P0** (R1 ↔ R2): uzavřená lomená čára v dm (`x, y` po bodech) s vrstvou
  každého bodu, kontroly jako indexy bodů čáry a kumulovaná délka v dm, počet kol. Kontrola 0 =
  startovní čára (bod 0). Přesný tvar vstupu P0 popisuje `specs/race.md`; `races.pb` (R1) ho
  musí dát beze ztrát.
- **Server** (R4) používá Go implementaci P0 (`server/coop/internal/race`): fáze, pořadí, meze.

## Stav (2026-12-19)

| Fáze | PR | Stav |
|---|---|---|
| R0 | – | todo |
| R1 | shared/races-tracks, web/races-tracks-test | čeká na Ol1na (náhledy, K10) |
| R2 | – | todo |
| R3 | – | todo |
| R4 | – | todo |
| R5 | – | todo |
| R6 | – | todo |
| R7 | – | todo |
