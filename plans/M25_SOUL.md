# M25 – Soul (pod-plán)

Další město, pokyn Ol1na 2026-12-17 („Přidej Bombaj, Mexico City, Miami, Sydney, Soul, Káhira
a Bangkok“). Soul z lavičky náhradníků METROPOLE_PLAN 5.6: jízda **vpravo**, metrické jednotky,
paláce dynastie Čoson mezi skleněnými věžemi, hanokové uličky Bukchonu, potok Cheonggyecheon
v centru, městské brány a kopec Namsan s věží. Rozsah jako Buenos Aires
(`plans/M20_BUENOS_AIRES.md`), latinka místo korejského písma jako Tokio a Hongkong. M25 má paritu
**F-214** a styl **U**.

**Cíl:** jezdit po Sejong-daero od Gwanghwamunu k bráně Sungnyemun a nádraží Soul, podél
Cheonggyecheonu do Jongno k bráně Heunginjimun a k DDP, kolem paláců Gyeongbokgung,
Changdeokgung a Deoksugung, uličkami Bukchonu a Insadongu a nahoru na Namsan k věži, ve
vlastním stylu, se všemi funkcemi ostatních měst, s terénem, vodou a zelení (M5), pasem
s 25 pohlednicemi a stanicemi metra jako rychlým přesunem. iPad 6. gen. musí zůstat hratelný
(`specs/quality.md`).

Platí plány 00–09 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity). Soul bude placený
balíček (`docs/city-purchases.md`).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Soul** (`content/cities/seoul/`): oblast X1, 25 hero památek s pohlednicí, spoty pro
   obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky, 12 vstupů
   do metra, 8 fotomíst, 4 občerstvení (pojangmacha, trh Gwangjang), 3 suvenýry, bar (Euljiro).
   Bez přístavišť (X9). Celá pipeline M5 (výšky, voda, zeleň, stromy, štěrbiny), kopce Namsan
   a Bugaksan na okraji. `citypack validate seoul` projde, balíček je v `packs.lock`; hlídá se
   velikost (X11).
   Návrh 25 památek (upřesní se podle dat a X7): Gyeongbokgung, brána Gwanghwamun, Changdeokgung, Changgyeonggung, svatyně Jongmyo, Deoksugung, Sungnyemun, Heunginjimun, DDP, trh Gwangjang, trh Namdaemun, Bukchon, Insadong, Ikseon-dong, prameny Cheonggyecheonu, věž Namsan, katedrála Myeongdong, chrám Jogyesa, Bosingak, staré nádraží Soul, Seoullo 7017, náměstí Gwanghwamun se sochou krále Sejonga, Unhyeongung, Národní muzeum lidové kultury, hradby v parku Naksan.
2. **Soul v klientech** (parita F-214): registrace města (`CityId`), F balíček nabízí ke stažení
   (`specs/cities.md`), W ho stahuje jako ostatní; paleta `color.city.seoul`, přepínače stylu po
   městech; soak přepínání všech měst.
3. **Styl U – dančchong a sklo** (`specs/style.md`): tmavě šedé taškové střechy hanoků, světlé
   dřevo a bílé omítky, zelená, rumělková a modrá z malby dančchong jen na paláce a brány, chladné
   modrošedé sklo věží, borovicová zeleň Namsanu, čistý světlý asfalt; plné ploché výplně,
   vržené stíny a zebry. Oproti D (Tokio) teplejší dřevo a pestré malby trámů místo neonů. V1 =
   paleta; vlastní efekt (vzor dančchong na okapech bez textu) až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image, ne FLUX):** style check U,
   25 pohlednic `assets/postcards/seoul/<id>.png`, textury `assets/cities/seoul/`, fotomísta
   `assets/photos/seoul/`, suvenýry, portréty NPC `assets/npc/seoul/`, sprity místních aut. Bez
   čitelného textu (ani hangulu), log, vlajek, politických a vojenských symbolů a bez motivů
   ze známých seriálů.
5. **Místní vozidla** (`content/cars/`): fiktivní oranžové taxi, zelený čtvrťový minibus (maeul)
   a malý nákladní vůz trhovců s plachtou. Do té doby v Soulu parkuje 12 obecných aut (`tags`
   obsahuje `seoul`).
6. **Místní minihry** (X8, **nápady, rozhodne Ol1n**): yut nori (dice/board, házení čtyř hůlek
   a závod figurek; výchozí kandidát), jegichagi (sport, kopání opeřeného míčku do vzduchu)
   a gonggi (arcade, pět kamínků). Ddakji ne: dnes ho lidé spojují se známým seriálem. Nic se
   nestaví, dokud Ol1n nevybere.
7. **Soulské skity a pas** (`content/npc/skits/*`, `city: seoul`), portréty z bodu 4; titulky
   pohlednic latinkou v obou jazycích.
