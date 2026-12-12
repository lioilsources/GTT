# M18 – Teherán (pod-plán)

Další město, pokyn Ol1na 2026-12-11 („pridej Havanu, Pariz, Londyn a Berlin“, „a Rim“). Jízda
**vpravo**, metrické jednotky, velkoměsto pod pohořím Alborz: široké třídy a náměstí s kruhovými
objezdy, kádžárovské historické jádro s bazarem, stálé stoupání k severu (od bazaru ~1 100 m po
Abbas Abad ~1 350 m) a dlouhá alej platanů na Valiasr. Rozsah jako Istanbul a Hongkong
(`plans/M9_ISTANBUL.md`, `plans/M11_HONGKONG.md`); citlivost jako Hongkong (X7). Souběžně staví
další města jiné sessions. M18 má paritu **F-185** a styl **N**.

**Cíl:** jezdit po Teheránu od věže Azadí po Azadi Street k univerzitě, kolem parku Laleh a muzeí,
přes Ferdowsi a Lalehzar do historického jádra (Toopkhaneh, palác Golestán, Velký bazar,
Baharestan) a po Valiasr nahoru do Abbas Abadu k mostu Tabiat, ve vlastním stylu, se všemi
funkcemi ostatních měst, s terénem, vodou a zelení (M5) a pasem s 25 pohlednicemi. iPad 6. gen.
musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–07 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Teherán** (`content/cities/tehran/`): oblast X1, 25 hero památek s pohlednicí, spoty
   pro obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky,
   11 vstupů do metra, 8 fotomíst, 4 občerstvení, 3 suvenýry, bar (džusový bar na Valiasr, alkohol
   v Íránu není). Celá pipeline M5 (výšky, voda, zeleň, stromy, štěrbiny), terén stoupající
   k Alborzu. `citypack validate tehran` projde, balíček je v `packs.lock`; hlídá se velikost.
2. **Teherán v klientech** (parita F-185): registrace města (`CityId`), F bundluje balíček
   (`bundle_cities`), W ho stahuje jako ostatní; paleta `color.city.tehran`, přepínače stylu po
   městech; soak přepínání všech měst.
3. **Styl N – perská dlaždice a tyrkys** (`specs/style.md`): písková a nepálená hliněná půda,
   prašný asfalt, tyrkysové a lapisové dlaždicové akcenty, šafránové středové čáry, granátově
   červené památky, platanová zeleň; plné ploché výplně, vržené stíny a zebry. V1 = paleta;
   vlastní efekt (vzor dlaždic na kupolích a portálech) až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image):** style check N, 25 pohlednic
   `assets/postcards/tehran/<id>.png`, textury `assets/cities/tehran/`, fotomísta
   `assets/photos/tehran/`, suvenýry, portréty NPC `assets/npc/tehran/`, sprity místních aut.
   Bez čitelného textu (perské písmo ani latinka), log, vlajek, nástěnných maleb a politických
   nebo nábožensko-politických symbolů.
5. **Místní vozidla** (`content/cars/`): fiktivní malý sedan ve stylu íránských sedmdesátek,
   žlutozelený taxík, sdílený taxík (savari) jako kulisa. Tramvaje Teherán nemá. Do té doby
   v Teheránu parkuje 12 obecných aut (`tags` obsahuje `tehran`).
6. **Místní minihry** (Ol1n si je vyžádal 2026-12-12, X8): staví se **takhte nard**
   (`specs/minigames/nard.md`, F-204): backgammon na jednu partii, mars dvojnásob, bez sázek a zdvojovací
   kostky. Vybrán jako první nápad ze seznamu, Ol1n ho může změnit. Haft sin (paměťové skládání stolu, jako
   Posuvné) a Rozvoz čaje bazarem (sprint uličkami) zůstávají nápady.
7. **Teheránské skity a pas** (`content/npc/skits/*`, `city: tehran`), portréty z bodu 4; skity jen
   o každodenním životě, jídle, bazaru a dopravě, bez politiky.
8. **Rádio:** `content/radio/jokes.fa.yaml` (lidové perské anekdoty, např. Mulla Nasreddin,
   převyprávěné), namluvení offline na SPARKu (`tools/radio/voice.py`); perštinu, pokud ji model
   umí, jinak bez nahrávek.
9. **Spolu:** místnost Teheránu (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate tehran` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Teheránu na obou referenčních telefonech na Azadi Street a na Valiasr; iPad 6. gen.
  hratelný na Q0 (`specs/quality.md` v2).
- Přepnutí všech měst 10× bez pádu.
- 25 pohlednic Teheránu v pasu, žádná bez obrázku.
- Matice parity pro rozsah M18 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | náměstí Azadí a pás podél Azadi Street k univerzitě, park Laleh s muzei, Valiasr a Keshavarz, Ferdowsi a Lalehzar, historické jádro (Toopkhaneh, palác Golestán, Velký bazar, Baharestan), pás podél Valiasr na sever do Abbas Abadu po most Tabiat; ~44 km². Věž Milad a park Mellat jsou mimo kompaktní oblast (až v rozšíření) |
| X2 | Start | Azadi Street východně od náměstí Azadí, směr univerzita |
| X3 | Styl | N – perská dlaždice a tyrkys (jiný než ostatní města, hlavně než F Istanbul) |
| X4 | Výšky budov | Overture, default 12 m (čtyřpatrové cihlové a betonové domy); terén AWS Terrain Tiles (povrchový model, krok `clean`) |
| X5 | Jména podniků | fiktivní (R10); paláce, muzea, náměstí a parky skutečným jménem v obvyklém anglickém přepisu |
| X6 | Jména ulic | anglicky / latinkou z Overture (`name_langs: [en]`); perská jména v arabském písmu padají, klienti to písmo nemají (jako Istanbul); titulky pohlednic latinkou v obou jazycích |
| X7 | Citlivá místa | jen architektura a kultura; žádné vládní, vojenské a nábožensko-politické objekty, nástěnné malby, svatyně spojené s politickými osobnostmi, bývalé velvyslanectví ani vlajky; mešita Sepahsalar jen jako architektura; stanice metra pojmenované po politických osobnostech nebo událostech nejsou spoty; jména ulic, parků a vody spojená s režimem, jeho osobnostmi a politickými událostmi klienti neukazují (Ol1n 2026-12-11, `city.yaml` `name_block`); od 2026-12-12 (Ol1n) jsou zpět Haft-e Tir, Sattar Khan, Fatemi, Shariati, Mandela, Gándhí, Lumumba a Džinnáh a skrytá ulice ukáže doložené neutrální starší jméno (`name_replace`: Taleqani → Takht-e Jamshid, Motahhari → Takht-e Tavus, Beheshti → Abbas Abad, Mofateh → Roosevelt, Nejatollahi → Villa, Qarani → Fisher Abad, Nasrallah / Islamboli → Vozara, Palestine / Haniyeh → Kakh, Bobby Sands → Churchill, Emam Khomeini → Sepah, náměstí Imam Khomeini → Toopkhaneh, Fayyazbakhsh → Varzesh, Mostafa Khomeini → Sirus, Mojahedin-e Eslam → Zhaleh, Chamran → Parkway, Lashgari → Makhsus-e Karaj, Qods → Anatole France, Jahanara → Nadid; jen jako předchozí jméno, bez dokladu před 1979: Ahmad Gasir → Bokharest, Raeisi → Pasteur, Sinwar → Bisotoon, Soleiman Khater → Amir Atabak, Abbaspour → Tavanir, Azodi → Aban); jména dynastie Pahlaví a nedoložená zůstávají skrytá (Enqelab, Jomhuri, Modarres…). Pravidlo, zdroje a výjimky: `docs/citypack.md` |
| X8 | Místní minihry | Ol1n si minihry vyžádal 2026-12-12; staví se první nápad ze seznamu, takhte nard (F-204), v obou klientech; změna výběru je dál na něm, Haft sin a rozvoz čaje zůstávají nápady |
| X9 | Trajekt | ne: Teherán nemá osobní lodní linku, přesun jen metrem |
| X10 | Tramvaje | ne: Teherán tramvaje nemá |

## Stav (2026-12-11)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #632 | čeká na Ol1na (balíček v packs.lock, validate projde) |
| 2 klienti | #632 #633 #634 | čeká na Ol1na (parita done ve W i F) |
| 3 styl N | – | paleta připravená (fragment), čeká na bod 2 |
| 4 grafika | – | čeká |
| 5 auta | #682, #692, #693 | čeká na Ol1na (Alborz 54, Alborz 54 Taksi a Chenar Savari; parita F-200 done) |
| 6 minihry | #685, #687, #688 | takhte nard v obou klientech (F-204), čeká na zahrání |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |
