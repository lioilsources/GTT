# M20 – Buenos Aires (pod-plán)

Další město, pokyn Ol1na 2026-12-11 („pridej Havanu, Pariz, Londyn a Berlin“, „a Rim“). Buenos
Aires: jízda **vpravo**, metrické jednotky, rovinaté město na březích Río de la Plata, pravoúhlá síť
blokových ulic, nejširší třída světa Avenida 9 de Julio s Obeliskem, pařížské fasády Recolety
a Avenida de Mayo, barevné plechové domky La Boca, cihlové doky Puerto Madera. Rozsah jako
Hongkong a Havana (`plans/M11_HONGKONG.md`, `plans/M13_HAVANA.md`); souběžně staví další města
jiné sessions. M20 má paritu **F-187** a styl **P**.

**Cíl:** jezdit po Avenidě 9 de Julio k Obelisku a Teatru Colón, po Avenidě de Mayo od Plaza de
Mayo k Plaza del Congreso, Microcentrem do Retira a Recolety k hřbitovu a Floralis Genérica,
přes doky Puerto Madera kolem Puente de la Mujer, po dlažbě San Telma k Plaza Dorrego a dolů do
La Boca ke Caminitu a La Bombonera, ve vlastním stylu, se všemi funkcemi ostatních měst,
s terénem, vodou a zelení (M5), pasem s 25 pohlednicemi a stanicemi Subte jako rychlým přesunem.
iPad 6. gen. musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–07 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Buenos Aires** (`content/cities/buenosaires/`): oblast X1, 25 hero památek
   s pohlednicí, spoty pro obecné minihry (14 her z katalogu bez městských omezení a bez kvízu),
   garáž, 2 budky, 12 vstupů do Subte, 8 fotomíst, 4 občerstvení, 3 suvenýry, bar (milonga
   v San Telmu). Bez přístavišť (X9). Celá pipeline M5 (výšky, voda, zeleň, stromy, štěrbiny).
   `citypack validate buenosaires` projde, balíček je v `packs.lock`; hlídá se velikost (X11).
2. **Buenos Aires v klientech** (parita F-187): registrace města (`CityId`), F bundluje balíček
   (`bundle_cities`), W ho stahuje jako ostatní; paleta `color.city.buenosaires`, přepínače stylu
   po městech; soak přepínání všech měst.
3. **Styl P – tango a filete porteño** (`specs/style.md`): krémová omítka a pařížský pískovec,
   kobaltová, červená, žlutá a zelená z plechových domků Caminita jako akcenty fasád, kalně hnědá
   řeka, tmavě okrový asfalt, jakarandová fialová, břidlicové mansardy; plné ploché výplně,
   vržené stíny a zebry. V1 = paleta; vlastní efekt (filetové ornamenty na štítech bez textu) až
   se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image):** style check P, 25 pohlednic
   `assets/postcards/buenosaires/<id>.png`, textury `assets/cities/buenosaires/`, fotomísta
   `assets/photos/buenosaires/`, suvenýry, portréty NPC `assets/npc/buenosaires/`, sprity
   místních aut. Bez čitelného textu, log, vlajek, klubových barev a znaků, politických symbolů.
5. **Místní vozidla** (`content/cars/`): fiktivní černožluté taxi porteño, barevně malovaný
   městský autobus s filetovými ornamenty (colectivo), starší rodinný sedan ze sedmdesátých let.
   Do té doby v Buenos Aires parkuje 12 obecných aut (`tags` obsahuje `buenosaires`).
6. **Místní minihry** (rozhodnutí Ol1na 2026-12-12, X8): staví se **truco**
   (`specs/minigames/truco.md`, F-192): argentinské truco se 40 kartami, jeden na jednoho (zdůvodnění
   ve specifikaci), truco/retruco/vale cuatro a envido, do 15. Tango krok a penalty na plácku zůstávají
   nápady.
