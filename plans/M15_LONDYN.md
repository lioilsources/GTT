# M15 – Londýn (pod-plán)

Nové město, pokyn Ol1na 2026-12-11 („pridej Havanu, Pariz, Londyn a Berlin“, „a Rim“). Město
č. 3 z METROPOLE_PLAN 5.6: jízda **vlevo**, křivolaké ulice, Temže, cihla a mrholení; místní
vozidla černý taxík a patrový autobus; prověří levostranný provoz v hustém starém centru. Rozsah
jako Hongkong (`plans/M11_HONGKONG.md`); levostranný provoz už řeší Tokio a Hongkong, míle a mph
New York (`units: imperial`). Souběžně přibývají další města v jiných sessions; M15 má paritu
**F-182** a styl **K**.

**Cíl:** jezdit po Whitehallu k Big Benu a Westminsterskému opatství, po The Mall k Buckinghamskému
paláci, přes Hyde Park Corner a Mayfair do Soho a Covent Garden, po Strandu a Fleet Street do City
ke katedrále svatého Pavla a k Toweru, přes Tower Bridge na jižní břeh a podél Temže zpět kolem
Shardu, Tate Modern a London Eye, ve vlastním stylu, se všemi funkcemi ostatních měst, s terénem,
vodou a zelení (M5), pasem s 25 pohlednicemi a říční lodí po Temži jako rychlým přesunem.
iPad 6. gen. musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–07 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Londýn** (`content/cities/london/`): oblast X1, 25 hero památek s pohlednicí, spoty
   pro obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky (červené
   telefonní budky), 12 vstupů do metra, 8 fotomíst, 4 občerstvení, 3 suvenýry, bar (Bankside),
   4 přístaviště říčních lodí. Celá pipeline M5 (výšky, voda, zeleň, stromy, štěrbiny), Temže jako
   řeka, mosty přes Temži. Levostranný provoz z Tokia (`drive_side: left`), míle a mph z New Yorku
   (`units: imperial`). `citypack validate london` projde, balíček je v `packs.lock`; hlídá se
   velikost (X10).
2. **Londýn v klientech** (parita F-182): registrace města (`CityId`), F bundluje balíček
   (`bundle_cities`), W ho stahuje jako ostatní; paleta `color.city.london`, přepínače stylu po
   městech; soak přepínání všech měst.
3. **Styl K – londýnská cihla a dvoupatrák** (`specs/style.md`): sazemi ztmavlá červená
   a žlutošedá cihla, portlandský kámen, krémový štuk, tmavé břidlicové střechy, závodní zeleň
   parků, hnědošedá Temže, červeň poštovních schránek jen na památky; bílé středové čáry. V1 =
   paleta; žluté okrajové čáry (nový token) a vlastní efekt (mrholení, mokrý lesk vozovky) až se
   specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image):** style check K, 25 pohlednic
   `assets/postcards/london/<id>.png`, textury `assets/cities/london/`, fotomísta
   `assets/photos/london/`, suvenýry, portréty NPC `assets/npc/london/`, sprity místních aut.
   Bez čitelného textu, log (ani kruhový symbol metra), vlajek a politických symbolů.
5. **Místní vozidla** (`content/cars/`): fiktivní černý taxík a červený patrový autobus, oba bez
   značky (R10). Do té doby v Londýně parkuje 12 obecných aut (`tags` obsahuje `london`).
6. **Místní minihry** z katalogu METROPOLE_PLAN 9.4 (č. 74–76). Rozhodnutí Ol1na 2026-12-12: do 0.5.0
   jde **Snooker** (flick, šest červených, `specs/minigames/snooker.md`, parita F-194, spot ve
   fiktivním klubu v Holbornu). Kaštany / conkers (arcade) a Taxikářská zkouška (drive, dojeď k cíli
   bez GPS) zůstávají jako nápady.
7. **Londýnské skity a pas** (`content/npc/skits/*`, `city: london`), portréty z bodu 4; titulky
   pohlednic anglicky v obou jazycích (`specs/passport.md`).
8. **Rádio:** `content/radio/jokes.en.yaml` (lidové britské vtipy a anekdoty, převyprávěné),
   namluvení offline na SPARKu (`tools/radio/voice.py`), anglicky.
9. **Spolu:** místnost Londýna (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate london` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Londýně na obou referenčních telefonech na Strandu a v City;
  iPad 6. gen. hratelný na Q0 (`specs/quality.md` v2).
- Jízda vlevo, rychlosti v mph; přepnutí všech měst 10× bez pádu.
- 25 pohlednic Londýna v pasu, žádná bez obrázku.
- Matice parity pro rozsah M15 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | Westminster a Whitehall, Buckinghamský palác a St James's Park, Mayfair a východní část Hyde Parku s Hyde Park Corner a Marble Arch, Soho, Covent Garden, Bloomsbury (Britské muzeum), Holborn, City po Tower a Tower Bridge se St Katharine Docks; jižní břeh od Lambethu přes Waterloo a Southwark po Bermondsey (London Eye, Tate Modern, Shard); asi 26 km². Kensington, Camden, Canary Wharf a Greenwich až v rozšíření |
| X2 | Start | Whitehall směr Parliament Square a Big Ben |
| X3 | Styl | K – londýnská cihla a dvoupatrák (jiný než A, C, E, F, G, H, J) |
| X4 | Výšky budov | Overture, default 15 m (georgiánské a viktoriánské řadové domy o čtyřech až šesti podlažích); terén AWS Terrain Tiles (povrchový model, krok `clean`), převýšení z `tuning.yaml` |
| X5 | Jména podniků | fiktivní (R10); památky, kostely, muzea, mosty, trhy a parky skutečným jménem; mrakodrapy s firemním jménem podle adresy (30 St Mary Axe), The Shard vlastním jménem stavby; bez jmen bank a dopravců |
| X6 | Jména ulic | anglicky z Overture (`name_langs: [en]`); titulky pohlednic anglicky v obou jazycích |
| X7 | Citlivá místa | žádné vlajky, politické symboly, vládní ani vojenské objekty: Big Ben jako hodinová věž, bez Westminsterského paláce jako parlamentu, bez Downing Street, Horse Guards, Cenotafu, Nelsonova sloupu, Wellingtonova a Admiralitního oblouku |
| X8 | Místní minihry | rozhodnuto 2026-12-12: Snooker (F-194); Kaštany a Taxikářská zkouška zatím ne (katalog 9.4 č. 74–76) |
| X9 | Lodě po Temži | rychlý přesun jako trajekt v Istanbulu a Hongkongu (`specs/travel.md` v2): přístaviště Westminster, Embankment, Bankside a London Bridge City jako spoty `kind: ferry`, ve hře „říční loď“ bez jména dopravce (R10); řídit loď hráč nebude |
| X10 | Hustota a velikost | strop 40 MB, cíl pod 12 MB; při překročení se zjednoduší půdorysy (jako NYC) a zúží Bloomsbury a Bermondsey |
| X11 | Jednotky | míle a mph (`units: imperial`) jako britské dopravní značky |

## Stav (2026-12-11)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #625 | čeká na Ol1na (balíček v packs.lock, validate projde) |
| 2 klienti | #626 #627 #628 #629 | čeká na Ol1na (parita done ve W i F) |
| 3 styl K | – | čeká (paleta připravená) |
| 4 grafika | – | čeká |
| 5 auta | #682, #692, #693 | čeká na Ol1na (Wexcombe Cab a Marchmont Twin 56; parita F-197 done) |
| 6 minihry | #670, #676, #677 | snooker v obou klientech (F-194), čeká na zahrání |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |
