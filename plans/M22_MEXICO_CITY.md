# M22 – Mexico City (pod-plán)

Další město, pokyn Ol1na 2026-12-17 („Přidej Bombaj, Mexico City, Miami, Sydney, Soul, Káhira
a Bangkok“). Mexico City z lavičky náhradníků METROPOLE_PLAN 5.6: jízda **vpravo**, metrické
jednotky, rovinatá pánev bývalého jezera ve výšce asi 2 240 m, koloniální Centro Histórico
z červeného tezontle, široký Paseo de la Reforma s kruhovými objezdy a pomníky, zelené ulice
Romy a Condesy a les Chapultepec s hradem na kopci. Rozsah jako Buenos Aires
(`plans/M20_BUENOS_AIRES.md`). M22 má paritu **F-211** a styl **R**.

**Cíl:** jezdit po Paseo de la Reforma od Andělu nezávislosti k Chapultepecu, Avenidou Juárez
podél Alamedy k Palacio de Bellas Artes a Torre Latinoamericana, ulicemi Centra k Zócalu,
katedrále a Templo Mayor, přes Roma a Condesa kolem Parque México a nahoru k hradu
Chapultepec a Museo Nacional de Antropología, ve vlastním stylu, se všemi funkcemi ostatních
měst, s terénem, vodou a zelení (M5), pasem s 25 pohlednicemi a stanicemi metra jako rychlým
přesunem. iPad 6. gen. musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–09 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity). Mexico City bude
placený balíček (`docs/city-purchases.md`).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Mexico City** (`content/cities/mexicocity/`): oblast X1, 25 hero památek
   s pohlednicí, spoty pro obecné minihry (hry z katalogu bez městských omezení a bez kvízu),
   garáž, 2 budky, 12 vstupů do metra, 8 fotomíst, 4 občerstvení (taquería, tamales), 3 suvenýry,
   bar (cantina v Centru). Bez přístavišť (X9). Celá pipeline M5 (výšky, voda, zeleň, stromy,
   štěrbiny); terén je rovina s kopcem Chapultepec (X10). `citypack validate mexicocity` projde,
   balíček je v `packs.lock`; hlídá se velikost (X11).
   Návrh 25 památek (upřesní se podle dat a X7): Zócalo, Catedral Metropolitana, Templo Mayor, Palacio de Bellas Artes, Torre Latinoamericana, Palacio Postal, Casa de los Azulejos, Alameda Central, Anděl nezávislosti, Monumento a la Revolución, hrad Chapultepec, Museo Nacional de Antropología, jezero Chapultepec, Plaza Garibaldi, Antiguo Colegio de San Ildefonso, Palacio de Iturbide, Museo Franz Mayer, La Profesa, Mercado de San Juan, Parque México, Plaza Río de Janeiro, Fuente de Cibeles, Diana Cazadora, Monumento a Cuauhtémoc, Glorieta de Insurgentes.
2. **Mexico City v klientech** (parita F-211): registrace města (`CityId`), F balíček nabízí ke
   stažení (`specs/cities.md`), W ho stahuje jako ostatní; paleta `color.city.mexicocity`,
   přepínače stylu po městech; soak přepínání všech měst.
3. **Styl R – tezontle a papel picado** (`specs/style.md`): rudohnědý sopečný tezontle a šedý
   kámen cantera Centra, sytá růžová (rosa mexicano), žluté a okrové zdi, aksamitníková oranž
   cempasúchil, jakarandová fialová jen na stromy, prašně světlý asfalt a ostré vysokohorské
   světlo; plné ploché výplně, vržené stíny a zebry. Oproti P (Buenos Aires) sytější teplé zdi
   a červený kámen místo krémové omítky. V1 = paleta; vlastní efekt (stíny vystřihovaných
   praporků papel picado přes ulice, bez textu) až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image, ne FLUX):** style check R,
   25 pohlednic `assets/postcards/mexicocity/<id>.png`, textury `assets/cities/mexicocity/`,
   fotomísta `assets/photos/mexicocity/`, suvenýry, portréty NPC `assets/npc/mexicocity/`, sprity
   místních aut. Bez čitelného textu, log (ani piktogramů stanic metra), vlajek a politických
   symbolů; lebky jen jako lidový dekor, bez náboženských motivů.
5. **Místní vozidla** (`content/cars/`): fiktivní růžovobílé taxi, zelený microbús (pesero)
   a tříkolka s pojízdným stánkem jako kulisa. Do té doby v Mexico City parkuje 12 obecných aut
   (`tags` obsahuje `mexicocity`).
6. **Místní minihra** (X8, rozhodnutí Ol1na 2026-12-18): **lotería** (`specs/minigames/loteria.md`,
   parita F-210): vlastní sada 54 obrázkových karet (vlastní náměty a jména, ne klasická chráněná sada),
   tabulka 4 × 4 proti třem NPC, tři kola, bez sázek (R11); spot `santo_domingo_loteria` na Plaza de
   Santo Domingo. Balero a trompo zůstávají nápady.
