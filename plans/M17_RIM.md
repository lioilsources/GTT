# M17 – Řím (pod-plán)

Další město, pokyn Ol1na 2026-12-11 („pridej Havanu, Pariz, Londyn a Berlin“, „a Rim“). Jízda
**vpravo**, metrické jednotky, historické jádro na sedmi pahorcích a u Tibery: antické památky
uprostřed provozu, úzké uličky Trasteveru, kopce Gianicolo a Aventino. Rozsah jako Istanbul
a Hongkong (`plans/M9_ISTANBUL.md`, `plans/M11_HONGKONG.md`); souběžně staví Havanu, Paříž,
Londýn a Berlín jiné sessions. M17 má paritu **F-184** a styl **M**.

**Cíl:** jezdit po Římě od Circo Massimo po Via di San Gregorio ke Koloseu, kolem Fór a Kapitolu
na Aventino, přes Tiberu do Trasteveru a nahoru na Gianicolo, po Lungotevere k Castel
Sant'Angelo a Via della Conciliazione k Piazza San Pietro, přes Prati a Piazza del Popolo pod
Villa Borghese, po Via del Corso a přes Monti k Termini, ve vlastním stylu, se všemi funkcemi
ostatních měst, s terénem, vodou a zelení (M5) a pasem s 25 pohlednicemi. iPad 6. gen. musí
zůstat hratelný (`specs/quality.md`).

Platí plány 00–07 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Řím** (`content/cities/rome/`): oblast X1, 25 hero památek s pohlednicí, spoty pro
   obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky, 11 vstupů
   do metra (linky A a B), 8 fotomíst, 4 občerstvení, 3 suvenýry, bar (Trastevere). Celá pipeline
   M5 (výšky, voda, zeleň, stromy, štěrbiny), Tibera jako řeka, sedm pahorků v terénu.
   `citypack validate rome` projde, balíček je v `packs.lock`; hlídá se velikost.
2. **Řím v klientech** (parita F-184): registrace města (`CityId`), F bundluje balíček
   (`bundle_cities`), W ho stahuje jako ostatní; paleta `color.city.rome`, přepínače stylu po
   městech; soak přepínání všech měst.
3. **Styl M – římská terakota a travertin** (`specs/style.md`): travertinově krémový podklad,
   okrové a pálené sienové fasády, terakotové střechy, piniová zeleň, olivově zelená Tibera, šedé
   sampietrini; plné ploché výplně, vržené stíny a zebry. V1 = paleta; vlastní efekt (vzor
   dlažby sampietrini) až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image):** style check M, 25 pohlednic
   `assets/postcards/rome/<id>.png`, textury `assets/cities/rome/`, fotomísta `assets/photos/rome/`,
   suvenýry, portréty NPC `assets/npc/rome/`, sprity místních aut. Bez čitelného textu, log,
   vlajek a politických symbolů (na Vittorianu bez vlajek a stráží).
5. **Místní vozidla** (`content/cars/`): fiktivní malý městský hatchback ve stylu italských
   šedesátek, skútr jako kulisa, bílý taxík; tramvaje Říma (linka 8 do Trasteveru) jako vzhled,
   systém `specs/trams.md`. Do té doby v Římě parkuje 12 obecných aut (`tags` obsahuje `rome`).
6. **Místní minihry** (Ol1n si je vyžádal 2026-12-12, X8): staví se **scopa**
   (`specs/minigames/scopa.md`, F-203): klasická scopa ve dvou, 40 karet, settebello, primiera a scopy, do
   11 bodů. Vybrána jako první nápad ze seznamu, Ol1n ji může změnit. Bocce (koulení na písku, jako bowling)
   a Závod vozů v Circo Massimo (sprint na oválu) zůstávají nápady.
7. **Římské skity a pas** (`content/npc/skits/*`, `city: rome`), portréty z bodu 4.
8. **Rádio:** `content/radio/jokes.it.yaml` (lidové italské vtipy, převyprávěné), namluvení
   offline na SPARKu (`tools/radio/voice.py`), italsky.
9. **Spolu:** místnost Říma (seznam měst generuje `metro gen` do `server/coop`), nasazení serveru
   na JODA.

## Akceptace

- `citypack validate rome` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Římě na obou referenčních telefonech na Via del Corso a u Kolosea; iPad 6. gen.
  hratelný na Q0 (`specs/quality.md` v2).
- Přepnutí všech měst 10× bez pádu.
- 25 pohlednic Říma v pasu, žádná bez obrázku.
- Matice parity pro rozsah M17 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | Centro Storico (Pantheon, Piazza Navona, Campo de' Fiori, Trevi, Piazza di Spagna, Piazza del Popolo), Fori a Koloseum, Palatino a Circo Massimo, Aventino, Testaccio po Piramide, Caracalla, Trastevere a Gianicolo, Borgo a Prati po Castel Sant'Angelo, Monti, Esquilino a Termini, jižní část Villa Borghese; ~25 km². Vatikán je jiný stát: oblast končí na hranici u Piazza Pio XII, Piazza San Pietro jen jako památka na okraji, žádné silnice za vatikánskými zdmi |
| X2 | Start | Via di San Gregorio od Circo Massimo směr Konstantinův oblouk a Koloseum (Via dei Fori Imperiali je v Overture pro auta zavřená, `service` se zákazem motorových vozidel) |
| X3 | Styl | M – římská terakota a travertin (jiný než ostatní města) |
| X4 | Výšky budov | Overture, default 16 m (pěti- a šestipatrové paláce); terén AWS Terrain Tiles (povrchový model, krok `clean`) |
| X5 | Jména podniků | fiktivní (R10); kostely, antické památky, náměstí a parky skutečným jménem |
| X6 | Jména ulic | italsky z Overture (`name_langs: [it]`); titulky pohlednic italsky v obou jazycích |
| X7 | Citlivá místa | jen historické, církevní a kulturní stavby; Vittoriano jen jako architektura (bez vlajek, stráží a politiky); žádné vládní a vojenské objekty |
| X8 | Místní minihry | Ol1n si minihry vyžádal 2026-12-12; staví se první nápad ze seznamu, scopa (F-203), v obou klientech; změna výběru je dál na něm, bocce a závod vozů zůstávají nápady |
| X9 | Trajekt | ne: Tibera nemá uvnitř oblasti pravidelnou osobní linku, přesun jen metrem |
| X10 | Tramvaje | koleje z balíčku (linka 8 Trastevere – Largo Argentina, linky kolem Termini), pravidla `specs/trams.md` beze změny |

## Stav (2026-12-11)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #625 | čeká na Ol1na (balíček v packs.lock, validate projde) |
| 2 klienti | #626 #627 #628 #629 | čeká na Ol1na (parita done ve W i F) |
| 3 styl M | – | paleta připravená (fragment), čeká na bod 2 |
| 4 grafika | – | čeká |
| 5 auta | #682, #690, #691, #692, #693 | čeká na Ol1na (Briciola 60, Ronzio 125 a Tevere 90 Taxi; parita F-199 done) |
| 6 minihry | #685, #687, #688 | scopa v obou klientech (F-203), čeká na zahrání |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |
