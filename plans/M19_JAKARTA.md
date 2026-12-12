# M19 – Jakarta (pod-plán)

Další město, pokyn Ol1na 2026-12-11 („pridej Havanu, Pariz, Londyn a Berlin“, „a Rim“). Jízda
**vlevo** (jako Tokio, Hongkong a Londýn), metrické jednotky, rovinaté pobřežní velkoměsto:
koloniální Kota Tua a dřevěné škunery v přístavu Sunda Kelapa, čínský Glodok, obří náměstí
Merdeka s Monasem a mrakodrapy podél Thamrinu a Sudirmanu. Rozsah jako Istanbul a Hongkong
(`plans/M9_ISTANBUL.md`, `plans/M11_HONGKONG.md`); levostranný provoz řeší Tokio
(`plans/M4_TOKIO.md`). Souběžně staví další města jiné sessions. M19 má paritu **F-186** a styl **O**.

**Cíl:** jezdit po Jakartě od Bundaran HI po Jalan M.H. Thamrin k Monasu, kolem náměstí Merdeka
k mešitě Istiqlal a katedrále, po Gajah Mada a Hayam Wuruk přes Glodok do Kota Tua a k přístavu
Sunda Kelapa, přes Pasar Baru, Cikini a Menteng a po Sudirmanu k Semanggi a do Senayanu, ve
vlastním stylu, se všemi funkcemi ostatních měst, s terénem, vodou a zelení (M5) a pasem
s 25 pohlednicemi. iPad 6. gen. musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–07 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Jakarta** (`content/cities/jakarta/`): oblast X1, 25 hero památek s pohlednicí,
   spoty pro obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky,
   12 vstupů do metra (MRT a příměstské vlaky KRL, jen jména stanic), 8 fotomíst, 4 občerstvení,
   3 suvenýry, bar (Cikini). Celá pipeline M5 (výšky, voda, zeleň, stromy, štěrbiny), přístav
   a kanály (Kali Besar, Ciliwung, Banjir Kanal Barat). Levostranný provoz (`drive_side: left`).
   `citypack validate jakarta` projde, balíček je v `packs.lock`; hlídá se velikost.
2. **Jakarta v klientech** (parita F-186): registrace města (`CityId`), F bundluje balíček
   (`bundle_cities`), W ho stahuje jako ostatní; paleta `color.city.jakarta`, přepínače stylu po
   městech; soak přepínání všech měst.
3. **Styl O – batika a tropická zeleň** (`specs/style.md`): teplý krémový podklad, indigo a hnědá
   soga z batiky, tmavá tropická zeleň, terakotové střechy, monzunově šedý asfalt, zlaté akcenty
   památek; plné ploché výplně, vržené stíny a zebry. V1 = paleta; vlastní efekt (batikový vzor
   parang na náměstích) až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image):** style check O, 25 pohlednic
   `assets/postcards/jakarta/<id>.png`, textury `assets/cities/jakarta/`, fotomísta
   `assets/photos/jakarta/`, suvenýry, portréty NPC `assets/npc/jakarta/`, sprity místních aut.
   Bez čitelného textu, log, vlajek a politických symbolů (Monas jen jako architektura).
5. **Místní vozidla** (`content/cars/`): fiktivní modrý taxík, trojkolka bajaj jako kulisa,
   minibus angkot; MRT a KRL jen jako vstupy do metra. Do té doby v Jakartě parkuje 12 obecných aut
   (`tags` obsahuje `jakarta`).
6. **Místní minihry** (Ol1n si je vyžádal 2026-12-12, X8): staví se **congklak**
   (`specs/minigames/congklak.md`, F-205): mancala s mušlemi na desce 2 × 7, navazující rozdávání, zajímání
   naproti, jedno kolo. Vybrán jako první nápad ze seznamu, Ol1n ho může změnit. Pouštění draků (rytmus
   a vítr, jako Double Dutch) a Sepak takraw (žonglování míčem nohama přes síť, obratnost) zůstávají nápady.
