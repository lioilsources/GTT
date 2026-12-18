# M23 – Miami (pod-plán)

Další město, pokyn Ol1na 2026-12-17 („Přidej Bombaj, Mexico City, Miami, Sydney, Soul, Káhira
a Bangkok“). Miami: jízda **vpravo**, míle a mph (`units: imperial` jako New York), ploché
pobřeží u Biscayne Bay, art deco a MiMo hotely na Ocean Drive, dlouhé hráze (causeways) mezi
ostrovy, skleněné věže Brickellu a kubánská Little Havana. Rozsah jako Buenos Aires
(`plans/M20_BUENOS_AIRES.md`), imperiální jednotky z New Yorku (`plans/M2_NYC.md`). M23 má paritu
**F-212** a styl **S**.

**Cíl:** jezdit po Ocean Drive kolem plavčických věží a art deco hotelů, po Collins Avenue
a Lincoln Road, přes MacArthur Causeway a Watson Island do Downtownu k Bayfront Parku a Freedom
Tower, po Brickell Avenue mezi věžemi, po Calle Ocho Little Havanou k Domino Parku a do Wynwoodu
k malovaným zdem, ve vlastním stylu, se všemi funkcemi ostatních měst, s terénem, vodou a zelení
(M5), pasem s 25 pohlednicemi a stanicemi Metrorailu a Metromoveru jako rychlým přesunem.
iPad 6. gen. musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–09 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity). Miami bude placený
balíček (`docs/city-purchases.md`).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Miami** (`content/cities/miami/`): oblast X1, 25 hero památek s pohlednicí, spoty
   pro obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky,
   12 vstupů do Metrorailu a Metromoveru (jen jména stanic), 8 fotomíst, 4 občerstvení (kubánské
   okénko s kávou), 3 suvenýry, bar (South Beach). Bez přístavišť (X9). Celá pipeline M5 (výšky,
   voda, zeleň, stromy, štěrbiny), hráze přes záliv jako dlouhé mosty. Míle a mph
   (`units: imperial`). `citypack validate miami` projde, balíček je v `packs.lock`; hlídá se
   velikost (X11).
   Návrh 25 památek (upřesní se podle dat a X7): art deco řada Ocean Drive, plavčické věže v Lummus Parku, South Pointe Park a molo, Lincoln Road, Española Way, Bass Museum, Collins Park, Flamingo Park, MacArthur Causeway, Venetian Causeway, Watson Island, Freedom Tower, Bayfront Park, Pérez Art Museum, muzeum vědy v Museum Parku, Olympia Theater, Gesu Church, Miami Tower, Brickell Key, řeka Miami, Domino Park, Tower Theater na Calle Ocho, malované zdi Wynwoodu, Design District, centrum múzických umění.
2. **Miami v klientech** (parita F-212): registrace města (`CityId`), F balíček nabízí ke stažení
   (`specs/cities.md`), W ho stahuje jako ostatní; paleta `color.city.miami`, přepínače stylu po
   městech; soak přepínání všech měst.
3. **Styl S – MiMo a soumrak** (`specs/style.md`): jasně bílý beton tropického modernismu,
   tyrkysová laguna, plameňáková růžová, mátová a citronová na fasády, palmová zeleň, písek
   pláží, soumrakový přechod oranžové do fialové na obloze; plné ploché výplně, vržené stíny
   a zebry. Oproti I (Havana) světlý bílý podklad a tyrkys místo vybledlých koloniálních pastelů,
   oproti H (Hongkong) bez neonové noci. V1 = paleta; vlastní efekt (soumrakový gradient a odlesk
   na vodě) až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image, ne FLUX):** style check S,
   25 pohlednic `assets/postcards/miami/<id>.png`, textury `assets/cities/miami/`, fotomísta
   `assets/photos/miami/`, suvenýry, portréty NPC `assets/npc/miami/`, sprity místních aut.
   Bez čitelného textu, log, neonových nápisů hotelů, vlajek a politických symbolů; malby
   ve Wynwoodu jen jako abstraktní barevné plochy (žádné kopie skutečných děl).
5. **Místní vozidla** (`content/cars/`): fiktivní pastelový kabriolet z osmdesátých let, retro
   městský trolley (minibus ve tvaru tramvaje) a pick-up plavčíků s majákem. Do té doby v Miami
   parkuje 12 obecných aut (`tags` obsahuje `miami`).
6. **Místní minihra** (X8, rozhodnutí Ol1na 2026-12-18): **kubánské domino** – hotová hra Havany
   (`specs/minigames/domino.md` v1, parita F-190: dvojitá devítka, dvojice 2 na 2, deset kamenů, bez
   dobírání, do 100 bodů) beze změny pravidel; katalog ji vede pro Havanu i Miami, spot
   `maximo_gomez_domino` u stolků Domino Parku (Máximo Gómez Park) na Calle Ocho. Jai alai a plážový
   volejbal zůstávají nápady.
7. **Miamské skity a pas** (`content/npc/skits/*`, `city: miami`), portréty z bodu 4; titulky
   pohlednic anglicky v obou jazycích.
8. **Rádio:** `content/radio/jokes.miami.yaml` (lidové floridské vtipy a anekdoty, převyprávěné,
   bez politiky a kubánské politiky), namluvení offline na SPARKu (`tools/radio/voice.py`),
   anglicky (X12).
9. **Spolu:** místnost Miami (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate miami` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Miami na obou referenčních telefonech na Ocean Drive a v Brickellu; iPad 6. gen.
  hratelný na Q0 (`specs/quality.md` v2).
- Rychlosti v mph; přepnutí všech měst 10× bez pádu.
- 25 pohlednic Miami v pasu, žádná bez obrázku.
- Matice parity pro rozsah M23 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | South Beach od South Pointe po 23rd Street (Ocean Drive, Collins, Washington Avenue, Lincoln Road, Flamingo Park), MacArthur Causeway s Watson Island, Venetian Causeway, Downtown (Bayfront Park, Freedom Tower, Museum Park), Brickell, Little Havana po Calle Ocho a Domino Park, Overtown, Wynwood a Design District na jihu; asi 38 km² včetně zálivu mezi hrázemi. Coconut Grove, Vizcaya a Key Biscayne až v rozšíření |
| X2 | Start | Ocean Drive u 5th Street směr sever podél pláže |
| X3 | Styl | S – MiMo a soumrak (jiný než A–R) |
| X4 | Výšky budov | Overture, default 12 m (nízké art deco hotely, věže Brickellu a Downtownu z Overture); terén AWS Terrain Tiles (povrchový model, krok `clean`), rovina těsně nad mořem |
| X5 | Jména podniků | fiktivní (R10); art deco hotely jen jako budovy bez jména, aréna u zálivu bez sponzorského jména, parky, muzea a kostely skutečným jménem; bez bank, klubů a obchodních domů |
| X6 | Jména ulic | anglicky z Overture (`name_langs: [en]`), Calle Ocho jako přezdívka SW 8th Street; titulky pohlednic anglicky v obou jazycích |
| X7 | Citlivá místa | bez základny pobřežní stráže na Miami Beach, federálního soudu a vládních budov; Freedom Tower jen jako architektura bez vlajek a politického výkladu; žádné vlajky ani politické symboly (ani kubánské) |
| X8 | Místní minihry | otevřené, rozhodne Ol1n; výchozí kandidát kubánské domino, dál jai alai a plážový volejbal |
| X9 | Rychlý přesun | stanice Metrorailu a Metromoveru (`kind: subway`, jen jméno stanice, bez log), taxi ano; pravidelné trajekty přes záliv nejezdí, přístaviště nejsou |
| X10 | Voda | Atlantik a Biscayne Bay jako moře (`sea`) podle dat Overture, řeka Miami jako řeka, umělé ostrovy (Venetian Islands) a hráze jako mosty |
| X11 | Hustota a velikost | strop velikosti balíčku 40 MB, cíl pod 12 MB |
| X12 | Jazyk rádia | angličtina (`en`, floridská); španělština jako druhá varianta, jen když na ni Ol1n kývne |

## Stav (2026-12-17)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | shared/miami-pack | čeká na Ol1na (pack-miami-7196989a516b, 2,3 MB, validate projde; oblast 38 km², převýšení terénu 1,0) |
| 2 klienti | shared/miami-clients, flutter/miami-clients, web/miami-clients | wip (placený balíček ke stažení city-miami-c13d5d5dfacb) |
| 3 styl S | shared/miami-clients | paleta V1 (`color.city.miami`, `specs/style.md`); vlastní efekt čeká na style check |
| 4 grafika | – | čeká |
| 5 auta | – | čeká |
| 6 minihry | shared/miami-domino | čeká na Ol1na (domino F-190 sdílené s Havanou, spot maximo_gomez_domino, balíček 440fc59f3de4; zahrát si a posoudit) |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |

## Rozhodnutí Ol1n 2026-12-18 („1 ano 2 ano 3 b 4 ano 5 c 6 ano 7 ano 8 ano 9 ano 10 ano 11 ano“)

- X8: místní minihra **kubánské domino**.
- X12: rádio anglicky i španělsky (`en` + `es`).
