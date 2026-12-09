# M7 – Památky ve 3D (pod-plán)

Plán: `Prompts/06-METROPOLE_LANDMARKS3D_PLAN.md`. Spec: `specs/models.md` v1. Parita F-085.
Rozsah tohoto kola: jen `prague_castle` (areál Hradu s katedrálou sv. Víta, K4), fáze H0 → H2 ve W.
Defaulty kap. 11: bez textur (K2), F až po vystřelení (K3, K6).

**Brána K1 (Ol1n 2026-12-09):** ano, pokračovat na další 3D památky. Zaznamenáno jen rozhodnutí;
další dávka památek je samostatný úkol (M7-H2 dál čeká jen na pohled a 60 fps na telefonu); první je H8 níže.

## H0 – ověření dat (Praha, 2026-11-27)

| OVĚŘ | Zjištění |
|---|---|
| Kde se stahuje | ArcGIS Online, uživatel `opendatapraha` (portál opendata.geoportalpraha.cz). Každý mapový list 1 : 5000 má položku `BD3_Prah_<list>` typu GML (CityGML), vedle ní `_shp`, `_mp` (multipatch), `_dwg`, `_dgn`. Bez přihlášení, bez captchy: `https://www.arcgis.com/sharing/rest/content/items/<id>/data`. |
| Licence | CC BY 4.0, „data base © IPR Praha“ (stránka otevřených dat geoportalpraha.cz, `licenseInfo: CC BY` u položek). **Lze.** |
| List s Hradem | **Praha 7-1** (číslo 57-1; klad `MAP_CUR_MAP_ML_5000_P`), S-JTSK x −745 006 … −742 506, y −1 044 008 … −1 042 008. Celý areál včetně Pohořelce a Hradčanského náměstí leží v tomto jednom listu. Položka `88dc83fcd48c4ac9aec3532c19395d72`, upravená 2023-11-20. |
| Velikost | `BD3_Prah_7-1.gml` 172 481 904 B (172 MB, nekomprimované XML ISO-8859-1), sha256 `5d356c0a…dd04d50`. V `run/citypack/prague/raw/models/`, ne v gitu. |
| Souřadnice | S-JTSK / Křovák East North (EPSG:5514; v souboru `srsName="unknown"`), x, y záporné. Výšky Bpv (184–380 m v listu). WGS84 verze ke stažení není. Převod: polynom 2. stupně proložený PROJ (DuckDB `ST_Transform(..., 'EPSG:5514', <místní eqc>)`) na mřížce 5 × 5 přes obálku listu, reziduum 1 mm (afinní převod by měl 0,28 m). |
| Formát | Export CityGRID Manager 16. Plochy pod `lod3MultiSurface` (podrobné střechy), `lod3Solid` jsou jen odkazy xlink na tytéž polygony. List: 3 266 budov, 5 347 částí (`BuildingPart`), 3 220 instalací (`BuildingInstallation`: komíny, vikýře), 46 115 střešních, 77 128 stěnových a 8 092 základových ploch. `bldg:usage` na části: „sikma stresni plocha“, „vodorovna stresni plocha“, „vyznacna vez na strese“ (231×). |
| Jak je Hrad a katedrála | Katedrála je jedna budova `_70215` (pata 256,4–257,3 m Bpv, nejvyšší bod 90,3 m nad patou), věže a fiály jako části „vyznacna vez na strese“, střechy podrobně, stěny svisle od terénu. Areál Hradu = desítky samostatných budov (palác `_70087` s 1 498 trojúhelníky, západní křídlo `_70263`, Zlatá ulička, Černá věž …), každá s vlastní patou ve svahu. |
| Trojúhelníky Hradu | Výběr `content/cities/prague/models.yaml` (oblast areálu + budova památky + 2 m): 48 budov zdroje. Surově 6 702 trojúhelníků, po čištění (svaření 0,1 m, bez podlah, bez skupin pod 1,5 m) **6 231** – pod výjimkou 12 000 z kap. 8, nad výchozími 4 000 (proto `max_tris: 12000` v `models.yaml`). |
| `models.pb` Prahy | 56,8 kB po gzipu (limit 1,5 MB). Střešní plán 296 polygonů (limit 400), `replaces` 28 budov Overture. |
| Pata vs terén | Terén Prahy je zatím AWS Terrain Tiles (EU-DEM ~25 m, povrchový model) se silnicemi zarovnanými `conform`. Proti zemi zdroje (laser IPR) se na hraně hradního ostrohu rozchází o metry: pod katedrálou zdroj 256,4–257,3 m, DEM 248–253 m, na Hradčanském náměstí naopak výš. První verze stavěla patu na nejnižší terén pod půdorysem (jako budovy): 12 z 48 částí bylo zahrabaných víc než 2 m (nejvíc 10,1 m) a katedrála ve hře „seděla v jámě“. Teď pata = medián (terén − země zdroje) a spodní vrcholy stěn sjedou po terénu dolů: žádná stěna nevisí, `validate` bez varování. Přesnost zlepší DMR 5G (M5-S4). |
| Karlův most | Mimo rozsah tohoto kola (mosty jsou v IPR samostatná sada „Mosty 3D“ za celou Prahu). |

Licence ostatních měst (kap. 4.1): v tomto kole neověřováno – New York **nejasné**, Tokio (PLATEAU,
PDL 1.0) **lze podle plánu, neověřeno v datech**, Moskva **nelze** (úřední model není, záloha Overture).
Doloží H0 pro H5/H6. Tokio ověřené v H5 (níže): **lze**, New York ověřený v H5 (níže): **lze**.

## H1 – pilot v datech

Krok `citypack models` (`tools/citypack/internal/steps/models.go`, čtečka `internal/citygml`),
`models.pb` v balíčku (`Manifest.models_version` 1, atribuce IPR), `validate` (rozpočty, indexy,
pata, vzdálenost od bodu památky, atribuce, `replaces`), náhled
`run/citypack/prague/preview/models/prague_castle.png` (plán shora a šikmo z jihozápadu).
Balíček bez `models.pb` dál funguje (klienti ho berou jako volitelný).

## H2 – šikmý pohled ve W

W PR #325 (`web/src/world/models.ts`, `web/src/render/modelGeometry.ts`, `worldView`), viz
`specs/models.md`: model do `near_m` 600 m s hysterezí 50 m, `replaces` (57 budov Overture včetně
~40 částí katedrály) ve vlastních sítích, stíny z hranolů střešního plánu, plán shora.

Čas snímku (headless Chromium se SwiftShaderem, tedy CPU – jen poměr): Hradčanské náměstí, šikmý
pohled, p50 77 ms s modelem proti 70,7 ms bez (+9 %, limit +10 %), +10,7 tis. trojúhelníků
(model 6,2 tis. + stíny plánu, minus skryté budovy), +2 draw cally. Na telefonech měří Ol1n
(`plans/verify.yaml` M7-H2). Scéna `prague-landmarks` v `bench` zatím není: `web/test/pragueHills.test.ts`
pevně hlídá seznam pražských tras, přidá se se změnou testu ve W.

## H2b – materiály a fasáda (specs/models.md v2)

Podnět Ol1n: „katedrále chybí správná textura“ – v1 kreslila všechny stěny barvou `landmark` (zelená).
Pipeline už čte `WallSurface` / `RoofSurface` (`GroundSurface` jen pro patu) a teď třídu ukládá do
`ModelPart.surfaces`; role: omítka `wall`, katedrála `_70215` kámen `stone` a břidlice `slate`
(`models.yaml` `walls` / `roles`), měď na věžích IPR a na štíhlých vysokých částech
(`models.copper_min_top_m` 30 m, `copper_slender` 0,4: v areálu jen věže katedrály a dvě ploché
střechy hlavní věže). Barvy `color.model.*`, `color.modelFacade.*`. W: procedurální fasáda (lomená
okna a opěráky na kameni, okenní textura budov na omítce, pruhy po spádnici na střechách), tři sítě
na model. Fotorealistický mesh IPR (CC BY, OBJ + JPG po listech, list Hradu 1,25 GB) zatím ne:
objem, souvislá síť bez budov a značky na fotkách (R10).

## H1b – pilotní pětice (specs/models.md v3, brána K1 schválena)

Ol1n schválil K1 nad snímky Hradu: pokračuje se zbytkem pilotu (kap. 11 K4). Staroměstská radnice
v pilotu není (K4: Hrad, Karlův most s věží, Týn, sv. Mikuláš, Národní divadlo), přijde s H4.

**Data.** Všechny čtyři nové památky leží ve stejném listu **Praha 7-1** jako Hrad, jiné listy
CityGML nejsou potřeba. Karlův most v 3D modelu budov není: IPR ho vede v sadě „Mosty 3D“
(`mosty_shp`, ArcGIS položka `622e66a29f3d459a8dbc57939954db8c`, 1,7 MB zip, polygonZ v S-JTSK,
21 406 ploch za celou Prahu, `ID_BUD`; Karlův most = `1000484`, 854 ploch, 466 m). Stažené do
`run/citypack/prague/raw/models/mosty_shp/`, ne do gitu. CityGRID nedává plochám mostu orientaci
ani třídu (střecha/stěna), proto v3 kreslí svislé plochy mostu z obou stran.

| Památka | Zdroj | Materiály | Trojúhelníky |
|---|---|---|---|
| `tyn_church` | `_79878` | kámen, břidlicová střecha i špice (`towers`, IPR je značí jako věže → jinak měď) | 584 |
| `st_nicholas` | `_76469` kostel, `_77005` zvonice | omítka, měděná kopule a střechy | 368 |
| `national_theatre` | `_89947` | omítka, tmavá střecha `slate` (modrozlatá by chtěla novou roli; barva `color.model.*.slate` stačí) | 419 |
| `bridge_tower` | most `bridge:1000484` + věže `_81184`, `_78361`, `_78667` | kámen, břidlicové střechy věží; most textura spár (`SURFACE_ROOF`) | 4 239 (most 3 767 po ořezu) |
| `prague_castle` | beze změny výběru | – | 6 106 (85 budov, viz níže) |

Celkem **11 716 trojúhelníků** (limit města 120 000), `models.pb` **85,8 kB** po gzipu (limit 1,5 MB).
**Výjimka:** `bridge_tower` `max_tris: 6000` (výchozí 4 000): svislé plochy mostu jsou dvakrát
(neorientované prstence), most sám ~3 800, tři věže ~500. Pod stropem výjimek 12 000.

**Oprava souřadnic (v3).** Převod S-JTSK šel přímo do sférické projekce města; PROJ k ní nemá
datum a vzal „ballpark“ převod bez posunu S-JTSK → WGS84. Všechny modely tak ležely **~117 m na
severovýchod** (Týn: model v (199, 120) místo (121, 33)), včetně publikovaného Hradu (v2 vybíral
48 budov z posunuté oblasti, teď 85 budov skutečného areálu, 6 106 trojúhelníků, `replaces` 96).
V3 převádí přes EPSG:4326 a projekci balíčku jako Overture; věž mostu sedí na bodu památky
(< 4 m), Mikuláš < 1 m.

**Most v balíčku.** Karlův most je ve hře pěší zóna nad vodou (sloupky zóny, žádná hrana grafu,
auto na něm „potopí“ a odtáhne se) a tak zůstává: model je jen obraz, kolize ani graf se nemění.
Výška: skutečná, bez zobrazovací škály; mostovka na obou koncích na terénu (medián v pásu
`bridge_end_m` 15 m). Převýšené břehy se liší o 23,5 m (Malá Strana 39,2 m, Staré Město 15,7 m
herní výšky), proto lineární smyk mezi konci (~5 % podél mostu). Pod mostem jsou na Kampě
uličky Na Kampě / U Lužického semináře a Saská u Malostranských věží: `pack` zahodí 46
trojúhelníků mostu, které by v pásu −0,3 … +4,5 m nad silnicí zakryly cestu nebo bojovaly
o hloubku; `validate` to pak hlídá (0 vzorků). Model se vybírá od nejbližší části k bodu
památky (staroměstská věž), takže síť mostu vzniká s chunkem věže.

**Nasazení a čas snímku** (PR #332, balíček `f51c0132458b`, nasazený web, headless Chromium se
SwiftShaderem, tedy CPU – jen poměr; dvě kola model zapnutý / vypnutý `tuning.models.enabled`,
po 9 s):

| Místo | model zapnutý p50 / p90 | vypnutý p50 / p90 | trojúhelníky scény |
|---|---|---|---|
| Hrad s mostem (Mostecká u Malostranského náměstí, Hrad + most + Mikuláš) | 80,8 / 88,9 a 83,5 / 88,7 ms | 80,8 / 91,3 a 85,4 / 98,8 ms | +5,5–8 tis., +4–6 draw callů |
| Staroměstské náměstí (Týn, most) | 87,9 / 100 a 88,0 / 96,2 ms | 87,9 / 99,3 a 89,2 / 97,8 ms | +0,8–0,9 tis., +1–2 draw cally |

Rozdíl je v šumu (SwiftShader drží snímek u stropu 100 ms, p99 je saturované). Na telefonech
měří Ol1n (`plans/verify.yaml` M7-H1b).

## H2c – fotografická textura (zkouška, odložená)

**Rozhodnutí Ol1na 2026-11-28:** zůstává kreslená procedurální fasáda (H2b); fotografická textura
z IPR „Fotorealistický 3D model“ (CC BY 4.0) je odložená.

- **Zkouška:** bake fotografií na LOD2 katedrály sv. Víta, textura 1024² a 2048²; balíček +0,3–1 MB,
  paměť GPU 5,6–22 MB, čas snímku v šumu.
- **Proč odloženo:** tmavé a zrnité, jiné slunce než ve hře, nesedí stylem města, věže bez mědi,
  v noci bez oken.
- **Kód:** větve `web/photo-texture-trial` a `shared/photo-texture-bake`, bez PR.
- **Případné zavedení:** jen hero památky, 1024² v KTX2, auto-expozice a míchání s barvou role,
  krok `citypack models-photo` s vlastní specifikací.

## H1c – oprava sv. Mikuláše (specs/models.md v4, 2026-11-28)

Podnět Ol1n: „Chrám svatého Mikuláše je mimo, je to budova celá v bílé.“ **Ověřeno:** výběr je
správný (kostel `_76469` a zvonice `_77005`, jezuitská kolej `_75652` a sousední domy ve výběru
nejsou), model sedí na bodu památky (kotva < 1 m, střešní plán proti půdorysům Overture posun 3,5 m,
tj. v šumu kreslení Overture). **Příčina:** materiály. `roles: {_76469: copper}` dávalo měď všem
střechám, takže střecha lodi i kopule byly jedna světle zelená plocha a světlá stěna `#E8E0CE`
s okenní texturou ve hře vypadala bíle; z Mostecké (pozice snímků H1b) je navíc kopule nad horním
okrajem obrazu a vidět je jen loď. **Oprava:** střecha lodi `slate` (tmavá), kopule (věž IPR)
a zvonice dál měď z pravidla věží, `color.model.day.wall` teplá světlá omítka `#EBD6B0`,
`color.model.day.copper` sytější patina `#5FA083` (platí pro všechny modely: paláce Hradu, Národní
divadlo jsou také omítka). Snímky před a po z Karmelitské (−1217, −201), odkud je kopule vidět.

## H4 – druhá dávka (specs/models.md v4, 2026-11-28)

Plán 06 další pořadí neuvádí (H4: „ostatní hero památky“), dávka = nejviditelnější hero památky.
**Data:** listy IPR **6-1** (Obecní dům), **6-2** (Národní muzeum, Žižkovská věž) a **7-2** (Tančící
dům, Vyšehrad) vedle 7-1 (radnice, Rudolfinum, Petřín), `docs/citypack.md`. Rozhledna i vysílač
**jsou** ve 3D modelu budov (žádná jiná sada ani ruční popis): rozhledna jako plný osmiboký
komolý jehlan (mřížku zdroj nemá), věž jako tři tubusy s kabinami.

