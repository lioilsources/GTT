# M30 – Tepny města (pod-plán)

Plán: `Prompts/12-METROPOLE_ARTERIES_PLAN.md` (A1–A9, odpovědi Ol1na v kap. 13). Specifikace: `specs/citypack.md` v9
„Tepny“, `specs/artery.md`. Postup v každé fázi: `shared/…` → `web/…` a `flutter/…` → parita.

| Fáze | Stav |
|---|---|
| V0 prototyp a měření | hotovo 31. 12. 2026 (pipeline, W); ve vydávaných balíčcích se nic nemění |
| V1 formát, ostrůvky, validace | hotovo 1. 1. 2027 (`specs/citypack.md` v10); Praha i Tokio projdou celým `build` |
| V2–V8 | nezačato |

## Výsledek V0
| | Praha dnes | Praha s tepnami | Tokio dnes | Tokio s tepnami |
|---|---|---|---|---|
| Rámec / plný detail, km² | 30 / 30 | 285 / 89 | 48 / 48 | 283 / 104 |
| Tepny, km (po směrech) | – | 224 | – | 299 |
| Balíček, MB | 3,6 | **10,0** | 8,0 | **21,1** |
| Hran sítě | 14 432 | 17 674 | 40 653 | 44 764 |
| Načtení města (Node, M2), ms | 63 | 84 | 126 | 139 |
| Paměť města po načtení, MB | 45 | 58 | 108 | 123 |
| Snímek ve 140–160 km/h (Chrome na Macu, 412 × 915), p50 / p99 ms | – | 16,7 / 19 | – | 16,7 / 21 |

Odhad plánu (10 a 22 MB) sedí. Paměť +28 % a +13 % je v rozpočtu (+30 %). Načtení sítě Prahy je o 33 % delší,
v absolutních číslech o 21 ms; celý start hry a **telefony změřené nejsou** (V2).

**Jízda** (`web/test/arteries.test.ts`, bez provozu): Městský okruh 38 a 39 km, C1 15 a 14 km, C2 57 km, vždy oba
směry, 100 km/h i boost. 12 jízd, 0 vyproštění, 0 pádů, nejvýš 226 km/h (z kopce), nejdál 7 m od osy.
Pražský okruh trvá 24 min základním tempem a 14 min s boostem.

## Co V0 ukázala
- **Rámec nesmí říznout křižovatku.** Nakreslené rámce ořezaly nájezd Kbelská–Cínovecká a trasu Wangan, okruhy
  se pak neuzavřely. Praha posunutá o 700 m na sever, Tokio až o 900 m na jih. V1: `validate` okruhu z `rings`.
- **Městský okruh na východě není dostavěný.** Uzavírá ho Kbelská a Průmyslová (`fast_names`).
- **V Tokiu jsou tepny jen dálnice Shuto.** Třída `trunk` jsou tam ulice se semafory.
- **Skládané křižovatky:** na 11 hranách v Tokiu výšky nevyjdou do povoleného sklonu (Nishi-Shinjuku,
  Kitanomaru, Itabashi). Zůstaly sjízdné (V1). Praha žádnou nemá.
- **Výpočet výšek** jde pro tepny sítí tam a zpět a nestojí na místě: Tokio 2,5 min. Pro dnešní města beze změny
  (Praha bajt po bajtu stejná). Zrychlit tak jde i je, výsledek se ale nepatrně změní.
- **Lampy a zaparkovaná auta** z jednoho směru stály na pruzích druhého směru.
- **Sjezd ve 220** po estakádě netrefí ani pilot, zpomaluje před ním na 100.

## Co přidala V1
- **Ostrůvky:** Letňany, Barrandovské terasy, soutok v Lahovicích; Tatsumi, Odaiba, Kasai.
- **`validate`** hlídá uzavření okruhů oběma směry a cestu na ostrůvky a zpět.
- **Řeky** klesají po trase: jedna hladina Vltavy topila most Barikádníků.
- **Nishi-Shinjuku a tunel Yamate:** strmé rampy do 20 % zůstávají sjízdné, schod ve výšce se rozloží na
  10 m, mostovka u portálu smí být nízko nad ulicí. Výjimka `low_deck_samples: 6` platí jen pro Tokio.

## V2–V4

- Praha 10,1 MB a Tokio 21,3 MB jsou vydané balíčky (`packs.lock`): `citypack -arteries publish <město>`.
- Směry tepen se v datech ve hře překrývaly (pruhy jsou 2,5× širší); `spread.go` je odsune.
- Sjezd z tepny se bere, jen když je o `layers.artery_keep_m` blíž; jinak auto zůstane na tepně.
- Modely památek, ke kterým chybí zdrojový soubor, se berou z dosud vydaného balíčku.
- Server Spolu počítá s celým rámcem (`metro gen`, `frame.geojson`).
- Neuděláno: zvuk rychlosti, odjezd kamery, měření na telefonech.

## Jak to spustit
```
run/bin/citypack -arteries build prague      # → build/packs-arteries/prague
(cd web && npx vitest run test/arteries.test.ts)
(cd web && NODE_OPTIONS=--expose-gc npx tsx scripts/packLoad.ts ../build/packs-arteries/prague)
```
Obrázky a časy snímků: `web/scripts/arteryLook.ts`.