7. **Skity a pas Buenos Aires** (`content/npc/skits/*`, `city: buenosaires`), portréty z bodu 4.
8. **Rádio:** `content/radio/jokes.es.yaml` (lidové argentinské vtipy a anekdoty, převyprávěné,
   bez politiky a fotbalových klubů), namluvení offline na SPARKu (`tools/radio/voice.py`),
   španělsky s porteño přízvukem.
9. **Spolu:** místnost Buenos Aires (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate buenosaires` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Buenos Aires na obou referenčních telefonech na 9 de Julio a v Microcentru;
  iPad 6. gen. hratelný na Q0 (`specs/quality.md` v2).
- Přepnutí všech měst 10× bez pádu.
- 25 pohlednic Buenos Aires v pasu, žádná bez obrázku.
- Matice parity pro rozsah M20 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | Microcentro a Plaza de Mayo, Avenida de Mayo po Plaza del Congreso, Avenida 9 de Julio s Obeliskem a Teatrem Colón, San Telmo, Constitución, La Boca po Riachuelo, Puerto Madero s okrajem Reserva Ecológica, Retiro, Recoleta a jižní okraj Palerma (Floralis Genérica), přes Reserva Ecológica k břehu Río de la Plata; asi 37 km². Palermo s parky a Belgrano až v rozšíření |
| X2 | Start | Avenida 9 de Julio u Avenidy de Mayo, směr sever k Obelisku |
| X3 | Styl | P – tango a filete porteño (jiný než A–O; oproti J Paříž teplejší okrový podklad a pestré akcenty La Boca) |
| X4 | Výšky budov | Overture, default 18 m (souvislé bloky o šesti až osmi patrech); terén AWS Terrain Tiles (povrchový model, krok `clean`) |
| X5 | Jména podniků | fiktivní (R10); památky skutečným jménem, stadion lidovým jménem místa „La Bombonera“ bez jmen klubů, knihkupectví v divadle jako „Teatro Grand Splendid“, historické kavárny jen popisně |
| X6 | Jména ulic | španělsky z Overture (`name_langs: [es]`); titulky pohlednic španělsky, v češtině „Buenos Aires“ |
| X7 | Citlivá místa | bez sídla vlády (Casa Rosada) a budovy Kongresu jako památek; Plaza de Mayo a Plaza del Congreso jen jako náměstí, bez vlajek, politických nápisů a nástěnných maleb s politikou |
| X8 | Místní minihry | rozhodnuto 2026-12-12: truco (F-192) v obou klientech; tango a penalty zůstávají nápady |
| X9 | Rychlý přesun | stanice Subte (`kind: subway`, jen jméno stanice, bez log), taxi ano; trajekty přes Río de la Plata (Colonia) vedou mimo oblast, přístaviště nejsou |
| X10 | Řeka | Río de la Plata jako moře (`sea`) podle dat Overture, Riachuelo jako řeka; Reserva Ecológica jako zeleň a laguny |
| X11 | Hustota a velikost | strop velikosti balíčku 40 MB, cíl pod 12 MB |
| X12 | Jazyk rádia | španělština (`es`, rioplatense) |

## Stav (2026-12-11)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #632 | čeká na Ol1na (balíček v packs.lock, validate projde) |
| 2 klienti | #632 #633 #634 | čeká na Ol1na (parita done ve W i F) |
| 3 styl P | – | paleta připravená (fragment), čeká na bod 2 |
| 4 grafika | – | čeká |
| 5 auta | #682, #692, #693 | čeká na Ol1na (Ceibo 78 Taxi, Jacarandá 60 Colectivo a Ombú 71; parita F-202 done) |
| 6 minihry | #668, #671, #672 | truco v obou klientech (F-192), čeká na zahrání |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |

## Známé (otevřené po bodech 1–2)

- **Podjezd v Retiru:** hrana 10981 pod nepojmenovanou mostovkou 10982, řidič testu potřebuje
  záchranu (`web/test/bridges.test.ts`, `KNOWN_UNDER`).
- **Trajekty do Colonie:** `ferries.pb` nese jména dopravců z Overture; klienti je nezobrazují.