7. **Skity a pas Mexico City** (`content/npc/skits/*`, `city: mexicocity`), portréty z bodu 4.
8. **Rádio:** `content/radio/jokes.mexicocity.yaml` (lidové mexické vtipy a příběhy o Pepitovi,
   převyprávěné, bez politiky a fotbalových klubů), namluvení offline na SPARKu
   (`tools/radio/voice.py`), španělsky s mexickou výslovností.
9. **Spolu:** místnost Mexico City (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate mexicocity` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Mexico City na obou referenčních telefonech na Reformě a v Centru; iPad 6. gen.
  hratelný na Q0 (`specs/quality.md` v2).
- Přepnutí všech měst 10× bez pádu.
- 25 pohlednic Mexico City v pasu, žádná bez obrázku.
- Matice parity pro rozsah M22 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | Centro Histórico (Zócalo, katedrála, Templo Mayor, Madero, Garibaldi), Alameda Central a Bellas Artes, Juárez a Zona Rosa, Tabacalera s Monumento a la Revolución, Paseo de la Reforma po Chapultepec, Cuauhtémoc, Roma a Condesa, východní část lesa Chapultepec s hradem a Museo Nacional de Antropología; asi 35 km². Coyoacán, Xochimilco, Tlatelolco a bazilika Guadalupe až v rozšíření |
| X2 | Start | Paseo de la Reforma u Andělu nezávislosti směr severovýchod k Alamedě |
| X3 | Styl | R – tezontle a papel picado (jiný než A–Q) |
| X4 | Výšky budov | Overture, pak GHSL (`height_sources: [overture, ghsl]`, od 2026-12-18), default 12 m jen kde chybí obojí; terén AWS Terrain Tiles (povrchový model, krok `clean`) |
| X5 | Jména podniků | fiktivní (R10); kostely, muzea, pomníky, trhy a parky skutečným jménem; Casa de los Azulejos jen jako dům, bez restaurace v něm; bez hotelů, obchodních domů a bank |
| X6 | Jména ulic | španělsky z Overture (`name_langs: [es]`); titulky pohlednic španělsky, v češtině „Mexico City“ |
| X7 | Citlivá místa | bez Palacio Nacional, Senátu, Los Pinos a vojenského Campo Marte; Zócalo jen jako náměstí bez obří vlajky; Anděl nezávislosti a Monumento a la Revolución jen jako architektura; katedrála a kostely jen zvenku; Tlatelolco (1968) mimo oblast |
| X8 | Místní minihry | otevřené, rozhodne Ol1n; výchozí kandidát lotería, dál balero a trompo |
| X9 | Rychlý přesun | stanice metra (`kind: subway`, jen jméno stanice, bez piktogramů a log), taxi ano; pruhy Metrobúsu jsou běžné silnice; trajinery v Xochimilku mimo oblast, přístaviště nejsou |
| X10 | Terén a voda | rovina pánve, kopec Chapultepec s hradem; jezera v Chapultepecu a fontány podle Overture, jiná voda není |
| X11 | Hustota a velikost | strop velikosti balíčku 40 MB, cíl pod 12 MB |
| X12 | Jazyk rádia | španělština (`es`, mexická) |

## Stav (2026-12-17)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | shared/mexicocity-pack, shared/mexicocity-ghsl | čeká na Ol1na (pack-mexicocity-6f794febed30 s výškami GHSL, 2,5 MB, validate projde; oblast 28 km², převýšení terénu 1,0) |
| 2 klienti | #731 #734 #735 | čeká na Ol1na (parita done ve W i F; placený balíček ke stažení city-mexicocity-b2b533993833, paleta R, F-211) |
| 3 styl R | shared/mexicocity-clients | paleta V1 (`color.city.mexicocity`, `specs/style.md`); vlastní efekt čeká na style check |
| 4 grafika | – | čeká |
| 5 auta | – | čeká |
| 6 minihry | #732, #740, #743, #748, shared/loteria-done | čeká na Ol1na (lotería F-210 v obou klientech, vektory shodné; zahrát si a posoudit tempo a obtížnost) |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |

## Známé (otevřené po bodech 1–2)

- **Most #2883** (bez jména): skriptovaný řidič má na mostovce mezeru pod autem až 13 m
  v obou směrech (`web/test/bridges.test.ts`, `KNOWN`); oprava balíčku otevřená.
- **Voda:** jen jezera v Chapultepecu a fontány, břehů je proto málo jako v Teheránu.

## Rozhodnutí Ol1n 2026-12-18 („1 ano 2 ano 3 b 4 ano 5 c 6 ano 7 ano 8 ano 9 ano 10 ano 11 ano“)

- X8: místní minihra **lotería** (vlastní obrázky, ne chráněná sada).
