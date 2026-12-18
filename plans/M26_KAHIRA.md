# M26 – Káhira (pod-plán)

Další město, pokyn Ol1na 2026-12-17 („Přidej Bombaj, Mexico City, Miami, Sydney, Soul, Káhira
a Bangkok“). Káhira z lavičky náhradníků METROPOLE_PLAN 5.6: jízda **vpravo**, metrické
jednotky, Nil s ostrovy Zamalek a Roda, belle époque Downtownu, minarety a brány islámské
Káhiry, koptská Stará Káhira a citadela na výběžku Mokattamu. Rozsah jako Buenos Aires
(`plans/M20_BUENOS_AIRES.md`), lodě jako rychlý přesun z Londýna a Istanbulu
(`plans/M15_LONDYN.md`, `plans/M9_ISTANBUL.md`). M26 má paritu **F-215** a styl **V**.

**Cíl:** jezdit po nábřeží Nilu (Corniche) od Garden City k Zamaleku a Káhirské věži, Downtownem
kolem Egyptského muzea a Talaat Harb, přes Ataba k Al-Azhar a Khan el-Khalili, ulicí Al-Muizz
k branám Bab Zuweila a Bab al-Futuh, pod citadelu k mešitám sultána Hasana a Ibn Túlúna a na
jih do koptské Staré Káhiry, ve vlastním stylu, se všemi funkcemi ostatních měst, s terénem,
vodou a zelení (M5), pasem s 25 pohlednicemi, stanicemi metra a říčním autobusem po Nilu jako
rychlým přesunem. iPad 6. gen. musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–09 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity). Káhira bude
placený balíček (`docs/city-purchases.md`).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Káhira** (`content/cities/cairo/`): oblast X1, 25 hero památek s pohlednicí, spoty
   pro obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky,
   12 vstupů do metra, 8 fotomíst, 4 občerstvení (koshari, fuul), 3 suvenýry, kavárna s vodní
   dýmkou místo baru (Khan el-Khalili), 3 přístaviště říčního autobusu (X9). Celá pipeline M5
   (výšky, voda, zeleň, stromy, štěrbiny), Nil jako řeka s ostrovy a mosty. `citypack validate
   cairo` projde, balíček je v `packs.lock`; hlídá se velikost (X11).
   Návrh 25 památek (upřesní se podle dat a X7): Egyptské muzeum, Káhirská věž, opera na Zamaleku, most Qasr al-Nil se lvy, Khan el-Khalili, mešita Al-Azhar, ulice Al-Muizz, Bab Zuweila, Bab al-Futuh, mešita al-Hákima, mešita sultána Hasana, mešita ar-Rifá'í, mešita Muhammada Alího na citadele, mešita Ibn Túlúna, muzeum Gayer-Anderson, park Al-Azhar, Visutý kostel, synagoga Ben Ezra, mešita Amra ibn al-Ása, Koptské muzeum, Nilometr na Rodě, palác Manial, Muzeum islámského umění, Wikala al-Ghouri, náměstí Talaat Harb.
2. **Káhira v klientech** (parita F-215): registrace města (`CityId`), F balíček nabízí ke stažení
   (`specs/cities.md`), W ho stahuje jako ostatní; paleta `color.city.cairo`, přepínače stylu po
   městech; soak přepínání všech měst.
3. **Styl V – mašrabíja a nilský prach** (`specs/style.md`): šedobéžový vápenec a pískovec
   mamlúckých staveb, prašně okrové omítky Downtownu, tmavé dřevo mřížovaných oken mašrabíja,
   nilská modrozelená, papyrusová zeleň, zlatý akcent na minarety, opar a teplé nízké světlo;
   plné ploché výplně, vržené stíny a zebry. Oproti N (Teherán) bez tyrkysových dlaždic, prašnější
   a světlejší, oproti F (Istanbul) bez modré íznické dlaždice. V1 = paleta; vlastní efekt (stíny
   mřížek mašrabíja na chodnících) až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image, ne FLUX):** style check V,
   25 pohlednic `assets/postcards/cairo/<id>.png`, textury `assets/cities/cairo/`, fotomísta
   `assets/photos/cairo/`, suvenýry, portréty NPC `assets/npc/cairo/`, sprity místních aut. Bez
   čitelného textu (ani arabské kaligrafie), log, vlajek, politických, vojenských
   a náboženských symbolů.
5. **Místní vozidla** (`content/cars/`): fiktivní černobílé taxi, bílý mikrobus a tuk-tuk jako
   kulisa ve vedlejších uličkách. Do té doby v Káhiře parkuje 12 obecných aut (`tags` obsahuje
   `cairo`).
6. **Místní minihry** (X8, **nápady, rozhodne Ol1n**): tawla (dice/board, egyptský vrhcáby,
   jedna hra do konce; výchozí kandidát), seega (board, staroegyptská hra kamenů na desce 5 × 5)
   a feluka (rhythm, plachtění po Nilu s větrem). Nic se nestaví, dokud Ol1n nevybere.
7. **Káhirské skity a pas** (`content/npc/skits/*`, `city: cairo`), portréty z bodu 4; titulky
   pohlednic latinkou v obou jazycích.
8. **Rádio:** `content/radio/jokes.cairo.yaml` (lidové příběhy o Džuhovi a egyptské vtipy,
   převyprávěné, bez politiky a náboženství), namluvení offline na SPARKu
   (`tools/radio/voice.py`), arabsky (egyptská arabština, pokud ji model umí, jinak spisovná).