| Památka | Zdroj | Materiály | Trojúhelníky |
|---|---|---|---|
| `old_town_hall` | `_80697` (7-1) | domy omítka, taškové střechy; věž kámen, tmavá střecha a vížky (`parts`, `towers`) | 466 |
| `municipal_house` | `_80330` (6-1), **včetně Prašné brány** | omítka, tmavé střechy, měděné kopulky; brána kámen, břidlice, 4 vížky (`parts`) | 1 750 |
| `rudolfinum` | `_74123` (7-1) | světlý pískovec (omítka), tmavá střecha | 417 |
| `national_museum` | `_95801` (6-2) | světlé zdi, tmavé střechy a nárožní kopulky, měděná hlavní kopule a lucerna (`parts`) | 1 248 |
| `dancing_house` | `_100345` (7-2) | světlé zdi, kovová střecha (`slate`); jen architektura (R10) | 441 |
| `zizkov_tower` | `_95923` (6-2) | kovově šedé tubusy (role `glass`), tmavé střechy kabin | 836 |
| `petrin_tower` | `_82876` (7-1) | rezavě hnědá (role `roof` na stěnách), tmavý vrchol | 166 |
| `vysehrad` | `_121789` (7-2) | kámen, tmavá střecha, tmavé věže (`towers`) | 190 |

Celkem s pilotem **13 modelů, 17 230 trojúhelníků** (limit města 120 000), `models.pb`
**134,2 kB** po gzipu (limit 1,5 MB). Žádná nová výjimka z `max_tris` (výjimky dál jen Hrad 12 000
a Karlův most 6 000, zdůvodněné výše).

**Prašná brána a Obecní dům** jsou ve zdroji jedna budova `_80330` (brána je její `BuildingPart`
„vyznacna vez na strese“), výběr jde po budovách. Model nese id `municipal_house`; `powder_tower`
vlastní model nemá, je jeho součástí. Bod `powder_tower` v `landmarks.yaml` ležel 19 m západně
od brány a `buildings` mu přiřadil sousední blok v Celetné (72 × 55 m), který pak stál jako 65m
zelená věž; bod je teď na bráně (50,08724, 14,42776 podle IPR, souhlasí s částmi Overture brány).

**Nové v pipeline (v4, formát beze změny):** `models.yaml` `parts` přepíše role jedné části budovy
podle bodu (části IPR nemají `gml:id`; stěny vede IPR často pod celou budovou, proto i plochy jiných
skupin v obálce části); podhledy `GroundSurface` výš než `ground_float_m` (20 m) nad nejnižší zemí
nejsou pata – Žižkovská věž dřív stála 58 m pod terénem.

**Co ve zdroji chybí:** orloj (fasádní detail, LOD2 ho nemá), mřížka rozhledny, sochy a zábradlí
Rudolfina; Tančící dům je v Overture jen 6 × 5 m úlomek, model ho poprvé ukazuje celý.
Zbývající hero památky s budovou přidala třetí dávka (H4c níže); plochy Staroměstského
a Václavského náměstí model nepotřebují.

**Poloha** (posun střešního plánu proti půdorysům Overture s největším překryvem, rastr 0,5 m):
Rudolfinum 0,5 m, Vyšehrad 0,5 m, Národní muzeum 1,1 m, radnice 2,2 m, Žižkov 0,7 m, Obecní dům
0,5 m (Overture ho pokrývá jen z 22 %), rozhledna 4,2 m (malý půdorys, kraj rastru), Tančící dům
bez srovnání (Overture ho nemá; bod památky 11 m od těžiště, budova je správná: roh Rašínova
nábřeží a Resslovy, 24 × 33 m).

**Nasazení a čas snímku** (PR #334, balíček `8ddc88702eee`, nasazený web, headless Chromium se
SwiftShaderem, tedy CPU – jen poměr; dvě kola model zapnutý / vypnutý `tuning.models.enabled`,
po 9 s):

| Místo | model zapnutý p50 / p90 | vypnutý p50 / p90 | trojúhelníky scény |
|---|---|---|---|
| Celetná u Prašné brány (Obecní dům s bránou, radnice, Týn) | 72,1 / 84,9 a 76,7 / 87,3 ms | 70,7 / 76,4 a 72,4 / 99,2 ms | +1,4–2,7 tis., +1–2 draw cally |
| Staroměstské náměstí (radnice, Týn, Rudolfinum) | 100 / 100 ms (strop) | 100 / 100 ms (strop) | v šumu provozu (208–235 tis.) |

U Celetné p50 +2–6 %, p90 kolísá víc mezi koly vypnutého modelu než mezi stavy; na Staroměstském
náměstí drží SwiftShader snímek na stropu 100 ms v obou stavech. Na telefonech měří Ol1n
(`plans/verify.yaml` M7-H4).

## H4c – třetí dávka (specs/models.md v4, 2026-11-28)

Poslední hero památky s budovou. **Data:** listy, které už balíček čte (6-1 nádraží a Vítkov, 7-1
synagoga a Klementinum), formát ani spec beze změny, jen `models.yaml` a dva body v `landmarks.yaml`.

| Památka | Zdroj | Materiály | Trojúhelníky |
|---|---|---|---|
| `main_station` | `_88777` (6-1): historická Fantova budova – kupolová hala, dvě věže, křídla, koncové pavilony | světlá omítka, tmavé střechy, kupole a věže (`roles`, `towers` slate) | 906 |
| `old_new_synagogue` | `_75255` (7-1): samostatná síň se strmou sedlovou střechou a nízkými přístavky | tmavý kámen (`stone`), tmavá tašková střecha (`roof`) | 41 |
| `klementinum` | `_80023`, `_80104` (s Astronomickou věží), `_81330` (sv. Salvátor), `_81335` (sv. Kliment), `_81581` (Vlašská kaple) | omítka, taškové střechy, měděné střechy věží (pravidlo věží) | 1 748 |
| `vitkov` | `_82507` památník, `_82623` terasa jezdecké sochy před ním | světlý kámen: barva `wall` na zdech i plochých střechách (`roles`) | 337 |

Celkem **17 modelů, 20 262 trojúhelníků** (limit města 120 000), `models.pb` **162,7 kB** po
gzipu (limit 1,5 MB), Klementinum 231 polygonů střešního plánu (limit 400). Žádná nová výjimka
z `max_tris`.

**Co výběr nebere:** u nádraží nástupištní haly (`_88812`, `_89138`, ~1 300 ploch) a plochou
markýzu podél křídla (`_89197`, `exclude`); u synagogy dům v Pařížské (`_74917`, `exclude`),
Židovskou radnici a Vysokou synagogu; u Klementina domy přes Karlovu a dvě drobné stavby na
nádvoří pod 8 m; u Vítkova dva sloupky před terasou a nízký objekt severně. Socha Žižky ve zdroji
není (jen terasa s podstavcem).

**Body památek.** `buildings` přiřazuje památce nejbližší budovu Overture do 40 m a `replaces` ji
pak vždy skryje. Bod synagogy ležel v Pařížské (33 m od síně) a vybral sousední dům, bod Vítkova
20 m severně od památníku; oba jsou teď na budově (synagoga 50,09007 / 14,41859, Vítkov
50,08850 / 14,44994 podle IPR).

**Poloha** (posun střešního plánu proti vlastním půdorysům Overture, rastr 0,5 m, `lmpb/fit.py`
jen s budovami Overture krytými modelem z poloviny): Staronová synagoga 0 m (IoU 0,93),
Klementinum 0 m (IoU 0,78), Vítkov 0,7 m (Overture pokrývá jen půlku), Hlavní nádraží 2,1 m
(IoU 0,83 → 0,90).

**Snímky** před / po z nasazeného webu (šikmý pohled, auto stojí): nádraží z Vrchlického sadů
(790, −660), synagoga z Pařížské (−200, 370), Klementinum z Křižovnické u Mánesova mostu
(−425, 150), Vítkov z Husitské (2050, 10). Balíček `pack-prague-8a8b3c940ff0` (3,6 MB tar.gz).

## H5 – Tokio, první dávka z PLATEAU (specs/models.md v5, 2026-11-28)

**Zdroj a licence.** MLIT Project PLATEAU, 3D model měst Tokio 23 obvodů, data FY2025 (spec 5.0),
CityGML 2.0 + i-UR, soubory budov po 3. stupni sítě (1 km), stažené jen čtyři potřebné meshe
(110 + 60 + 143 + 166 MB) přes katalog `api.plateauview.mlit.go.jp/datacatalog/citygml/m:<mesh>`
do `run/citypack/tokyo/raw/models/` (`docs/citypack.md`). Licence **PDL 1.0** (podmínky webu
PLATEAU kap. 3), výslovně kompatibilní s **CC BY 4.0** (PDL §1.7.3); práva drží obvody. Atribuce
„出典：国土交通省 PLATEAUウェブサイト（https://www.mlit.go.jp/plateau/open-data/）“ a u upravených dat
„…を加工して作成“; v `NOTICE`, `docs/citypack.md`, v manifestu anglicky (hra nemá písmo CJK).
**Lze.**

**Souřadnice (v5).** EPSG:6697: JGD2011 **šířka, délka** a výška T.P. JGD2011 ≈ WGS84 (centimetry),
vrcholy se promítají rovnou projekcí balíčku jako Overture, bez PROJ (pražskou chybu 117 m tím nelze
zopakovat). Výška T.P. se bere jen relativně (pata = medián terén − země zdroje).
**Poloha** proti vlastním půdorysům Overture (rastr 0,5 m, `lmpb/fit_own.py`): Kaminarimon 0 m
(IoU 0,91), nádraží 0 m (IoU 0,88), Tokijská věž 0,7 m (Overture kreslí širší půdorys, IoU 0,50),
Skytree 3 m (Overture kryje jen čtvrtinu komplexu, IoU 0,23).

**Pipeline (v5, formát beze změny).** Čtečka bere jen LOD2 (PLATEAU má u každé budovy LOD0–2,
u několika i LOD3/4; IPR dál vše, má jen LOD3), `OuterCeilingSurface` (podhledy bran) jako střecha,
památka bez budovy (Kaminarimon je náměstí) vybírá jen přes `include`, `models.yaml` `max_offset_m`
(nejvýš `near_m`) pro areál podél osy.

| Památka | Zdroj PLATEAU | Materiály (Tokio, `color.city.tokyo.model*`) | Trojúhelníky |
|---|---|---|---|
| `tokyo_tower` | `bldg_7aff4a51…` (Minato 53393599) | celá v mezinárodní oranžové (`gold`) | 426 |
| `skytree` | `bldg_58ab8c46…` (Sumida 53394654) | bílá ocel (`glass`), tmavé střechy | 2 043 |
| `kaminarimon` | brána `bldg_aeed40a6…`, Hōzōmon `bldg_8760bd58…`, hlavní síň `bldg_89e579d5…`, pagoda `bldg_b9141e64…` (Taitō 53394653) | rumělkové zdi (`copper`), tmavé taškové střechy (`slate`) | 274 |
| `tokyo_station` | `bldg_6af58cef…` (Chiyoda 53394611): budova Marunouchi | cihla (`wall`), tmavé břidlicové střechy a kopule | 784 |

Celkem **4 modely, 3 527 trojúhelníků** (limit města 120 000), `models.pb` **29,1 kB** po gzipu
(limit 1,5 MB), žádná výjimka z `max_tris`. Balíček `pack-tokyo-e9d119a89a37` (8,1 MB tar.gz);
proti předchozímu `db6c28d4d458` se liší jen `models.pb` a manifest.

**Jak jsou modelované.** *Tokijská věž:* žádná příhradová konstrukce – čtyři nohy na zemi (33
ploch `GroundSurface`), nad nimi **plný uzavřený zužující se plášť** (ve 25–50 m 72 m široký,
v 75–150 m 38 m, horní plošina 15 m, anténa) s oběma vyhlídkovými plošinami; budova Foot Town
pod věží je součástí téže budovy PLATEAU. Pruhy oranžová/bílá nejdou (role na trojúhelník, ne
pruh), celá věž je oranžová. *Skytree:* PLATEAU vede věž s podnožím (nákupní křídla a East Tower,
397 × 136 m) jako **jednu budovu**; jsou stavebně spojené, model je nechává (bílá ocel, sklo).
*Sensō-ji:* LOD2 je hrubé – hlavní síň krabice s valbou (34 trojúhelníků), pagoda zužující se hranol
s jehlanovou střechou bez pater a špice (52 m), Hōzōmon a brána s podhledy. Model nese id
`kaminarimon` („Kaminarimon (Sensō-ji)“), brána je nejblíž bodu a jde první; nákupní ulice
Nakamise mezi nimi zůstává z Overture. *Nádraží:* jen budova Marunouchi (cihlová, 314 m),
nástupiště a strana Yaesu jsou jiné budovy PLATEAU; nástupištní střecha v půdorysu Overture
(`bldg_2b101e06…`) je v `exclude`. Kopule jsou v LOD2 osmiboké bubny s jehlanovou střechou.

**Co nejde.** *Národní sněmovna (`national_diet`):* budova v PLATEAU **není** (mesh 53394519 má
v okruhu 270 m od bodu jen strážní budky; vládní objekt vynechaný), soubor stažený, nepoužitý.
*Tokijská metropolitní vláda (Shinjuku), svatyně Meiji (Shibuya), Rainbow Bridge:* leží **mimo
oblast balíčku** (lon 139,725–139,815, lat 35,65–35,722), nejsou v `landmarks.yaml` a nové body
by neměly terén ani chunky; Rainbow Bridge je navíc silniční most (graf, vrstvy), model by byl jen
obraz nad vozovkou. Nové body památek nepřibyly.

**R10.** LOD2 nemá textury ani nápisy; barvy jsou jen role.

**Snímky** (šikmý pohled, auto stojí, `scratchpad/shots/tkshoot.sh`, `tkpair.sh`): kamera hry vysoké
věže nepobere, proto jednotně před i po `camera.chase` výška 10–60 m, vzdálenost 40–90 m, FOV
55–60°; Tokijská věž ze Sakurada-dōri (−2160, −2490; kamera 25 m), Skytree z Asakusa-dōri
(3692, 3061), Kaminarimon z Namiki-dōri (2625, 3255), nádraží z Gyōkō-dōri (−319, 58). Kaminarimon
a nádraží: „před“ z webu před vydáním, „po“ z nasazeného webu. Tokijská věž a Skytree: snímky před
vydáním měly jiný směr kamery (auto se po teleportu natáčí), proto pár z jedné stránky nasazeného
webu s modelem a pak s `tuning.models.enabled = false` – to je stav před vydáním (balíček se liší
jen `models.pb`). Před: červená krabice Overture (věž), lomená tyčová značka (Skytree), šedý blok
(brána), šedé bloky (nádraží); po: modely na místě, sousední domy beze změny.

**Nasazení a čas snímku** (PR #339, balíček `e9d119a89a37`, nasazený web, headless Chromium se
SwiftShaderem, tedy CPU – jen poměr; výchozí kamera hry, dvě kola model zapnutý / vypnutý, po 9 s):

| Místo | model zapnutý p50 / p90 | vypnutý p50 / p90 | trojúhelníky scény |
|---|---|---|---|
| Asakusa-dōri ke Skytree (3692, 3061) | 64,1 / 75,3 a 85,7 / 100 ms | 100 / 100 (17 snímků, zásek) a 59,7 / 70,0 ms | +2,6 tis., +1 draw call |
| Gyōkō-dōri k nádraží (−319, 58) | 64,6 / 76,6 a 73,3 / 92,6 ms | 66,5 / 73,9 a 67,0 / 76,0 ms | +1,5 tis., ±1 draw call |

U nádraží p50 v šumu (−3 až +9 %), u Skytree mezi koly kolísá víc než mezi stavy (SwiftShader drží
strop 100 ms). Na telefonech měří Ol1n (`plans/verify.yaml` M7-H5).

## H5 – New York, první dávka z NYC OTI 3-D Building Model (specs/models.md v6, 2026-11-28)

**Zdroj a licence.** NYC Office of Technology and Innovation (OTI, dřív DoITT), „3-D Building
Model“, NYC Open Data `tnru-abg2`, zveřejněno 2016-04-18, letecké snímkování 2014. CityGML **1.0**
LOD2 (Ground/Wall/RoofSurface), 20 dodacích oblastí v jednom zipu (916 MB); stažená jen oblast
**DA12** (44 MB komprimovaně, 614 MB XML) přes HTTP range podle centrálního adresáře zipu
(`docs/citypack.md`). Licence: NYC Administrative Code **§ 23-502(d)** – data „without any
registration requirement, license requirement or restrictions on their use“, město smí žádat
uvedení **zdroje, verze a úprav** (proto řádek v manifestu a `NOTICE`); FAQ NYC Open Data „There
are no restrictions on the use of Open Data“; dataset sám licenci neuvádí, dodatečné podmínky OTI
nejsou. Redistribuce ve hře (i komerční) **lze**. Ostatní kandidáti: verze TUM (LOD1/LOD2
převod téhož) nepřináší nic navíc a práva zůstávají u města; OSM/Overture výšky už balíček má
(hranoly), Google 3D Tiles vyloučené.

**Souřadnice (v6).** NAD83 / New York Long Island **ftUS** (EPSG:2263), výšky NAVD88 v
**amerických stopách**. x, y převádí PROJ přes EPSG:4326 (jako IPR od v3, polynom 5 × 5 přes
obálku DA12 7 × 8 km, reziduum 1 mm); z × 1200/3937 (bez toho by ESB měl ~1 450 m). NAVD88 se bere
jen relativně (pata = medián terén − země zdroje). Posun jako v Praze (117 m) nevznikl.
**Poloha** proti vlastním půdorysům Overture (rastr 0,5 m, `lmpb/fit_own.py`): sv. Patrik 0 m
(IoU 0,97), ESB 0,5 m (IoU 0,94), 30 Rockefeller Plaza 1,1 m (IoU 0,94), Chrysler 1,4 m (IoU 0,90),
One WTC 3 m (IoU 0,94, Overture kreslí věž o 3 m západněji), Flatiron 4,5 m (Overture má jen horní
část 465 m², model celý klín 1 018 m²; srovnání nespolehlivé), Grand Central model leží celý uvnitř
půdorysu Overture (pokrytí 1,00, IoU 0,66): Overture počítá k budově i viadukt Park Avenue kolem ní.

**Pipeline (v6, formát beze změny).** Zdroj `nyc_3d` (EPSG:2263, LOD2, z ve stopách → m).
`models.yaml` `drop` (prstence lon, lat): polygon zdroje s průměrem vrcholů uvnitř vypadne –
budova NYC je jeden objekt na BIN bez částí, `exclude` nestačí. Použito u One WTC: pod týmž BIN je
10m objekt 35 × 58 m východně od věže (staveniště 2014, dnes náměstí u Perelmanova centra), 15
ploch pryč, stěna věže zůstává.

| Památka | Zdroj (BIN) | Materiály (`color.city.nyc.model*`) | Trojúhelníky |
|---|---|---|---|
| `empire_state` | 1015862: věž se setbacky, stožár, anténa (444 m nad nejnižší zemí), pětipatrová základna | indianský vápenec (`wall`), tmavé střechy | 1 748 |
| `chrysler` | 1036156: bílý cihlový dřík, stupňovitá koruna se špicí | `wall`; nerezová koruna a všechny střechy `glass` (stříbrná) | 1 602 |
| `grand_central` | 1035381: budova terminálu (průčelí do 42. ulice, střecha haly, křídla) | vápenec a žula (`wall`), tmavé střechy | 1 054 |
| `rockefeller` | 1076262: 30 Rockefeller Plaza, deska se setbacky a nízká křídla k 6th Avenue | vápenec, tmavé střechy | 798 |
| `st_patricks` | 1081150: katedrála se dvěma věžemi a Lady Chapel | bílý mramor (`stone`: lomená okna, opěráky), břidlice | 629 |
| `flatiron` | 1016278: 175 Fifth Avenue, trojúhelníkový blok | krémová glazovaná terakota (`gold`), tmavé střechy | 1 078 |
| `one_wtc` | 1088469: věž se čtvercovou základnou a špicí (bez objektu ze staveniště) | sklo (`glass`), tmavé střechy | 1 661 |

Celkem **7 modelů, 8 570 trojúhelníků** (limit města 120 000), `models.pb` **61,8 kB** po gzipu
(limit 1,5 MB), žádná výjimka z `max_tris`. Věže jsou jedna budova zdroje a splňují pravidlo
štíhlosti (měď), proto `towers` s rolí střechy. Validate: pata bez zahrabání a visení, `replaces`
7–42 budov (Chrysler 42 = jeho vlastní části Overture). R10: LOD2 nemá textury ani nápisy.

**Co nejde.** *Brooklyn Bridge:* v datech není (budovy, ne mosty; v DA19 u brooklynského pilíře jen
dva nízké objekty), v balíčku je náměstí s výškou mostovky – model nevzniká. *Socha Svobody:*
v datech je (DA19, BIN 1000002: podstavec s hvězdicí Fort Wood), ale leží mimo oblast balíčku
a není v `landmarks.yaml` (Liberty Island, lon −74,045, hranice oblasti −74,0225). *Viadukt Park
Avenue* kolem Grand Central není budova; po skrytí půdorysu Overture je tam volno.

**Balíček.** `pack-nyc-4db656f34300` (5,0 MB tar.gz). Proti předchozímu `a1d309f83523` (2026-11-23)
přestavěný současnou pipeline: kromě `models.pb` a manifestu se liší chunky (budov 28 605 místo
30 897, plocha půdorysů stejná +0,07 %, tj. sloučené sousední kusy; zóny, břeh, popisky beze
změny). Krok `buildings` na NYC padal (GEOS TopologyException v FL0: uzávěr minus sjednocení mimo
mřížku 1 cm); sjednocení se teď také zaokrouhlí na 1 cm (`buildings.go`). Na Tokiu je oprava
neutrální (79 507 hmot místo 79 504, uzavřené mezery 20 773 místo 20 763).

**Snímky** před / po (šikmý pohled, auto stojí, `scratchpad/shots/nyshoot.sh`): kamera hry vysoké
věže nepobere a v kaňonech ulic vidí jen zdi, proto jednotně před i po `camera.chase` výška
100–160 m, vzdálenost 140–200 m, FOV 40–50° a `camera.headingFollowRate` 0 (směr kamery = směr
pruhu po teleportu, stejný před i po). „Před“ z nasazeného webu před vydáním (balíček
`a1d309f83523`), „po“ z nasazeného webu s `4db656f34300`: ESB z 5th Avenue u 31. ulice (−51, −1166),
Chrysler ze 42. ulice od 2nd Avenue (900, −700), Grand Central z 42. ulice u Park Avenue (655, −689),
30 Rockefeller Plaza z 6th Avenue (433, 45), sv. Patrik z 5th Avenue u 49. ulice (700, −60),
Flatiron z 5th Avenue u 20. ulice (−430, −1990), One WTC z West Street (−2380, −5159). U sv. Patrika
je v tomto záběru katedrála jen na okraji, proto navíc dvojice z jedné stránky nasazeného webu
(model zapnutý, pak `tuning.models.enabled = false`; kamera 120 / 150 m, FOV 50°). Před: zlaté
krabice Overture (barva památky); po: modely na místě, sousední domy beze změny. Grand Central
z této pozice zakrývá One Vanderbilt (vlastní zlatá památka Overture).

**Nasazení a čas snímku** (PR #341, balíček `4db656f34300`, nasazený web, headless Chromium se
SwiftShaderem, tedy CPU – jen poměr; výchozí kamera hry, dvě kola model zapnutý / vypnutý, po 8 s):

| Místo | model zapnutý p50 / p90 | vypnutý p50 / p90 | trojúhelníky scény |
|---|---|---|---|
| 5th Avenue u 31. ulice k ESB (−51, −1166) | 71,4 / 90,3 a 76,2 / 93,0 ms | 89,1 / 100 a 84,1 / 100 ms | +0,5 tis., +2 draw cally |
| 42. ulice u Lexington (Chrysler, Grand Central; 813, −793) | 100 / 100 ms (strop) | 100 / 100 ms (strop) | +0,9 tis., +2 draw cally |

U ESB zapnutý model v šumu (vypnutý vyšel hůř, SwiftShader kolísá víc mezi koly než mezi stavy),
na 42. ulici drží SwiftShader snímek na stropu 100 ms v obou stavech. Na telefonech měří Ol1n
(`plans/verify.yaml` M7-H5).
## H6 – Moskva, ruční modely (specs/models.md v7, 2026-11-28)

**Zdroj a licence.** Otevřený úřední 3D model Moskvy **není**: data.mos.ru 3D modely budov nevydává,
městský digitální dvojník a modely AGR (portál pro stavebníky) otevřená data nejsou. Otevřený 3D
zdroj jsou jen části budov OSM (`building:part`, `roof:shape` včetně `onion`, `min_height`,
`roof:colour`) ve vrstvě Overture `building_part`, ODbL 1.0: kolem Rudého náměstí 687 částí. Kvalita
kolísá (Vasil Blažený = 231 částí, kupole poskládané z 0,5m disků; GUM a muzeum hrubé bloky),
proto podle plánu (H6, K7) ruční popis, šest památek. ODbL: balíček už je odvozená databáze pod
ODbL; ruční modely berou z OSM půdorysy (`from`), polohy a výšky a jsou její součástí (atribuce
„© OpenStreetMap contributors“ v manifestu, `NOTICE`). V gitu jen id Overture a změřená čísla.

**Ruční modely (v7, formát beze změny).** `models.yaml` `source: manual`: části (každá stojí na
terénu sama) z tvarů `prism` (i komolý, s dvory `holes`), `pyramid` (stan, jehlan, špice),
`lathe` (cibule, kupole, přilba; `stripes` = role se střídají po stranách), `gable`, `hip`
(`across` = štít portiku). Půdorys `from` (prstenec Overture), `sides` + `r`, `size` + `rot` nebo
`ring`; výška `z` … `z + h`. Pipeline z nich udělá polygony Ground/Wall/Roof a dál jako CityGML
(svaření, triangulace, pata, střešní plán, `replaces`, validate). Oprava střešního plánu: slučují se
jen polygony, jejichž společná hrana má opačný směr (štít pasáže GUM nad fasádou dřív rozbil
prstenec a polovinu střechy ztratil).

| Památka | Tvary (výšky podle OSM a veřejných údajů) | Barvy (`color.city.moscow.model*`) | Trojúhelníky |
|---|---|---|---|
| `st_basils` | galerie z půdorysu OSM 9 m, centrální osmiboký chrám 29,7 m s kokošníkovým patrem, stanem do 54,6 m a zlatou cibulkou (61 m), 4 velké a 4 malé sloupové chrámy s cibulemi, zvonice se zeleným stanem, kaple sv. Vasila | cihla, bílé kokošníky; kupole pruhované zeleno-zlatá, červeno-zelená, bílo-červená, zeleno-bílá, zlato-červená …; zlaté špice | 2 077 |
| `spasskaya_tower` | Spasská věž (základ z OSM 28,5 m, tři osmiboká patra, zelený stan do 67 m, špice 71 m, bílé fiály), Carská, Nabatnaja, Konstantino-Jeleninská (s předbraním), Senátní, Nikolská věž; pět úseků zdi 12 m mezi nimi (11 částí) | cihla, bílé kamenné patro a fiály, zelené stany | 627 |
| `upper_trading_rows` | blok GUM z půdorysu OSM 16 m, 19m bloky do ulic, pět sedlových střech pasáží, centrální kupole, vstupní blok s valbou a dvěma věžemi, nárožní věže | krémová omítka (`glass`), tmavé střechy | 837 |
| `historical_museum` | cihlový blok s dvory (12 m), křídla 20–30 m se sedlovými a valbovými střechami, dvě přední věže 57 m, boční a zadní věže se stany | cihla, tmavé střechy | 826 |
| `bolshoi` | sál pod sedlovou střechou (37 m), křídla, jevištní blok, osm bílých sloupů portiku se štítem (`across`), litinové stříšky bočních vchodů | krémová omítka, bílé sloupy, tmavé střechy | 345 |
| `christ_saviour` | stylobat 10 m (a terasy komplexu 5 m), křížový korpus do 46 m, střední blok 55 m, buben 82 m, zlatá přilbová kupole s lucernou do 106 m, čtyři zvonice se zlatými kupolemi, pavilony schodišť na stylobatu | bílý mramor (`stone`), zlato | 1 716 |

Celkem **6 modelů, 6 428 trojúhelníků** (limit města 120 000), `models.pb` **52,6 kB** po gzipu,
žádná výjimka z `max_tris`. Velký kremelský palác není v `landmarks.yaml` a MSU (Vorobjovy hory,
lon 37,530) leží mimo oblast balíčku (37,56–37,664); body se nepřidávaly. Kremelské věže
Beklemiševská a Nárožní Arsenalská zůstávají hranoly Overture (330 a 420 m od Spasské).

**Poloha a výběr.** Proti vlastním půdorysům Overture (`lmpb/fit_own.py`, rastr 0,5 m) posun
**0 m** u všech (IoU 0,76–0,98; Spasská 0,76 = zdi a věže jsou užší než pásy Overture, muzeum 0,81 =
model kryje i dvorní křídla). `replaces`: každá skrytá budova je modelem pokrytá aspoň z 60 %;
budovy památky (`Building.landmark`) kontrolované zvlášť – žádná nezůstala nepokrytá (doplněné
19m bloky GUM, dvory muzea, stříšky divadla, terasy a pavilony chrámu Krista Spasitele,
předbraní Spasské). Sousední domy se neskrývají. Validate: žádná pata nevisí ani není zahrabaná
nad toleranci.

**Snímky** (šikmý pohled, auto stojí, `scratchpad/shots/msshoot.sh`, `msall.sh`; jednotně před i po
kamera výška 45 m, vzdálenost 70 m, FOV 50°, `flow.rescue` vypnutý, aby auto po teleportu
nepřeskočilo na silnici): „před“ z nasazeného webu (balíček `5e385ba662e4`), „po“ z produkčního
buildu webu s vydaným balíčkem `2447e29ddc84` (stejný kód jako main + tokeny tohoto PR). Vasil
Blažený z Vasiljevského svahu (224, −251), Spasská z Rudého náměstí (138, −82), GUM z Iljinky
(198, 39), muzeum z Mochovaje (−373, 312), divadlo z Divadelního průjezdu (−120, 527), chrám Krista
Spasitele z Volchonky (−1095, −1000). Před: červené hranoly a stohy částí OSM; po: modely na místě,
sousední domy beze změny.

**Čas snímku** (headless Chromium se SwiftShaderem, tedy CPU – jen poměr; výchozí kamera hry, dvě
kola model zapnutý / vypnutý, po 8 s):

| Místo | zapnuto p50 / p90 | vypnuto p50 / p90 | trojúhelníky scény |
|---|---|---|---|
| Vasiljevský svah (224, −251): Vasil Blažený, Spasská, GUM | 89,3 / 94,0 a 93,4 / 98,1 ms | 88,2 / 94,2 a 89,1 / 98,7 ms | +2,1 tis., +1–2 draw cally |
| Volchonka (−1095, −1000): chrám Krista Spasitele | 48,1 / 53,8 a 49,3 / 54,5 ms | 48,6 / 52,8 a 49,9 / 54,8 ms | +0,3 tis., −4 draw cally |

Na Rudém náměstí +1 až +5 % p50 (v rozpočtu +10 %), u chrámu v šumu. Na telefonech měří Ol1n
(`plans/verify.yaml` M7-H6).

**Balíček.** `pack-moscow-2447e29ddc84` (3,9 MB tar.gz). Proti `5e385ba662e4` přestavěný
současnou pipeline: kromě `models.pb` a manifestu se liší i chunky (úprava `buildings` z H5,
zaokrouhlení sjednocení na 1 cm).

## Limit modelů naráz (`models.max_full` 3 → 8, specs/models.md v8)

Na Rudém náměstí jsou do `near_m` (600 m) čtyři až pět modelů (GUM, kremelská fronta, Historické
muzeum, Vasil Blažený, u muzea i Velké divadlo); se třemi zůstal Vasil Blažený při jízdě od muzea
krabicí, protože vyhrály GUM, Kreml a muzeum za kamerou. Na Staroměstském náměstí (0, 0) je jich
sedm (radnice, Týn, Klementinum, Staronová synagoga, Obecní dům, Rudolfinum, Karlův most s věží),
nejvíc v Praze osm, v New Yorku pět, v Moskvě pět (mřížka po 20 m, `near_m + hysteresis_m`).
Limit 8 tedy kreslí všechny blízké modely ve všech městech; trojúhelníky drží `max_tris` na model
(blízko je nejvýš 14 tis.). Rozpočet trojúhelníků místo počtu by měnil pravidlo bez potřeby.

**Čas snímku** (nasazený web, headless Chromium se SwiftShaderem, tedy CPU – jen poměr; výchozí
kamera hry, auto stojí, limit přepnutý za běhu `tuning.models.maxFull`, dvě kola vypnuto / 3 / 6 / 8
po 12 s; trojúhelníky a draw cally průměr za běh):

| Místo | vypnuto p50 / p90 | 3 | 6 | 8 | trojúhelníky / draw cally (vyp. → 3 → 8) |
|---|---|---|---|---|---|
| Rudé náměstí (−90, 90) k Vasilu Blaženému, 430 × 860, dva běhy | 65,0 / 72,6 a 68,1 / 78,6 ms | 66,2 / 80,7 a 70,5 / 87,1 | 65,1 / 74,5 a 68,4 / 76,1 | 66,4 / 80,8 a 69,3 / 80,7 | 118,2 → 120,4 → 121,2 tis. / 74 → 71 → 73; modelů 0 → 3 → 5 |
| Staroměstské náměstí (−20, −60) k Týnu, 258 × 516 | 86,7 / 93,2 ms | 87,5 / 95,2 | 89,4 / 97,3 | 88,4 / 96,7 | 198,7 → 200,6 → 203,8 tis. / 77 → 84 → 84; modelů 0 → 3 → 7 |
| U Karlova mostu (−560, −80), nejvíc modelů v Praze, 258 × 516 | 63,3 / 100 ms | 63,1 / 71,8 | 63,4 / 72,8 | 64,2 / 72,7 | 171,1 → 172,6 → 172,9 tis. / 72; modelů 0 → 3 → 6 |

Limit 8 proti vypnutým modelům: p50 +0,3 a +1,8 % (Rudé), +2,0 % (Staroměstské), +1,4 % (most);
p90 kolísá mezi běhy víc než mezi limity (Rudé 8: +11 a +3 %, limit 3: +11 a +11 %). Proti limitu 3 je 8 v
šumu (p50 ±1 %). Staroměstské v 430 × 860 drží SwiftShader u stropu 100 ms (p50 95 / 95 / 99 / 100),
proto menší okno. p99 je saturované (SwiftShader drží snímek u stropu 100 ms) – rozpočet p99 +10 %
ověří Ol1n na telefonech (`plans/verify.yaml` M7-H6, `?debug` na Rudém a Staroměstském náměstí).

## H7 – plný model ve F (specs/models.md v9, 2026-12-04)

F kreslí modely v pohledech za autem a z kokpitu přes Flutter GPU (T4) stejně jako W: části z
`models.pb` dekóduje čistá část `world_engine` (`modelTriangles`, port W `modelTris`), tři sítě
(okenní stěny s fasádou budov, kámen s lomenými okny, střechy se spárami) s hloubkou a
zprůhledněním jako budovy, barvy rolí s přepisy měst, noc. Výběr `max_full` 8 s hysterezí; budovy
z `replaces` mají ve 3D vlastní síť a stojí, jen když model kreslený není. Shoda s W: počty
trojúhelníků po sítích a součet výšek vrcholů u 12 památek v 5 městech
(`packages/world_engine/test/models3d_test.dart`).

Čas snímku (macOS profile, M-series, okno 800 × 600, auto stojí, modely zapnuté / vypnuté
přepínáním `max_full` 8 ↔ 0, mediány oken po 240 snímcích, ms):

| místo | pohled | modelů | celkem p50 | celkem p99 | trojúhelníky |
|---|---|---|---|---|---|
| Praha, Křižovnické nám. (Hrad, Karlův most, Klementinum …) | za autem | 6 / 0 | 2,24 / 2,13 | 4,81 / 4,22 | 53,0k / 46,4k |
| Praha | kokpit | 6 / 0 | 1,70 / 1,72 | 2,31 / 4,13 | 47,5k / 40,7k |
| Moskva, Rudé nám. | za autem | 3 / 0 | 2,04 / 1,98 | 2,70 / 2,56 | 59,3k / 59,1k |
| Moskva | kokpit | 3 / 0 | 1,83 / 1,86 | 2,92 / 2,57 | 52,6k / 52,3k |
| Istanbul, Sultanahmet | za autem | 2 / 0 | 2,18 / 2,15 | 3,13 / 2,77 | 38,2k / 34,2k |
| Istanbul | kokpit | 2 / 0 | 2,21 / 2,19 | 5,93 / 3,61 | 37,6k / 33,6k |

Rozpočet 120 Hz (8,3 ms) drží; LOD ani nižší `max_full` ve F nejsou potřeba. Telefony ověří Ol1n
(`plans/verify.yaml` M7-H7).

## H8 – další památky po bráně K1 (2026-12-09)

Ol1n schválil K1 („Ano, další památky“). Plán 06 další pořadí neuvádí, dávka = nejznámější hero
památky bez modelu ve městech, kde chybí nejvíc (New York, Tokio, Istanbul, Hongkong, Rio). Formát,
pipeline ani spec se nemění (specs/models.md v10, `models_version` 3): jen `models.yaml`, nové
soubory zdroje v `raw/models/` (Tokio) a vydané balíčky. Barvy jen existující role a přepisy měst.

### New York (NYC OTI 3-D Building Model, oblast DA12)

Stejný soubor DA12 jako H5, výběr po BIN (nejbližší budova zdroje k bodu památky, výška ze zdroje):

| Památka | Zdroj (BIN) | Materiály | Trojúhelníky |
|---|---|---|---|
| `woolworth` | 1087167: 233 Broadway, novogotický dřík se setbacky a špičatou korunou | krémová terakota (`gold`), měděná pyramida koruny (`copper`), tmavé ploché střechy | 971 |
| `un_hq` | 1083875: budova sekretariátu OSN (158 m) | sklo (`glass`), tmavá střecha | 78 |
| `nypl` | 1034194: budova na 5th Avenue se světlíky a střechou čítárny | bílý mramor (`wall`), tmavé střechy | 521 |
| `trinity_church` | 1001028: novogotický kostel s věží 86 m | hnědý pískovec (barva `roof` na zdech, jako rezavá Petřínská rozhledna), břidlice | 625 |
| `city_hall` | 1079147: radnice s křídly a kopulkou | bílý mramor (`wall`), tmavé střechy | 536 |
| `one57` | 1088565: věž na 57. ulici (302 m) se zaoblenými stupni střechy | sklo | 133 |
| `one_bryant_park` | 1087268: fasetovaná věž na 6th Avenue se špicí (369 m) | sklo | 417 |

Celkem **14 modelů, 11 851 trojúhelníků** (limit města 120 000), `models.pb` **89,1 kB** po gzipu.
Balíček `pack-nyc-debf16aabd39`. **Co nejde z dat:** One Vanderbilt (2020; ve snímkování 2014 stará
budova), 432 Park Avenue (ve zdroji rozestavěná 262 m), Central Park Tower (výkop). Zdroj je per
město jeden (`source: nyc_3d`), ruční model by potřeboval smíšený zdroj (změna pipeline a spec v11) –
zůstává na další kolo.

### Istanbul (ruční modely, jako H6)

| Památka | Tvary | Trojúhelníky |
|---|---|---|
| `suleymaniye` | nádvoří = půdorys Overture 10 m; modlitebna 58 × 56 m (qibla na jihovýchodní hraně) 24 m, buben a kupole 26,5 m do 53 m, dvě poloviční kupole na ose a čtyři nárožní; čtyři minarety v bodech částí OSM: dva u modlitebny 76 m, dva v rozích nádvoří 56 m | 786 |
| `ortakoy_mosque` | pavilon sultána = půdorys Overture 10 m; čtvercová modlitebna 21 m, buben a kupole 12,25 m do 25 m, dva štíhlé minarety 36 m | 296 |
| `dolmabahce_palace` | Selamlık, obřadní sál a Harém na půdorysech Overture (20, 24 a 18 m, olověné střechy), kupole obřadního sálu do 36 m (tři části, každá na terénu) | 509 |

Celkem **8 modelů, 7 518 trojúhelníků**, `models.pb` **67,0 kB**. Balíček `pack-istanbul-5b9b7f217b55`.

### Tokio (PLATEAU, tři nové meshe)

Nové soubory `13103_53393589` (Zōjō-ji), `13102_53394601` (Kabuki-za, Ginza), `13106_53394662`
(muzeum), `docs/citypack.md`. Výběr po `gml:id` (nejbližší LOD2 budova k bodu památky):

| Památka | Zdroj | Materiály (Tokio) | Trojúhelníky |
|---|---|---|---|
| `zojoji` | hlavní síň s přistavěnými síněmi `bldg_e1565e4f…` a brána Sangedatsumon `bldg_9cd7634f…` (200 m východně, `select.area` kolem brány, `max_offset_m` 300) | síň bílá (`glass` = bílá Skytree), brána rumělková (`copper`), tmavé taškové střechy | 773 |
| `kabukiza` | `bldg_9d98f2ab…`: divadlo a kancelářská věž za ním jsou v PLATEAU jedna budova (spojené) | bílé zdi, tmavé střechy | 563 |
| `ginza_clock` | `bldg_c91075d1…`: nárožní budova s hodinovou věží (39,7 m), bez nápisů (R10) | světlá žula (`glass`), tmavé střechy | 141 |
| `tokyo_national_museum` | `bldg_984b34d2…` (東京国立博物館): Honkan s valbovými střechami | světlé zdi, tmavé taškové střechy | 497 |

Celkem **8 modelů, 5 501 trojúhelníků**, `models.pb` **45,8 kB**. Balíček `pack-tokyo-636a57e7c794`.
**Co nejde z dat:** Tokyo Dome a Nippon Budōkan v PLATEAU mají jen LOD0/LOD1 (bez LOD2 ploch),
sněmovna v datech není (H5); zdroj je per město jeden, ruční model by potřeboval smíšený zdroj.

### Hongkong (ruční modely, jako M11)

| Památka | Tvary | Trojúhelníky |
|---|---|---|
| `space_museum` | vejčitá kupole planetária (`lathe` s vlastním profilem, 47 m, 25 m, bílé dlaždice `stone`) na půdorysu East Wing, nízké West Wing 10 m | 249 |
| `st_johns_cathedral` | novogotický kostel na půdorysu Overture 11 m, sedlová střecha lodi podél delší osy, čtvercová věž 22 m | 64 |
| `old_supreme_court` | žulový blok 12 m a části budov OSM: střední blok 19 m, valbová křídla 21 m, sedlový portik 16 m, kupole na bubnu do 33 m | 226 |
| `convention_centre` | New Wing: skleněné haly na půdorysu Overture 22 m pod zakřivenou hliníkovou střechou do 36 m (dva komolé hranoly nad týmž půdorysem; `lathe` nad nekonvexním prstencem se překládal) | 219 |

Celkem **10 modelů, 1 452 trojúhelníků**, `models.pb` **12,1 kB**. Balíček `pack-hongkong-9690285913e5`.

### Rio (ruční modely, jako M10)

| Památka | Tvary | Trojúhelníky |
|---|---|---|
| `museum_of_tomorrow` | bílá hala na molu Mauá na půdorysu Overture 10 m, nad ní střecha zužující se podél mola do 18 m (komolý jehlan nad týmž půdorysem); pohyblivé sluneční lamely vynechané | 50 |
| `national_library` | blok na půdorysu Overture 23,4 m, části OSM: vyšší střed 30,8 m, jehlanové nárožní pavilony, nízké valby křídel | 380 |
| `paco_imperial` | koloniální palác 11 m, bílé vápno, tašková valbová střecha (komolý jehlan) | 24 |
| `catete_palace` | třípatrový blok 17 m, nízká břidlicová valba do 20 m | 44 |

Celkem **10 modelů, 3 840 trojúhelníků** (všech 10 budovových hero památek Ria má model; socha a
Cukrová homole jsou siluety), `models.pb` **33,8 kB**. Balíček `pack-rio-6894479d34ad`.

### Ověření

`citypack validate` všech čtyř měst projde (rozpočty, pata, poloha, `replaces`). Varování
„bridge samples below the full clearance“ a v Hongkongu „bridge too low over road Robinson Road“
jsou starší (mosty, ne modely). Každý balíček je přestavěný celou současnou pipeline (`-force`),
terén v6 prošel bez chyby (hrany křížící samy sebe se dělí s příznaky).
**Past:** cache `fetch` nesleduje `area.geojson` (docs/citypack.md). První přestavba New Yorku vzala
surové vrstvy z 22. 11., ještě bez rozšíření k Tillary Street (balíček 1474376be4b8): graf bez
nájezdů Brooklyn Bridge a test W „no car drives through a red light“ padl. Přestavěno s `-refetch`
(`pack-nyc-debf16aabd39`, uzly 17 234, hrany 20 233), test projde; modely beze změny.

F: `packages/world_engine/test/models3d_test.dart` – počty trojúhelníků po sítích a součet výšek
shodné s W u 10 nových památek (Woolworth, Trinity, Zōjō-ji, Kabuki-za, Süleymaniye, Dolmabahçe,
Space Museum, Old Supreme Court, Museum of Tomorrow, Národní knihovna; staré hodnoty po přestavbě beze změny), render Süleymaniye,
233 Broadway, Zōjō-ji, Old Supreme Court a Národní knihovny.

**Čas snímku W** (vite dev, headless Chromium s Metal, 390 × 844 @2, auto 230 m od památky
čelem k ní, kamera za autem 70 m nad, 110 m za; p50 / p90 ze 120 snímků po 5 s):

| Město | Místa | p50 / p90 ms | modelů naráz |
|---|---|---|---|
| New York | 233 Broadway, Trinity, radnice, knihovna, OSN, One Bryant Park | 16,7 / 16,7–16,8 (60 fps) | 2–4 |
| New York | One57 (57. ulice u Central Parku) | 16,5 / 52 | 1 – stejně s vypnutými modely (17,6 / 54,7, `max_full` 0): místo, ne modely |
| Istanbul | Süleymaniye, Ortaköy, Dolmabahçe | 16,7 / 16,7–17,7 | 1–2 |
| Tokio | Zōjō-ji, Kabuki-za, Ginza, muzeum | 16,6–16,7 / 16,8–17,5 | 1–2 |
| Hongkong | Space Museum, sv. Jan, Old Supreme Court, výstaviště | 16,7–16,8 / 17,6–17,8 | 2–3 |
| Rio | Museum of Tomorrow, Národní knihovna, Paço Imperial, Catete | 16,7 / 16,8 | 1–4 |

Na telefonech měří Ol1n (`plans/verify.yaml` M7-H8 … M7-H12).

**Zbývá:** One Vanderbilt, 432 Park Avenue, Central Park Tower (NY) a Tokyo Dome, Budōkan (Tokio)
jen ručně – smíšený zdroj (`manual` vedle `nyc_3d`/`plateau`) je změna pipeline a spec v11;
Moskva má ručních modelů 6 = strop K7 (sedm sester až po rozhodnutí Ol1na); další hero památky
Istanbulu (Topkapı, Fatih, Rüstem Paša, Mihrimah, Haydarpaşa …) a Hongkongu (Tai Kwun, Man Mo,
přístaviště TST …) a v Tokiu Akasaka.
