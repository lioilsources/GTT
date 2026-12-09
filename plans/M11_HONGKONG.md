# M11 – Hongkong (pod-plán)

Sedmé město, pokyn Ol1na 2026-12-07 („pridej Rio a Hongkong, nezastavuj“). Město č. 8
z METROPOLE_PLAN 5.6: jízda **vlevo**, vertikální hustota, přístav, kopce; místní vozidla červený
taxík, patrová tramvaj a minibus; prověří „extrémní výšky a hustotu“. Rozsah jako Istanbul
(`plans/M9_ISTANBUL.md`); levostranný provoz a víceúrovňové silnice už řeší Tokio
(`plans/M4_TOKIO.md`). Souběžně staví M10 Rio jiná session (parita F-120…F-139, styl G);
M11 má paritu **F-140…F-159** a styl **H**.

**Cíl:** jezdit po severním břehu ostrova Hongkong (Central, Admiralty, Wan Chai, Causeway Bay),
nahoru přes Mid-Levels po Peak Road na Victoria Peak, tunelem pod přístavem do Kowloonu a po
Nathan Road z Tsim Sha Tsui do Mong Koku, ve vlastním stylu, se všemi funkcemi ostatních měst,
s terénem, vodou a zelení (M5), pasem s 25 pohlednicemi a přístavním trajektem jako rychlým
přesunem přes Victoria Harbour. iPad 6. gen. musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–07 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Hongkong** (`content/cities/hongkong/`): oblast X1, 25 hero památek s pohlednicí,
   spoty pro obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky,
   12 vstupů do metra, 8 fotomíst, 4 občerstvení, 3 suvenýry, bar (Lan Kwai Fong). Celá pipeline
   M5 (výšky, voda, zeleň, stromy, štěrbiny), Cross-Harbour Tunnel (X10), Peak Road do kopce.
   Levostranný provoz z Tokia (`drive_side: left`). `citypack validate hongkong` projde, balíček
   je v `packs.lock`; hlídá se velikost (X11).
2. **Hongkong v klientech** (parita F-140): registrace města (`CityId`), F bundluje balíček
   (`bundle_cities`), W ho stahuje jako ostatní; paleta `color.city.hongkong`, přepínače stylu
   po městech; soak přepínání šesti měst (s Riem sedmi, podle pořadí merge).
3. **Styl H – neonová noc nad přístavem** (`specs/style.md`): tmavá přístavní modrozelená, nefritová,
   rumělková červeň taxíků, tramvajová zelená, bambusová žluť, neonová purpurová jen na akcenty;
   plné ploché výplně, vržené stíny a zebry. V1 = paleta; vlastní efekt (neonové okraje nočních
   štítů bez textu) až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image):** style check H, 25 pohlednic
   `assets/postcards/hongkong/<id>.png`, textury `assets/cities/hongkong/`, fotomísta
   `assets/photos/hongkong/`, suvenýry, portréty NPC `assets/npc/hongkong/`, sprity místních aut.
   Bez čitelného textu (čínské znaky ani latinka), log, vlajek a politických symbolů.
5. **Místní vozidla** (`content/cars/`): fiktivní červený taxík, zelenožlutý minibus (16 míst),
   patrová tramvaj jako vzhled tramvají v Hongkongu (systém `specs/trams.md`, koleje z balíčku).
   Do té doby v Hongkongu parkuje 12 obecných aut (`tags` obsahuje `hongkong`).
6. **Místní minihry** z katalogu METROPOLE_PLAN 9.4 (č. 92–94): Mahjong zjednodušený (tiles,
   infrastruktura Okey), Čínské šachy xiangqi (board, jako šógi), Dračí lodě (rhythm, pádlování
   do rytmu jako Double Dutch a kendama).
7. **Hongkongské skity a pas** (`content/npc/skits/*`, `city: hongkong`), portréty z bodu 4.
8. **Rádio:** `content/radio/jokes.zh.yaml` (lidové čínské vtipy a anekdoty, převyprávěné),
   namluvení offline na SPARKu (`tools/radio/voice.py`); kantonština, pokud ji model umí, jinak
   mandarínština (X12).
9. **Spolu:** místnost Hongkongu (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.
10. **3D památky** (`content/cities/hongkong/models.yaml`, `specs/models.md`): ruční parametrické
    modely (Hodinová věž TST, přístaviště trajektu, Peak Tower, věž s trojúhelníkovou fasádou,
    Central Plaza, Hongkongské kulturní centrum); otevřený úřední 3D model se licencí neověřil.
11. **Přístavní trajekt přes Victoria Harbour jako přesun** (`specs/travel.md` v2 beze změny
    pravidel): přístaviště jako spoty `kind: ferry` (Central, Wan Chai, Tsim Sha Tsui), odemknou se
    návštěvou, přesun za poplatek; lodě jako kulisa po trasách z `ferries.pb`. Ve hře bez jména
    dopravce (R10): „přístavní trajekt“.

## Akceptace

- `citypack validate hongkong` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Hongkongu na obou referenčních telefonech na Des Voeux Road a na Nathan Road;
  iPad 6. gen. hratelný na Q0 (`specs/quality.md` v2).
- Přepnutí všech měst 10× bez pádu.
- 25 pohlednic Hongkongu v pasu, žádná bez obrázku.
- Matice parity pro rozsah M11 zelená.

## Volby (potvrzeno Ol1nem 2026-12-09)

| # | Otázka | Volba | Ol1n |
|---|---|---|---|
| X1 | Rozsah mapy | ostrov: Sheung Wan (Hollywood Road, Western Market), Central, Admiralty, Wan Chai, Causeway Bay po Victoria Park, Mid-Levels a Peak Road / Stubbs Road po Victoria Peak; přístav s Cross-Harbour Tunnel a Hung Homem; Kowloon: Tsim Sha Tsui, Jordan, Yau Ma Tei, Mong Kok po Prince Edward. Lantau, Nové teritorium, Western a Eastern Harbour Crossing až v rozšíření | potvrzeno 2026-12-09 |
| X2 | Start | Connaught Road Central u přístaviště v Central, směr Admiralty | potvrzeno 2026-12-09 |
| X3 | Styl | H – neonová noc nad přístavem (jiný než A, C, D, E, F; G má Rio) | potvrzeno 2026-12-09 |
| X4 | Výšky budov | Overture, default 30 m (hustá vysoká zástavba); terén AWS Terrain Tiles (povrchový model, krok `clean`) | potvrzeno 2026-12-09 |
| X5 | Jména podniků | fiktivní (R10); veřejné stavby a památky skutečným jménem, mrakodrapy s firemním jménem popisně („věž s trojúhelníkovou fasádou“), bez jmen bank a dopravců | potvrzeno 2026-12-09 |
| X6 | Jména ulic | anglicky z Overture (`name_langs: [en]`), čínské znaky klienti nemají (žádné CJK písmo, jako Tokio); titulky pohlednic anglicky | potvrzeno 2026-12-09 |
| X7 | Citlivá místa | jen historické, kulturní a přístavní stavby; žádné vlajky, politické symboly (Golden Bauhinia Square ne), vládní a vojenské objekty | potvrzeno 2026-12-09 |
| X8 | Místní minihry | Mahjong zjednodušený, Čínské šachy, Dračí lodě (katalog 9.4 č. 92–94) | potvrzeno 2026-12-09 |
| X9 | Trajekt | rychlý přesun jako metro a Istanbul (`specs/travel.md` v2), řídit loď hráč nebude | potvrzeno 2026-12-09 |
| X10 | Přejezd přístavu | Cross-Harbour Tunnel (Hung Hom) je v balíčku jako tunel, ať jde do Kowloonu dojet autem; trajekt je rychlejší a levnější cesta. Další tunely ne | potvrzeno 2026-12-09 |
| X11 | Hustota a velikost | strop velikosti balíčku 40 MB, cíl pod 12 MB; při překročení se zjednoduší půdorysy (jako NYC) a zúží Kowloon; vysoké věže nad 200 m se kreslí jako ostatní budovy, LOD a kvalita podle `specs/quality.md` | potvrzeno 2026-12-09 |
| X12 | Jazyk rádia | mandarínština (`zh`): XTTS s pypinyin (kantonštinu model na SPARKu neumí), `specs/radiotalk.md` | rozhodnuto 2026-12-09: XTTS + pypinyin, mandarínsky |
| X13 | Tramvaje | patrové tramvaje na kolejích z balíčku (Kennedy Town – Causeway Bay v rámci oblasti), jen vzhled navíc (patro), pravidla `specs/trams.md` beze změny | potvrzeno 2026-12-09, i užší kolize patrového vozu (`decker_width_frac`) |

**Rozhodnutí Ol1na 2026-12-09:** X1–X11 a X13 potvrzeny, X12 mandarínsky přes XTTS s pypinyin
(namlouvá jiná session); jména aut Fung 88 Cab a Pak Hok 16 zůstávají; skity Hongkongu schváleny
(bez DRAFT); obtížnost NPC v Mahjongu, xiangqi a Dračích lodích zůstává výchozí, Ol1n ji doladí
po jednotlivých hrách po zahrání.

## Stav (2026-12-07)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #529 | čeká na Ol1na |
| 2 klienti | #528 #562 #564 #563 | čeká na Ol1na (parita F-140 done) |
| 3 styl H | #529 #564 #563 (paleta v1) | paleta v1 v obou klientech; vlastní efekt (neon) až se style checkem |
| 4 grafika | #553 #554 #565 #570 + pohlednice | čeká na Ol1na (style board H, 30 portrétů, textury, 2 auta, 25 pohlednic, 8 fotomíst, 3 suvenýry) |
| 5 auta | #523, #566, #567 | čeká na Ol1na (pohled na telefonu) |
| 6 minihry | #516 #525 #526 #531 (Dračí lodě); #518 #532 #533 #534 #539 (Mahjong, xiangqi) | wip: všechny tři hry v obou klientech, spoty čekají na balíček |
| 7 skity | #520 | čeká na Ol1na (DRAFT texty) |
| 8 rádio | #530 | texty hotové, bez nahrávek (žádná použitelná mandarínská TTS na SPARKu) |
| 9 Spolu | #529, nasazení JODA | čeká na Ol1na (/v1/cities má hongkong) |
| 10 3D památky | #568 | čeká na Ol1na (6 modelů, balíček e9b825d3ac7f) |
| 11 trajekt | #529 #564 | čeká na Ol1na (travel.md v2 beze změny, F-146 nepoužito) |

## Známé (otevřené po bodech 1–2)

- **Terén Mid-Levels a Peak:** převýšení 1,0 (`city.yaml` `terrain_exaggeration`) a tolerance
  `validate_terrain` jen pro Hongkong; pás vozovky nejvýš 11,4 m od terénu ve sdílené buňce
  vracečky (dřívějších 76 m u Magazine Gap Road byl zastaralý terén balíčku e9b825d3ac7f),
  `docs/citypack.md` „Hongkong v číslech“.
- **Mostovky:** Overture vede Rumsey Street Flyover a sjezdy u Robinson Road a Connaught Road West
  ve stejné vrstvě jako silnici pod nimi (86 nízkých vzorků, `low_deck_samples`).
- **L-S11 ve W** (`web/test/bridges.test.ts`, KNOWN): balíček ad56d8962afe (terrain v6) opravil
  smyčku #11542 v Hung Homu (hrana křížící sama sebe, rozdělená na tři) a schody estakády #7575;
  podjezdy v Hung Homu (Hung Hom Bypass, Hong Wing Path) projedou, chyba byla v trase testu (vracečka
  po protisměrné větvi jednosměrky). Otevřené zůstávají dvě mostovky západním směrem v uzlech
  estakád ve vrstvě 0, které povrchový model zvedá o 15–40 m nad skutečnou ulici: Wan Chai
  Interchange #5726 (Gloucester Road 45 m vedle šroubovice ve 30 m) a pata nájezdu Cotton Tree
  Drive #7545 (silnice ve 182 m 9 m vedle Garden Road ve 160 m); jedna mřížka 8 m je neunese.

