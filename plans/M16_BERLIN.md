# M16 – Berlín (pod-plán)

Nové město, pokyn Ol1na 2026-12-11 („pridej Havanu, Pariz, Londyn a Berlin“, „a Rim“). Jízda
**vpravo**, metrické jednotky, rovina v údolí Sprévy, široké bulváry, tramvaje na východě, řeka
s mosty a dějiny rozděleného města. Rozsah jako Hongkong (`plans/M11_HONGKONG.md`) a Istanbul
(`plans/M9_ISTANBUL.md`); souběžně vznikají další města jinými sessions. M16 má paritu
**F-183** a styl **L**.

**Cíl:** jezdit po Unter den Linden od Braniborské brány k Muzejnímu ostrovu a Alexanderplatzu,
po Straße des 17. Juni Tiergartenem k Siegessäule, přes Potsdamer Platz a Checkpoint Charlie do
Kreuzbergu a po Oberbaumbrücke k East Side Gallery ve Friedrichshainu, ve vlastním stylu, se všemi
funkcemi ostatních měst, s terénem, vodou a zelení (M5), pasem s 25 pohlednicemi a tramvajemi na
východě. iPad 6. gen. musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–07 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Berlín** (`content/cities/berlin/`): oblast X1, 25 hero památek s pohlednicí,
   spoty pro obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky,
   12 vstupů do U-Bahnu a S-Bahnu, 8 fotomíst, 4 občerstvení, 3 suvenýry, bar (Oranienstraße).
   Celá pipeline M5 (výšky, voda, zeleň, stromy, štěrbiny), Spréva jako řeka, mosty přes Sprévu
   a Spreekanal, tramvaje z balíčku. `citypack validate berlin` projde, balíček je
   v `packs.lock`; hlídá se velikost (X11).
2. **Berlín v klientech** (parita F-183): registrace města (`CityId`), F bundluje balíček
   (`bundle_cities`), W ho stahuje jako ostatní; paleta `color.city.berlin`, přepínače stylu po
   městech; soak přepínání všech měst.
3. **Styl L – Bauhaus a beton** (`specs/style.md`): světle šedý betonový podklad, bauhausová
   červeň památek, kobaltová modř, signální žluť středových čar, černé linky, lipová zeleň parků,
   břidlicová Spréva, ploché střechy. V1 = paleta; vlastní efekt (černé linky a geometrické
   akcenty) až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image):** style check L, 25 pohlednic
   `assets/postcards/berlin/<id>.png`, textury `assets/cities/berlin/`, fotomísta
   `assets/photos/berlin/`, suvenýry, portréty NPC `assets/npc/berlin/`, sprity místních aut.
   Bez čitelného textu, log, vlajek, politických a vojenských symbolů; pohlednice památníků
   (Denkmal für die ermordeten Juden Europas, Gedenkstätte Berliner Mauer) střídmě a důstojně.
5. **Místní vozidla** (`content/cars/`): fiktivní slonovinový taxík, malý východoněmecký
   kompakt z plastu (bez značky a jména modelu), žlutý patrový autobus jako kulisa; tramvaje
   v Berlíně ve žluté (systém `specs/trams.md`, koleje z balíčku). Do té doby v Berlíně parkuje
   12 obecných aut (`tags` obsahuje `berlin`).
6. **Místní minihry** (rozhodnutí Ol1na 2026-12-12, X8): staví se **zjednodušený skat**
   (`specs/minigames/skat.md`, F-191): tři hráči, 32 karet, sólista proti dvěma, jedno kolo dražby
   (pas, barva, grand), kluci nejvyšší trumfy, 61 bodů. Stolní fotbal Kicker a Currywurst (stánek,
   skládání objednávek na čas) zůstávají nápady.
7. **Berlínské skity a pas** (`content/npc/skits/*`, `city: berlin`), portréty z bodu 4;
   pohlednice v pasu s německým jménem památky v obou jazycích (`specs/passport.md`).
