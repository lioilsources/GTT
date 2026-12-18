# M27 – Bangkok (pod-plán)

Další město, pokyn Ol1na 2026-12-17 („Přidej Bombaj, Mexico City, Miami, Sydney, Soul, Káhira
a Bangkok“). Bangkok z lavičky náhradníků METROPOLE_PLAN 5.6: jízda **vlevo** (jako Tokio,
Londýn a Jakarta), metrické jednotky, řeka Chao Phraya s říčními loděmi, zlacené chrámy ostrova
Rattanakosin, čínská čtvrť Yaowarat, estakády BTS nad Silomem a park Lumphini. Rozsah jako
Buenos Aires (`plans/M20_BUENOS_AIRES.md`), levostranný provoz z Tokia (`plans/M4_TOKIO.md`),
lodě jako rychlý přesun z Londýna (`plans/M15_LONDYN.md`). M27 má paritu **F-216** a styl **W**.

**Cíl:** jezdit kolem Wat Pho a přes řeku k Wat Arun, k Zlaté hoře a Obří houpačce, po
Yaowarat Road čínskou čtvrtí k nádraží Hua Lamphong, po Rama IV k parku Lumphini, po Silomu
a Sathornu pod estakádami k věžím u řeky a na sever k Siamu, ve vlastním stylu, se všemi
funkcemi ostatních měst, s terénem, vodou a zelení (M5), pasem s 25 pohlednicemi, říčními
loděmi po Chao Phraya a stanicemi BTS a MRT jako rychlým přesunem. iPad 6. gen. musí zůstat
hratelný (`specs/quality.md`).

Platí plány 00–09 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity). Bangkok bude
placený balíček (`docs/city-purchases.md`).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Bangkok** (`content/cities/bangkok/`): oblast X1, 25 hero památek s pohlednicí,
   spoty pro obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky,
   12 vstupů do BTS a MRT (jen jména stanic), 8 fotomíst, 4 občerstvení (pouliční vývařovny),
   3 suvenýry, bar (Silom), 5 přístavišť říčních lodí (X9). Celá pipeline M5 (výšky, voda, zeleň,
   stromy, štěrbiny), Chao Phraya a kanály (khlongy), estakády jako vrstvy. Levostranný provoz
   (`drive_side: left`). `citypack validate bangkok` projde, balíček je v `packs.lock`; hlídá se
   velikost (X11).
   Návrh 25 památek (upřesní se podle dat a X7): Wat Pho, Wat Arun, Zlatá hora (Wat Saket), Obří houpačka a Wat Suthat, Loha Prasat, Pak Khlong Talat, pevnost Phra Sumen, Yaowarat Road, Wat Mangkon Kamalawat, Wat Traimit, nádraží Hua Lamphong, Talat Noi, ulička Sampeng, park Lumphini, věž Mahanakhon, svatyně Erawan, katedrála Nanebevzetí, mešita Haroon, chrám Sri Mariamman, Wat Kalayanamit, kostel Santa Cruz, stará celnice, Museum Siam, khlong Ong Ang, Tha Tien.
2. **Bangkok v klientech** (parita F-216): registrace města (`CityId`), F balíček nabízí ke
   stažení (`specs/cities.md`), W ho stahuje jako ostatní; paleta `color.city.bangkok`, přepínače
   stylu po městech; soak přepínání všech měst.
3. **Styl W – zlato a khlong** (`specs/style.md`): zlatá a rumělková chrámových střech,
   zelené a oranžové glazované tašky, bílé štuky chedí, hnědá řeka Chao Phraya, sytá tropická
   zeleň, šedý beton estakád a dusný opar, růžová a zelenožlutá z taxíků jako akcenty; plné ploché
   výplně, vržené stíny a zebry. Oproti O (Jakarta) zlato a glazované tašky místo batiky
   a terakoty. V1 = paleta; vlastní efekt (třpyt zlata a skleněné mozaiky na střechách bez
   postav) až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image, ne FLUX):** style check W,
   25 pohlednic `assets/postcards/bangkok/<id>.png`, textury `assets/cities/bangkok/`, fotomísta
   `assets/photos/bangkok/`, suvenýry, portréty NPC `assets/npc/bangkok/`, sprity místních aut.
   Bez čitelného textu (ani thajského písma), log, vlajek, **portrétů a symbolů královské rodiny**,
   politických symbolů a soch Buddhy (ani jako suvenýr nebo dekor).
5. **Místní vozidla** (`content/cars/`): fiktivní tuk-tuk (jiný tvar než jakartský Tokek Tiga),
   růžové taxi a songthaew (pick-up s lavicemi). Do té doby v Bangkoku parkuje 12 obecných aut
   (`tags` obsahuje `bangkok`).
6. **Místní minihry** (X8, **nápady, rozhodne Ol1n**): mak ruk (board, thajské šachy, zkrácená
   partie; výchozí kandidát), kruhový takraw (sport, ratanový míč do zavěšeného koše) a plovoucí
   trh (service, prodej z loďky podle objednávek). Nic se nestaví, dokud Ol1n nevybere.
7. **Bangkocké skity a pas** (`content/npc/skits/*`, `city: bangkok`), portréty z bodu 4; titulky
   pohlednic latinkou v obou jazycích.
