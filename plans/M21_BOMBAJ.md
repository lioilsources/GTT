# M21 – Bombaj (pod-plán)

Další město, pokyn Ol1na 2026-12-17 („Přidej Bombaj, Mexico City, Miami, Sydney, Soul, Káhira
a Bangkok“). Bombaj je město č. 10 z METROPOLE_PLAN 5.6: jízda **vlevo** (jako Tokio, Hongkong,
Londýn a Jakarta), metrické jednotky, hustý provoz, promenáda Marine Drive u Arabského moře,
viktoriánská gotika ve Fortu, art deco podél Oválu a černožluté taxíky. Rozsah jako Buenos Aires
a Jakarta (`plans/M20_BUENOS_AIRES.md`, `plans/M19_JAKARTA.md`); levostranný provoz řeší Tokio
(`plans/M4_TOKIO.md`). M21 má paritu **F-219** (F-210 dostala lotería) a styl **Q**.

**Cíl:** jezdit po Marine Drive od Nariman Point k pláži Girgaum Chowpatty a nahoru na Malabar
Hill k Hanging Gardens a Banganga, Fortem kolem Rajabai Clock Tower, Flora Fountain a nádraží
CSMT, přes Kala Ghoda a Colabu ke Gateway of India, přes Crawford Market a Kalbadevi do Byculla
a po pobřeží k Haji Ali, ve vlastním stylu, se všemi funkcemi ostatních měst, s terénem, vodou
a zelení (M5), pasem s 25 pohlednicemi a stanicemi metra a příměstské železnice jako rychlým
přesunem. iPad 6. gen. musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–09 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity). Bombaj bude
placený balíček jako ostatní města mimo New York a Prahu (`docs/city-purchases.md`).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Bombaj** (`content/cities/mumbai/`): oblast X1, 25 hero památek s pohlednicí, spoty
   pro obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky,
   12 vstupů do metra (linka 3 a příměstské stanice, jen jména), 8 fotomíst, 4 občerstvení,
   3 suvenýry, bar (Colaba). Bez přístavišť (X9). Celá pipeline M5 (výšky, voda, zeleň, stromy,
   štěrbiny), Back Bay a Arabské moře. Levostranný provoz (`drive_side: left`). Výšky budov jsou
   v Overture slabé (METROPOLE_PLAN 5.6), doplní je GHSL (X4). `citypack validate mumbai`
   projde, balíček je v `packs.lock`; hlídá se velikost (X11).
   Návrh 25 památek (upřesní se podle dat a X7): Gateway of India, nádraží CSMT, Rajabai Clock Tower, Flora Fountain, Marine Drive, Girgaum Chowpatty, Hanging Gardens, Kamala Nehru Park, Banganga, Haji Ali Dargah, chrám Mahalakshmi, chrám Mumba Devi, Crawford Market, muzeum CSMVS, Jehangir Art Gallery, David Sassoon Library, Afghan Church, katedrála sv. Tomáše, synagoga Keneseth Eliyahoo, art deco fronta Oval Maidanu, nádraží Churchgate, stadion Wankhede, Sassoon Docks, Wellington Fountain, Mani Bhavan.
2. **Bombaj v klientech** (parita F-219): registrace města (`CityId`), F balíček nabízí ke stažení
   (`specs/cities.md`), W ho stahuje jako ostatní; paleta `color.city.mumbai`, přepínače stylu po
   městech; soak přepínání všech měst.
3. **Styl Q – gotika a monzun** (`specs/style.md`): buvolí a modrošedý čedič viktoriánské gotiky,
   tmavý teak, vybledlé art deco krémové a mátové omítky, černá a žlutá z taxíků jako akcenty,
   šedozelené monzunové moře, mokrý tmavý asfalt, aksamitníková oranž na památky; plné ploché
   výplně, vržené stíny a zebry. Oproti I (Havana) tmavší kámen a monzunová šeď místo slunných
   pastelů. V1 = paleta; vlastní efekt (monzunový déšť a lesk vozovky) až se specifikací a style
   checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image, ne FLUX):** style check Q,
   25 pohlednic `assets/postcards/mumbai/<id>.png`, textury `assets/cities/mumbai/`, fotomísta
   `assets/photos/mumbai/`, suvenýry, portréty NPC `assets/npc/mumbai/`, sprity místních aut.
   Bez čitelného textu, log, vlajek, stranických a politických symbolů a bez filmových plakátů.
5. **Místní vozidla** (`content/cars/`): fiktivní černožlutý taxík (zaoblený sedan ze šedesátých
   let), červený městský autobus a autorikša jako kulisa. V jižní Bombaji rikši ve skutečnosti
   nesmějí, proto jen na okraji oblasti (Haji Ali, Byculla). Do té doby v Bombaji parkuje
   12 obecných aut (`tags` obsahuje `mumbai`).
6. **Místní minihry** (X8, **nápady, rozhodne Ol1n**) z katalogu METROPOLE_PLAN 9.4 č. 98–100:
   carrom (flick, kameny do rohových kapes; výchozí kandidát), gully kriket (sport, kriket
   v uličce) a rozvoz obědů (drive, krabičky dabbawalů podle barevných kódů). Nic se nestaví,
   dokud Ol1n nevybere.
7. **Bombajské skity a pas** (`content/npc/skits/*`, `city: mumbai`), portréty z bodu 4.
8. **Rádio:** `content/radio/jokes.mumbai.yaml` (lidové indické vtipy a příběhy o Birbalovi
   a Akbarovi, převyprávěné, bez politiky, náboženství a kast), namluvení offline na SPARKu
   (`tools/radio/voice.py`), hindsky (X12).
9. **Spolu:** místnost Bombaje (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate mumbai` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Bombaji na obou referenčních telefonech na Marine Drive a ve Fortu; iPad 6. gen.
  hratelný na Q0 (`specs/quality.md` v2).
- Jízda vlevo; přepnutí všech měst 10× bez pádu.
- 25 pohlednic Bombaje v pasu, žádná bez obrázku.
- Matice parity pro rozsah M21 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | Colaba po Sassoon Docks a Gateway of India, Kala Ghoda, Fort a Ballard Estate, Churchgate a Oval Maidan, Nariman Point, Marine Drive, Girgaum Chowpatty, Malabar Hill (Hanging Gardens, Kamala Nehru Park, Banganga), Kalbadevi a Crawford Market, CSMT, Byculla, Tardeo a Mahalaxmi po Haji Ali; asi 36 km². Worli, Bandra a most Sea Link až v rozšíření |
| X2 | Start | Marine Drive u Nariman Point směr sever k Chowpatty |
| X3 | Styl | Q – gotika a monzun (jiný než A–P) |
| X4 | Výšky budov | Overture, kde chybí GHSL (METROPOLE_PLAN 5.6), default 15 m; terén AWS Terrain Tiles (povrchový model, krok `clean`), Malabar Hill jako jediný kopec |
| X5 | Jména podniků | fiktivní (R10); nádraží, muzea, kostely, chrámy, mešity a parky skutečným jménem; bez hotelů (ani Taj Mahal Palace), kaváren, kin a bank; stadion jako „stadion Wankhede“ bez týmů |
| X6 | Jména ulic | anglicky z Overture (`name_langs: [en]`); maráthská jména v dévanágarí padají, klienti to písmo nemají; titulky pohlednic anglicky v obou jazycích |
| X7 | Citlivá místa | bez vládních, soudních a vojenských budov (Mantralaya, Vidhan Bhavan, Bombay High Court, sídlo BMC, Raj Bhavan, námořní loděnice a INS Angre ve Fortu); bez míst útoků z 26. 11. 2008 jako pohlednic (hotel Taj, Leopold Cafe); Haji Ali, Mahalakshmi, Mumba Devi a kostely jen zvenku a s úctou; žádné vlajky ani stranické symboly |
| X8 | Místní minihry | otevřené, rozhodne Ol1n; výchozí kandidát carrom, dál gully kriket a rozvoz obědů (katalog 9.4 č. 98–100) |
| X9 | Rychlý přesun | stanice metra linky 3 a příměstské železnice (`kind: subway`, jen jméno stanice, bez log), taxi ano; lodě od Gateway of India na Elephantu a do Mandwy vedou mimo oblast, přístaviště nejsou |
| X10 | Voda | Arabské moře a Back Bay jako moře (`sea`) podle dat Overture, Banganga jako jezírko; Oval a Azad Maidan jako zeleň |
| X11 | Hustota a velikost | strop velikosti balíčku 40 MB, cíl pod 12 MB; hustá zástavba Kalbadevi se při překročení zjednoduší |
| X12 | Jazyk rádia | hindština (`hi`, bombajská); maráthštinu zvážit, jen když ji hlasový model umí lépe |

## Stav (2026-12-17)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #726 | čeká na Ol1na (pack-mumbai-d7bf3cc3e2ec, 3,0 MB, validate projde) |
| 2 klienti | #747 #749 #750 | čeká na Ol1na (parita done ve W i F; placený balíček ke stažení city-mumbai-fb82ff20b361) |
| 3 styl Q | shared/mumbai-clients | paleta V1 (`color.city.mumbai`, `specs/style.md`); vlastní efekt čeká na style check |
| 4 grafika | – | čeká |
| 5 auta | – | čeká |
| 6 minihry | carrom (F-218) | hotovo, čeká na Ol1na: spec, vektory, klienti W (#781) a F (#782), spot `khetwadi_carrom` (pack-mumbai-2672c71f6f64, #736) |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |
| X4 výšky GHSL | shared/citypack-ghsl | hotovo (pack-mumbai-88f80d9cdf80, 3,0 MB; 28 972 obrysů s výškou GHSL) |

## Známé (otevřené po bodech 1–2)

- **A Patil Flyover:** skriptovaný řidič v jednom směru ztratí mostovku (bez pádu,
  `web/test/bridges.test.ts`, `KNOWN`); prověřit po přestavbě balíčku s výškami z GHSL (X4).
- **Balíček ke stažení:** po přestavbě balíčku s výškami z GHSL (X4, balíček 88f80d9cdf80) znovu
  publikovaný jako `city-mumbai-095836be065e`; každá další přestavba chce `metro bundles publish
  mumbai`, jinak vydání neprojde `metro bundles check`.

## Rozhodnutí Ol1n 2026-12-18 („1 ano 2 ano 3 b 4 ano 5 c 6 ano 7 ano 8 ano 9 ano 10 ano 11 ano“)

- X8: místní minihra **carrom** (první kandidát).
- X4: výšky budov doplní nový krok pipeline z GHSL (Overture má výšku jen u 25 z 34 229 budov); balíček se pak přestaví. Hotovo: `height_sources: [overture, ghsl]`, pack-mumbai-88f80d9cdf80 (docs/citypack.md „Výšky z GHSL“).