8. **Rádio:** `content/radio/jokes.de.yaml` (lidové berlínské vtipy a anekdoty, převyprávěné,
   bez politiky), namluvení offline na SPARKu (`tools/radio/voice.py`), německy.
9. **Spolu:** místnost Berlína (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate berlin` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Berlíně na obou referenčních telefonech na Unter den Linden a na Alexanderplatzu;
  iPad 6. gen. hratelný na Q0 (`specs/quality.md` v2).
- Přepnutí všech měst 10× bez pádu.
- 25 pohlednic Berlína v pasu, žádná bez obrázku.
- Matice parity pro rozsah M16 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | Mitte (Unter den Linden, Muzejní ostrov, Alexanderplatz, Hackescher Markt, Spandauer Vorstadt), Tiergarten s Braniborskou bránou, Reichstagem a Siegessäule, Potsdamer Platz a Kulturforum, Gedenkstätte Berliner Mauer na Bernauer Straße, jih Prenzlauer Bergu (Kollwitzplatz), sever Kreuzbergu (Checkpoint Charlie, Moritzplatz, Oranienstraße), Friedrichshain podél Sprévy s East Side Gallery a Oberbaumbrücke; asi 26 km². Charlottenburg, Neukölln a Hauptbahnhof až v rozšíření |
| X2 | Start | Unter den Linden kousek na východ od Braniborské brány, jižní jízdní pás za Wilhelmstraße (Pariser Platz je pěší, úsek u brány jen pro obsluhu), směr Muzejní ostrov |
| X3 | Styl | L – Bauhaus a beton (jiný než ostatní města) |
| X4 | Výšky budov | Overture, default 20 m (berlínská římsa kolem 22 m); terén AWS Terrain Tiles (povrchový model, krok `clean`), rovina údolí Sprévy |
| X5 | Jména podniků | fiktivní (R10); veřejné stavby, kostely, muzea a památníky skutečným německým jménem, žádné firemní věže ani obchodní domy |
| X6 | Jména ulic | německy z Overture (`name_langs: [de]`, ä, ö, ü, ß se vykreslí systémovými písmy); titulky pohlednic německy v obou jazycích |
| X7 | Citlivá místa | dějiny faktograficky a s respektem: památník zavražděných Židů, Bebelplatz a místa Zdi jako místa paměti (plaza), Checkpoint Charlie jako historické místo bez vlajek a vojenských symbolů; žádné vládní a vojenské objekty jako cíl minihry |
| X8 | Místní minihry | rozhodnuto 2026-12-12: zjednodušený skat (F-191) v obou klientech; Kicker a Currywurst zůstávají nápady |
| X9 | Trajekt | ne: osobní přívozy jsou mimo oblast, vyhlídkové lodě na Sprévě nejsou linka |
| X10 | Tramvaje | koleje z balíčku (východní síť kolem Alexanderplatzu, Hackescher Markt, Prenzlauer Berg, Warschauer Straße), pravidla `specs/trams.md` beze změny |
| X11 | Hustota a velikost | strop 40 MB, cíl pod 12 MB; při překročení se zúží Friedrichshain nebo Prenzlauer Berg |

## Stav (2026-12-11)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #625 | čeká na Ol1na (balíček v packs.lock, validate projde) |
| 2 klienti | #626 #627 #628 #629 | čeká na Ol1na (parita done ve W i F) |
| 3 styl L | – | – |
| 4 grafika | – | – |
| 5 auta | #682, #690, #691, #692, #693 | čeká na Ol1na (Panke 82 Taxi, Fips 26 a Müggel Doppel 80; parita F-198 done) |
| 6 minihry | #668, #671, #672 | skat v obou klientech (F-191), čeká na zahrání |
| 7 skity | – | – |
| 8 rádio | – | – |
| 9 Spolu | – | – |