8. **Rádio:** `content/radio/jokes.bangkok.yaml` (lidové thajské příběhy o Si Thanonchaiovi,
   převyprávěné, bez politiky, monarchie a náboženství), namluvení offline na SPARKu
   (`tools/radio/voice.py`), thajsky, pokud to model umí (jinak jako Jakarta příbuzný jazyk nebo
   angličtina, rozhodne Ol1n).
9. **Spolu:** místnost Bangkoku (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate bangkok` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Bangkoku na obou referenčních telefonech v Yaowaratu a na Silomu pod BTS; iPad 6. gen.
  hratelný na Q0 (`specs/quality.md` v2).
- Jízda vlevo; přepnutí všech měst 10× bez pádu.
- 25 pohlednic Bangkoku v pasu, žádná bez obrázku.
- Matice parity pro rozsah M27 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | jižní část ostrova Rattanakosin (Wat Pho, Tha Tien, Pak Khlong Talat), Wat Saket se Zlatou horou, Wat Suthat a Obří houpačka, Phra Nakhon po Banglamphu a Phra Sumen, protější břeh Thonburi s Wat Arun a Wat Kalaya, Yaowarat a Sampeng, Talat Noi, Hua Lamphong, Pathum Wan se Siamem, park Lumphini, Silom, Sathorn a Bang Rak po most Taksin; asi 36 km². Dusit, Chatuchak a Sukhumvit až v rozšíření |
| X2 | Start | Charoen Krung u Yaowaratu směr západ k řece a Wat Pho |
| X3 | Styl | W – zlato a khlong (jiný než A–V) |
| X4 | Výšky budov | Overture (výška, jinak patra), pak GHSL (`height_sources: [overture, ghsl]`, od 2026-12-18), default 12 m jen kde chybí obojí; terén AWS Terrain Tiles (povrchový model, krok `clean`), rovina delty |
| X5 | Jména podniků | fiktivní (R10); chrámy, nádraží, trhy, parky a mosty skutečným jménem; věže podle jména stavby bez sponzora; bez obchodních center, hotelů a bank |
| X6 | Jména ulic | anglicky nebo latinkou z Overture (`name_langs: [en, th-Latn]`); thajské písmo padá, klienti ho nemají; titulky pohlednic latinkou v obou jazycích |
| X7 | Citlivá místa | **lèse-majesté**: žádné portréty, jména ani symboly královské rodiny, ani na billboardech u silnic; Velký palác, Wat Phra Kaew, Sanam Luang, palác Dusit a Chitralada nejsou pohlednicí ani spotem (Velký palác jen jako obrys budov za zdí, **rozhodne Ol1n**); bez Pomníku demokracie, Government House a vojenských objektů; chrámy jen zvenku, bez soch Buddhy jako dekoru nebo suvenýru; svatyně Erawan jen zvenku |
| X8 | Místní minihry | otevřené, rozhodne Ol1n; výchozí kandidát mak ruk, dál kruhový takraw a plovoucí trh |
| X9 | Rychlý přesun | říční loď jako v Londýně (`specs/travel.md` v2): přístaviště Tha Tien, Tha Chang, Ratchawong, Si Phraya a Sathorn jako `kind: ferry`, ve hře „říční loď“ bez dopravce a barev vlajek linek (R10), převoz k Wat Arun jako krátká plavba; stanice BTS a MRT (`kind: subway`, jen jméno stanice), taxi ano |
| X10 | Voda | Chao Phraya jako řeka podle dat Overture, khlongy (Ong Ang, Phadung Krung Kasem) jako kanály, jezero v parku Lumphini |
| X11 | Hustota a velikost | strop velikosti balíčku 40 MB, cíl pod 12 MB |
| X12 | Jazyk rádia | thajština (`th`) |

## Stav (2026-12-17)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | shared/bangkok-pack, shared/bangkok-ghsl | čeká na Ol1na (pack-bangkok-1f1ffb8370a4 s výškami GHSL, 4,6 MB, validate projde) |
| 2 klienti | #738 #745 #746 | čeká na Ol1na (parita done ve W i F; placený balíček ke stažení city-bangkok-13e9a6447c5e) |
| 3 styl W | shared/bangkok-clients | paleta V1 (`color.city.bangkok`, `specs/style.md`); vlastní efekt čeká na style check |
| 4 grafika | – | čeká |
| 5 auta | – | čeká |
| 6 minihry | #766 #773 #774 shared/makruk-done | čeká na Ol1na: mak ruk (F-220, `specs/minigames/makruk.md`, rozhodnutí Ol1na 2026-12-18) hotový v obou klientech, spot `tha_tien_makruk` (stolky v soi u Tha Tien) v balíčku f114575830a3 (s výškami GHSL nyní 1f1ffb8370a4); takraw a plovoucí trh zůstávají nápady |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |

## Rozhodnutí Ol1n 2026-12-18 („1 ano 2 ano 3 b 4 ano 5 c 6 ano 7 ano 8 ano 9 ano 10 ano 11 ano“)

- X8: místní minihra **mak ruk**.
- X7: bez Velkého paláce, Wat Phra Kaew a královské rodiny potvrzeno; ulice pojmenované po králích (Rama I–VI Road, Ratchadamnoen) zůstávají.