9. **Spolu:** místnost Káhiry (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate cairo` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Káhiře na obou referenčních telefonech na Corniche a v Downtownu; iPad 6. gen.
  hratelný na Q0 (`specs/quality.md` v2).
- Přepnutí všech měst 10× bez pádu.
- 25 pohlednic Káhiry v pasu, žádná bez obrázku.
- Matice parity pro rozsah M26 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | Downtown (Wust el-Balad, Talaat Harb, Egyptské muzeum), Bulaq, ostrov Zamalek s Káhirskou věží a operou, Garden City, Corniche, ostrov Roda s Nilometrem, koptská Stará Káhira (Visutý kostel, synagoga Ben Ezra, mešita Amra), islámská Káhira (Al-Azhar, Khan el-Khalili, Al-Muizz, Bab Zuweila, Bab al-Futuh), park Al-Azhar, citadela s mešitou Muhammada Alího, mešity sultána Hasana a Ibn Túlúna; asi 38 km². Gíza s pyramidami **už teď** (Ol1n 18. 12.): koridor podél Pyramids Road (Al Ahram Street) od náměstí Giza na plošinu s pyramidami a Sfingou, celkem asi 48 km²; Velká pyramida a Sfinga mezi 25 hero místo Muzea Gayer-Anderson a Wikaly al-Ghouri, pyramidy jako ruční jehlany (`models.yaml`), fotomísto u Sfingy místo průčelí Visutého kostela (`docs/citypack.md`) |
| X2 | Start | Corniche el-Nil u mostu Qasr al-Nil směr sever k Zamaleku |
| X3 | Styl | V – mašrabíja a nilský prach (jiný než A–U) |
| X4 | Výšky budov | Overture, pak GHSL (`height_sources: [overture, ghsl]`, od 2026-12-18), default 18 m jen kde chybí obojí; terén AWS Terrain Tiles (povrchový model, krok `clean`), výběžek Mokattamu pod citadelou |
| X5 | Jména podniků | fiktivní (R10); mešity, kostely, synagoga, brány, muzea, trhy a parky skutečným jménem; bez hotelů na Corniche, bank a obchodních domů |
| X6 | Jména ulic | anglicky nebo latinkou z Overture (`name_langs: [en, ar-Latn]`); jména v arabském písmu padají, klienti to písmo nemají (jako Teherán); titulky pohlednic latinkou v obou jazycích |
| X7 | Citlivá místa | bez parlamentu, ministerstev, paláce Abdeen, budovy Maspero, velvyslanectví v Garden City, policejních a vojenských objektů; Tahrir jen jako náměstí bez demonstrací a pomníků; citadela jen s mešitou Muhammada Alího a hradbami, bez vojenského a policejního muzea; mešity, kostely a synagoga jen zvenku; žádné vlajky ani politické symboly |
| X8 | Místní minihry | otevřené, rozhodne Ol1n; výchozí kandidát tawla, dál seega a feluka |
| X9 | Rychlý přesun | stanice metra (`kind: subway`, jen jméno stanice, bez log), taxi ano; říční autobus po Nilu jako trajekt v Londýně (`specs/travel.md` v2): přístaviště Maspero, Manial (Roda) a Stará Káhira jako `kind: ferry`, ve hře „říční autobus“ bez dopravce (R10); feluky jen jako kulisa |
| X10 | Voda | Nil jako řeka s ostrovy Zamalek a Roda podle dat Overture, jezírka v parku Al-Azhar; zeleň parků Al-Azhar a Zamaleku |
| X11 | Hustota a velikost | strop velikosti balíčku 40 MB, cíl pod 12 MB; husté uličky islámské Káhiry se při překročení zjednoduší |
| X12 | Jazyk rádia | arabština (`ar`, egyptská) |

## Stav (2026-12-17)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | shared/cairo-pack, shared/cairo-giza, shared/cairo-ghsl | hotovo (pack-cairo-283d4823c82f s Gízou a výškami GHSL, 6,3 MB, validate projde) |
| 2 klienti | #757 #759 #761 | čeká na Ol1na (parita done ve W i F; placený balíček ke stažení city-cairo-a11df20a1903) |
| 3 styl V | shared/cairo-clients | paleta V1 (`color.city.cairo`, `specs/style.md`); vlastní efekt čeká na style check |
| 4 grafika | – | čeká |
| 5 auta | – | čeká |
| 6 minihry | shared/tawla, web/tawla, flutter/tawla, shared/tawla-done | čeká na Ol1na: tawla 31 (F-222) v obou klientech, spot `hussein_tawla` (ahwa u náměstí Al-Hussein), balíček 979b50ead102 (s Gízou a výškami GHSL); zahrát si na telefonu |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |

## Známé (otevřené po bodech 1–2)

- **Mosty #4859 a #8162** (bez jména): skriptovaný řidič má v jednom směru mezeru pod autem
  2,3 m a 4,4 m (nad průjezdnou výškou, bez pádu; `web/test/bridges.test.ts`, `KNOWN`); oprava
  balíčku otevřená.
- **Balíček ke stažení:** každá přestavba balíčku (Gíza, další úpravy) chce `metro bundles publish
  cairo`, jinak vydání neprojde `metro bundles check`.

## Rozhodnutí Ol1n 2026-12-18 („1 ano 2 ano 3 b 4 ano 5 c 6 ano 7 ano 8 ano 9 ano 10 ano 11 ano“)

- X8: místní minihra **tawla**.
- X1: Gíza s pyramidami jako výlet mimo město už teď (ne až v rozšíření).
- X7: stanice metra pojmenované po politicích (Sadat, Nasser, Mohamed Naguib, Orabi, Saad Zaghloul) zůstávají; El-Geish a Maspero dál vynechané.
