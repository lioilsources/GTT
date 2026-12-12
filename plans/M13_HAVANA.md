# M13 – Havana (pod-plán)

Nové město, pokyn Ol1na 2026-12-11 („pridej Havanu, Pariz, Londyn a Berlin“, „a Rim“). Havana
(La Habana): jízda **vpravo**, nízká koloniální a eklektická zástavba, moře podél celého Malecónu,
záliv s pevnostmi a tunelem, klasická auta. Rozsah jako Hongkong (`plans/M11_HONGKONG.md`) a Rio
(`plans/M10_RIO.md`); souběžně staví ostatní města jiné session. M13 má paritu **F-180…F-199**
a styl **I**.

**Cíl:** jezdit po Malecónu od Prada do Veda, Starou Havanou kolem Capitolia a Plaza de Armas,
Vedadem po Plaza de la Revolución a k ústí řeky Almendares, tunelem pod vjezdem do zálivu
k El Morru a La Cabañi, ve vlastním stylu, se všemi funkcemi ostatních měst, s terénem, vodou a
zelení (M5), pasem s 25 pohlednicemi a lodičkou přes záliv jako rychlým přesunem. iPad 6. gen.
musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–07 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Havana** (`content/cities/havana/`): oblast X1, 25 hero památek s pohlednicí,
   spoty pro obecné minihry (14 her z katalogu bez městských omezení a bez kvízu), garáž, 2 budky,
   8 fotomíst, 4 občerstvení, 3 suvenýry, bar (Obispo), 2 přístaviště lodičky. **Bez vstupů do
   metra** (Havana metro nemá, X9). Celá pipeline M5 (výšky, voda, zeleň, stromy, štěrbiny),
   Túnel de La Habana (X10). `citypack validate havana` projde, balíček je v `packs.lock`;
   hlídá se velikost (X11).
2. **Havana v klientech** (parita F-180): registrace města (`CityId`), F bundluje balíček
   (`bundle_cities`), W ho stahuje jako ostatní; paleta `color.city.havana`, přepínače stylu
   po městech; soak přepínání všech měst.
3. **Styl I – koloniální pastel a art deco** (`specs/style.md`): vybledlé pastelové fasády
   (tyrkysová, růžová, kanárkově žlutá, mátová), opotřebovaný vápenec, mořská modř, vybledlý
   asfalt, terakotové a bílé střechy; plné ploché výplně, vržené stíny a zebry. V1 = paleta;
   vlastní efekt (chromové odlesky klasických aut) až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image):** style check I, 25 pohlednic
   `assets/postcards/havana/<id>.png`, textury `assets/cities/havana/`, fotomísta
   `assets/photos/havana/`, suvenýry, portréty NPC `assets/npc/havana/`, sprity místních aut.
   Bez čitelného textu, log, vlajek, politických symbolů a nástěnných maleb s politikou.
5. **Místní vozidla** (`content/cars/`): fiktivní americký sedan z 50. let s chromem (taxi
   u Parque Central), kabriolet pro turisty, kokotaxi (žlutý tříkolý skútr). Do té doby
   v Havaně parkuje 12 obecných aut (`tags` obsahuje `havana`).
6. **Místní minihry** (rozhodnutí Ol1na 2026-12-12, X8): staví se **domino**
   (`specs/minigames/domino.md`, F-190): kubánské domino do devítky, čtyři hráči ve dvou párech,
   bez dobírání, se stáním a zavřenou hrou, do 100 bodů. Baseballový odpal a rytmus bonga a claves
   zůstávají nápady.
7. **Havanské skity a pas** (`content/npc/skits/*`, `city: havana`), portréty z bodu 4.
8. **Rádio:** `content/radio/jokes.es.yaml` (lidové kubánské vtipy a anekdoty, převyprávěné, bez
   politiky), namluvení offline na SPARKu (`tools/radio/voice.py`), španělsky.
9. **Spolu:** místnost Havany (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate havana` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Havaně na obou referenčních telefonech na Malecónu a v Habana Vieja;
  iPad 6. gen. hratelný na Q0 (`specs/quality.md` v2).
- Přepnutí všech měst 10× bez pádu.
- 25 pohlednic Havany v pasu, žádná bez obrázku.
- Matice parity pro rozsah M13 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | Habana Vieja, Centro Habana, celý Malecón, Vedado po Plaza de la Revolución a ústí řeky Almendares (Torreón de La Chorrera); přes záliv El Morro, La Cabaña a Casablanca (Túnel de La Habana). Miramar, Regla a Nuevo Vedado za Almendares až v rozšíření |
| X2 | Start | Malecón (Avenida de Maceo) u Prada, směr Vedado |
| X3 | Styl | I – koloniální pastel a art deco (jiný než A–H; pastel Ria G je teplejší, s pískem) |
| X4 | Výšky budov | Overture, default 10 m (nízká koloniální zástavba); terén AWS Terrain Tiles (povrchový model, krok `clean`) |
| X5 | Jména podniků | fiktivní (R10); památky skutečným jménem, věž rumové firmy popisně („Torre Art Déco“), Hotel Nacional jako historická stavba, bez jmen značek rumu a doutníků |
| X6 | Jména ulic | španělsky z Overture (`name_langs: [es]`); titulky pohlednic španělsky, v češtině „Havana“ |
| X7 | Citlivá místa | jen historické, kulturní a přístavní stavby; Plaza de la Revolución jen jako náměstí, bez památníku, portrétů na fasádách, vlajek a politických nápisů |
| X8 | Místní minihry | rozhodnuto 2026-12-12: domino (F-190) v obou klientech; baseball a bonga zůstávají nápady |
| X9 | Rychlý přesun | Havana nemá metro: bez stanic (tlačítko Metro se neukáže, `specs/travel.md`), taxi ano; lodička z Muelle Luz do Casablanky jako trajekt (`specs/travel.md` v2), bez jména dopravce |
| X10 | Přejezd zálivu | Túnel de La Habana k El Morru a La Cabañi, pokud ho Overture vede jako tunel; lodička je kratší cesta |
| X11 | Hustota a velikost | strop velikosti balíčku 40 MB, cíl pod 12 MB |
| X12 | Jazyk rádia | španělština (`es`) |

## Stav (2026-12-11)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #625 | čeká na Ol1na (balíček v packs.lock, validate projde) |
| 2 klienti | #626 #627 #628 #629 | čeká na Ol1na (parita done ve W i F) |
| 3 styl I | – | paleta v1 připravená (fragment) |
| 4 grafika | – | čeká |
| 5 auta | #682, #692, #693 | čeká na Ol1na (Almendra 56 Taxi, Salitre 57 Descapotable a Coco Caracol; parita F-195 done) |
| 6 minihry | #668, #671, #672 | domino v obou klientech (F-190), čeká na zahrání |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |
