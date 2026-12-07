# Kopce Ria – tři ověřovací trasy (M10-S10, M10-A4)

Účel: Ol1n na telefonu projede tři trasy a potvrdí, že auto vyjede z Lapy do Santa Teresy
a z Cosme Velho na Corcovado bez zaseknutí (`plans/M10_RIO.md` bod 11, akceptace M10-A4).
Trasy jsou v `content/bench/rio-<id>.json` (`specs/bench.md` v2, `oneway: true`) a vedou jen po
ponechaných pozemních ulicích balíčku (`road_keep_names` v `content/cities/rio/city.yaml`).
Trasa končí křižovatkou, silnice na vrchol Corcovada a k vyhlídce Dona Marta jsou slepé: navigace
skončí na rozcestí a dál se jede po jediné silnici do konce (test dojede i ten kus).

| Trasa | Ulice (pořadí jízdy) | Délka | Stoupání | Nejprudší úsek (skutečný) |
|---|---|---|---|---|
| `santa-teresa` | Rua Riachuelo v Lapě → Ladeira de Santa Teresa → Rua Dias de Barros → Rua Almirante Alexandrino (po kolejích tramvaje) → Largo do Guimarães | 1,3 km | 99 m | 16,7 % (Ladeira de Santa Teresa) |
| `corcovado` | Rua das Laranjeiras → Rua Cosme Velho → serpentiny Ladeira do Ascurra → Ladeira dos Guararapes → Silvestre → Estrada das Paineiras lesem k rozcestí Paineiras → Estrada do Corcovado k horní stanici | 8,1 km (rozcestí po 5,7 km) | 562 m | 21,6 % (vlásenky pod vrcholem) |
| `dona-marta` | Silvestre → Estrada das Paineiras → rozcestí Dona Marta → Estrada Mirante Dona Marta k vyhlídce | 1,7 km | 76 m | 17,2 % |

Sklon v HUD je herní (převýšení 2,0, tedy dvojnásobný); strop pro uličky je 33 % herních.

## Odkazy

| Trasa | Jízda | S panelem ladění | Autopilot |
|---|---|---|---|
| Santa Teresa | https://lioilsources.github.io/GTT/?city=rio&route=santa-teresa | [`&debug`](https://lioilsources.github.io/GTT/?city=rio&route=santa-teresa&debug) | [`&bench`](https://lioilsources.github.io/GTT/?city=rio&route=santa-teresa&bench) |
| Corcovado | https://lioilsources.github.io/GTT/?city=rio&route=corcovado | [`&debug`](https://lioilsources.github.io/GTT/?city=rio&route=corcovado&debug) | [`&bench`](https://lioilsources.github.io/GTT/?city=rio&route=corcovado&bench) |
| Dona Marta | https://lioilsources.github.io/GTT/?city=rio&route=dona-marta | [`&debug`](https://lioilsources.github.io/GTT/?city=rio&route=dona-marta&debug) | [`&bench`](https://lioilsources.github.io/GTT/?city=rio&route=dona-marta&bench) |

Autopilot webu (`&bench`) míří 12 m + 0,5 s před auto a ve vlásenkách Corcovada (poloměr 8–10 m)
řeže zatáčku na nižší větev; test jede s bližším cílem (5 m) a pomaleji v zatáčkách (6 m/s).

## Na co se dívat

- **Do kopce s plným plynem** – auto se z klidu rozjede i na nejprudším úseku (33 % herních)
  a vyjede ho; tachometr do kopce klesá, z kopce drží cestovní rychlost.
- **Stání v kopci** – pusť plyn na nejprudším místě: auto stojí, nesjíždí (po 1,5 s bez brzdy
  přijde vyproštění, to je pravidlo `specs/flow.md`, ne sjíždění).
- **Serpentiny** – Ladeira do Ascurra, Estrada das Paineiras a vlásenky pod vrcholem: silnice bez
  děr mezi hranami, terén vedle vlásenky může být stěna (dvě větve ~10 m od sebe, 7 m výšky nad
  sebou; mřížka 8 m je neunese, auto tam jede po profilu silnice). Na hrbolech Paineiras auto
  při 14 m/s krátce poskočí.
- **Vrchol** – otočka u horní stanice, pohlednice Corcovado (`corcovado_summit`), výhled na
  lagunu a záliv; socha jen jako malá silueta na pohlednici (X7).
- **Santa Teresa** – podél tramvajové trati po Rua Almirante Alexandrino, Lapské oblouky dole.

## Automatická kontrola

`web/test/rioHills.test.ts` pustí autopilota po všech třech trasách na skutečném balíčku bez
vykreslování a hlídá 0 vyproštění, 0 přeskoků autopilota a 0 pádů do vody; na nejprudších 60 m
každé trasy se auto rozjede z klidu s plným plynem a úsek vyjede, a v klidu bez plynu se nepohne.
Na syntetické trati to samé hlídají scénáře `climb_33` a `hold_33` (`specs/terrain.md`, oba klienti).
Čísla vypíše `HILLS_REPORT=<soubor> npx vitest run test/rioHills.test.ts`.

Výsledek 2026-12-07 (balíček `pack-rio-de9a6b4b9541`):

| Trasa | Čas | Rychlost min / max | Stoupání | Skoky | Rozjezd z klidu na nejprudším úseku (120 m) | Posun v klidu | Vyproštění, přeskoky, voda |
|---|---|---|---|---|---|---|---|
| `santa-teresa` | 121 s | 5,9 / 14,2 m/s | 99 m | 0 | 33 %, 8,6 s | 0 m | 0, 0, 0 |
| `corcovado` | 725 s | 1,9 / 14,8 m/s | 562 m | 44 | 43 %, 9,2 s | 0 m | 0, 0, 0 |
| `dona-marta` | 135 s | 5,9 / 14,6 m/s | 76 m | 8 | 34 %, 8,6 s | 0 m | 0, 0, 0 |

Skoky na `corcovado` jsou krátké odskoky na hrbolech Paineiras (silnice souběžně s Rua Almirante
Alexandrino) a ve vlásenkách pod vrcholem. Ověření na telefonu (M10-A4) zůstává na Ol1novi.