7. **Jakartské skity a pas** (`content/npc/skits/*`, `city: jakarta`), portréty z bodu 4.
8. **Rádio:** `content/radio/jokes.id.yaml` (lidové indonéské vtipy a anekdoty, převyprávěné),
   namluvení offline na SPARKu (`tools/radio/voice.py`), indonésky, pokud to model umí.
9. **Spolu:** místnost Jakarty (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate jakarta` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Jakartě na obou referenčních telefonech na Thamrinu a v Glodoku; iPad 6. gen.
  hratelný na Q0 (`specs/quality.md` v2).
- Přepnutí všech měst 10× bez pádu.
- 25 pohlednic Jakarty v pasu, žádná bez obrázku.
- Matice parity pro rozsah M19 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | přístav Sunda Kelapa, Kota Tua (Taman Fatahillah, Kali Besar), Glodok, osa Gajah Mada a Hayam Wuruk, Pasar Baru, náměstí Merdeka s Monasem, Istiqlal a katedrála, Gambir, Cikini a Menteng, Thamrin po Bundaran HI, Sudirman po Semanggi a Senayan se stadionem Gelora Bung Karno; ~41 km². Ancol, Tanjung Priok a jih za Semanggi až v rozšíření |
| X2 | Start | Jalan M.H. Thamrin u Bundaran HI směr sever k Monasu |
| X3 | Styl | O – batika a tropická zeleň (jiný než ostatní města) |
| X4 | Výšky budov | Overture, default 15 m (nízké kampungy a obchodní domy, věže podél Thamrinu a Sudirmanu z Overture); terén AWS Terrain Tiles (povrchový model, krok `clean`) |
| X5 | Jména podniků | fiktivní (R10); mešity, kostely, chrámy, muzea a parky skutečným jménem, bez obchodních domů, hotelů a bank (Bundaran HI jako pomník Selamat Datang) |
| X6 | Jména ulic | indonésky z Overture (`name_langs: [id]`); titulky pohlednic indonésky v obou jazycích |
| X7 | Citlivá místa | jen historické, náboženské, kulturní a přístavní stavby; Monas jen jako architektura, prezidentský palác a vládní a vojenské objekty ne, žádné vlajky ani politické symboly |
| X8 | Místní minihry | Ol1n si minihry vyžádal 2026-12-12; staví se první nápad ze seznamu, congklak (F-205), v obou klientech; změna výběru je dál na něm, draci a sepak takraw zůstávají nápady |
| X9 | Trajekt | ne: lodě na Tisíc ostrovů jezdí z Muara Angke a Ancolu mimo oblast, přesun jen metrem |
| X10 | Busway | pruhy TransJakarty jsou běžné silnice, autobusy jen jako provoz |

## Stav (2026-12-11)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #632 | čeká na Ol1na (balíček v packs.lock, validate projde) |
| 2 klienti | #632 #633 #634 | čeká na Ol1na (parita done ve W i F) |
| 3 styl O | – | paleta připravená (fragment), čeká na bod 2 |
| 4 grafika | – | čeká |
| 5 auta | #682, #692, #693 | čeká na Ol1na (Nusa 12 Taksi, Tokek Tiga a Melati Angkot; parita F-201 done) |
| 6 minihry | #685, #687, #688 | congklak v obou klientech (F-205), čeká na zahrání |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |

## Známé (otevřené po bodech 1–2)

- **Mosty v Kota a Pekojan:** tři krátké mosty přes kanály (Jalan Pangeran Tubagus Angke #16100,
  Jalan Pekapuran VIII #16763, most #19528) mají v Overture schod mezi mostovkou a nábřežní
  silnicí; řidič testu z opěry spadne. `web/test/bridges.test.ts` je vede jako `KNOWN`.
- **Podjezd pod estakádami Satrio a Hamka:** hrana 3786 vede těsně vedle pilířů nájezdů, řidič testu
  potřebuje záchranu (`KNOWN_UNDER`).
- ~~**Jakartský záliv:**~~ opraveno: mořský polygon Overture s NULL `source_tags` filtr tunelů
  v `nature.go` už nezahodí, přístav Sunda Kelapy je moře (Teluk Jakarta). Oblast končí u pobřeží
  podle X1; posunout ji na sever do zálivu jde, ale mění graf (`docs/citypack.md`).