8. **Rádio:** `content/radio/jokes.seoul.yaml` (lidové korejské vtipy a pohádky, převyprávěné,
   bez politiky a Severní Koreje), namluvení offline na SPARKu (`tools/radio/voice.py`), korejsky.
9. **Spolu:** místnost Soulu (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate seoul` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Soulu na obou referenčních telefonech na Sejong-daero a v Myeongdongu; iPad 6. gen.
  hratelný na Q0 (`specs/quality.md` v2).
- Přepnutí všech měst 10× bez pádu.
- 25 pohlednic Soulu v pasu, žádná bez obrázku.
- Matice parity pro rozsah M25 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | Jongno od Gyeongbokgungu (severní hranice pod palácem) přes Bukchon, Samcheong-dong, Changdeokgung a Changgyeonggung, svatyně Jongmyo, Insadong a Ikseon-dong, Gwanghwamun a Sejong-daero, Cheonggyecheon, Euljiro, Myeongdong, Jung-gu s Deoksugungem, Sungnyemun a nádraží Soul, Dongdaemun s DDP a trhem Gwangjang, kopec Namsan s věží; asi 30 km². Řeka Han, Itaewon, Hongdae a Gangnam až v rozšíření |
| X2 | Start | Sejong-daero u brány Gwanghwamun směr jih k Sungnyemunu |
| X3 | Styl | U – dančchong a sklo (jiný než A–T) |
| X4 | Výšky budov | Overture, pak GHSL (`height_sources: [overture, ghsl]`, od 2026-12-18), default 12 m jen kde chybí obojí; terén AWS Terrain Tiles (povrchový model, krok `clean`), Namsan a úpatí Bugaksanu |
| X5 | Jména podniků | fiktivní (R10); paláce, brány, svatyně, chrámy, trhy, parky a věž na Namsanu skutečným nebo popisným jménem („věž Namsan“ bez provozovatele); bez obchodních domů, kosmetiky, bank a hotelů |
| X6 | Jména ulic | latinkou z Overture (`name_langs: [ko-Latn, en]`, revidovaná romanizace); hangul padá, klienti nemají CJK písmo (jako Tokio); titulky pohlednic latinkou v obou jazycích |
| X7 | Citlivá místa | bez prezidentského sídla Cheong Wa Dae (oblast končí pod Gyeongbokgungem), úřadu prezidenta a ministerstva obrany v Yongsanu, vojenských objektů a velvyslanectví; Gwanghwamun jen jako náměstí bez demonstrací, sochy krále Sejonga a admirála I Sun-sina jako součást náměstí bez vlajek; bez sochy dívky míru u velvyslanectví a bez uličky v Itaewonu (2022); chrámy a svatyně jen zvenku |
| X8 | Místní minihry | otevřené, rozhodne Ol1n; výchozí kandidát yut nori, dál jegichagi a gonggi |
| X9 | Rychlý přesun | stanice metra (`kind: subway`, jen jméno stanice, bez log a čísel linek v barvách), taxi ano; lanovka na Namsan jen jako kulisa; trajekty na řece Han mimo oblast |
| X10 | Voda | Cheonggyecheon jako potok (řeka v úzkém korytě pod úrovní ulic), jezírka v palácových zahradách; řeka Han mimo oblast |
| X11 | Hustota a velikost | strop velikosti balíčku 40 MB, cíl pod 12 MB |
| X12 | Jazyk rádia | korejština (`ko`) |

## Stav (2026-12-18)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #762, shared/seoul-ghsl | balíček 864477fb20bc s výškami GHSL (3,1 MB archiv, 25 km²), validate projde; čeká na Ol1na (rozsah X1, volby) |
| 2 klienti | shared/seoul-clients, flutter/seoul-clients, web/seoul-clients | wip (placený balíček ke stažení city-seoul-8819a45949f1) |
| 3 styl U | shared/seoul-clients | paleta V1 (`color.city.seoul`, `specs/style.md`); vlastní efekt čeká na style check |
| 4 grafika | – | čeká |
| 5 auta | – | čeká |
| 6 minihry | #733, #741, #742 | yut nori hotová v obou klientech (F-217); spot `bukchon_yutnori` v balíčku Soulu |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |

## Známé (otevřené po bodech 1–2)

- **Most #5397** (bez jména): skriptovaný řidič má v jednom směru mezeru pod autem 4,2 m (nad
  průjezdnou výškou, bez pádu; `web/test/bridges.test.ts`, `KNOWN`); oprava balíčku otevřená.
- **Balíček ke stažení:** každá přestavba balíčku chce `metro bundles publish seoul`, jinak vydání
  neprojde `metro bundles check`.

## Rozhodnutí Ol1n 2026-12-18 („1 ano 2 ano 3 b 4 ano 5 c 6 ano 7 ano 8 ano 9 ano 10 ano 11 ano“)

- X8: místní minihra **yut nori**.
