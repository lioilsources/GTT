# Skiny měst (paleta a risograf)

**version: 3** · P1 kreslení světa · METROPOLE_PLAN kap. 12 („výrazná paleta na město“), style
pack v `city.yaml` · parita F-039 (paleta, risograf, v2), F-107 (textury povrchů, v3)

## Účel
Každé město má vlastní vzhled. Ol1n vybral ze style boardu: New York = **A, plochý vektor**
(teplý asfalt, cihlové nízké domy, ocelově modré věže, modré stíny), Praha = **C, sítotisk /
risograf** (papír, okrová dlažba, měděnka, omezená sada barev s posunutým tiskem a zrnem).
Moskva (M6) = **E, konstruktivistický plakát** (krémový papír, černá, rumělková červeň, okr,
plné ploché výplně, černé okraje střech, vržené stíny a zebry jako styl A); zatím jen paleta a
přepínače v `style`, vlastní efekt až s vyšší verzí po style checku (`plans/M6_MOSKVA.md`).
Istanbul (M9) = **F, íznická dlaždice a miniatura** (slonovinový papír, kobaltová modř, tyrkys,
korálová červeň, šalvějová zeleň, zlatý okr, terakotové střechy; plné ploché výplně, vržené stíny
a zebry jako styl A); stejně jako E zatím jen paleta a přepínače v `style` (`plans/M9_ISTANBUL.md`).
Rio (M10) = **G, tropický plakát** (bílé vápno a písek, oceánská tyrkysová, tmavá zeleň Mata
Atlântica, korál západu slunce, pastelové fasády žlutá, růžová a nebeská, terakotové střechy; plné
ploché výplně, vržené stíny a zebry jako styl A); V1 = paleta a přepínače v `style`, vlastní vzor
promenády až s vyšší verzí po style checku (`plans/M10_RIO.md`).
Hongkong (M11) = **H, neonová noc nad přístavem** (bledý betonový podklad s nádechem nefritu, tmavá
přístavní modrozelená voda, nefritová zeleň, rumělková červeň památek a taxíků, tramvajová zelená,
bambusová žluť středových čar, šedozelené ploché střechy; plné ploché výplně, vržené stíny a zebry
jako styl A). Neonová purpurová je vyhrazená pro akcenty vlastního efektu (neonové okraje nočních
štítů bez textu), který přijde až s vyšší verzí po style checku; zatím jen paleta a přepínače
v `style` (`plans/M11_HONGKONG.md`).
Havana (M13) = **I, koloniální pastel a art deco** (sluncem vybledlé pastelové fasády tyrkysová,
růžová, kanárkově žlutá a mátová, opotřebovaný vápenec, mořská modř u Malecónu, vybledlý asfalt,
terakotové střechy s bílými okraji, chromově stříbrné sklo modelů jako předzvěst klasických aut;
plné ploché výplně, vržené stíny a zebry jako styl A). Oproti G (Rio) chladnější modré moře
a šedší vápenec místo písku; zatím jen paleta a přepínače v `style`, vlastní efekt (chromové
odlesky klasických aut) až s vyšší verzí po style checku (`plans/M13_HAVANA.md`).
Paříž (M14) = **J, pařížský akvarel / Haussmann** (krémový vápencový podklad, smetanové a pískové
haussmannovské fasády, modrošedé zinkové a břidlicové střechy s tmavším okrajem, kaštanově zelené
parky a aleje, šedozelená Seina, teplý šedý asfalt s bledými značkami, zlacené akcenty památek;
plné ploché výplně, vržené stíny do modrošeda a zebry jako styl A). Vlastní efekt (akvarelové
rozpití okrajů a zrno papíru) přijde až s vyšší verzí po style checku; zatím jen paleta a přepínače
v `style` (`plans/M14_PARIZ.md`).
Londýn (M15) = **K, londýnská cihla a dvoupatrák** (teplý podklad portlandského kamene, sazemi
ztmavlé červené a žlutošedé cihly, krémové štukové fasády, tmavé břidlicové střechy, závodní zeleň
parků, hnědošedá Temže, červeň poštovních schránek a dvoupatrových autobusů jen na památky; bílé
středové čáry a zebry, plné ploché výplně, vržené stíny a zebry jako styl A). Žluté okrajové čáry
britských silnic paleta zatím nemá (chybí token pro okraj vozovky); zatím jen paleta a přepínače
v `style` (`plans/M15_LONDYN.md`).
Berlín (M16) = **L, Bauhaus a beton** (světle šedý betonový podklad, břidlicová voda Sprévy, lipová
zeleň parků, bauhausová červeň památek, fasády z bílé omítky a pohledového betonu s kobaltovou
modří a žlutým okrem, signální žluť středových čar, ploché střechy s černými okraji; plné ploché
výplně, vržené stíny a zebry jako styl A); zatím jen paleta a přepínače v `style`, vlastní efekt
(černé linky a geometrické akcenty) až s vyšší verzí po style checku (`plans/M16_BERLIN.md`).
Řím (M17) = **M, římská terakota a travertin** (travertinově krémový podklad, okrové a pálené
sienové fasády s římskou růžovou a umbrou, terakotové střechy, piniová zeleň parků, olivově
zelená Tibera, šedý asfalt sampietrini, pompejská červeň památek; plné ploché výplně, vržené stíny
a zebry jako styl A); zatím jen paleta a přepínače v `style`, vlastní efekt až s vyšší verzí po
style checku (`plans/M17_RIM.md`).
Teherán (M18) = **N, perská dlaždice a tyrkys** (písková a nepálená hliněná půda, prašný šedohnědý
asfalt, cihlové a pískové fasády s tyrkysovými a lapisově modrými dlaždicovými akcenty, šafránově
žluté středové čáry, granátově červené památky, platanová zeleň parků, tyrkysová voda bazénů,
světlé ploché střechy; plné ploché výplně, vržené stíny do lapisové modři a zebry jako styl A).
Oproti F (Istanbul) teplejší pouštní podklad, tmavší lapis a červeň místo tyrkysových památek;
zatím jen paleta a přepínače v `style`, vlastní efekt (vzor dlaždic na kupolích a portálech)
až s vyšší verzí po style checku (`plans/M18_TEHERAN.md`).
Jakarta (M19) = **O, batika a tropická zeleň** (teplý krémový podklad jako nebarvené plátno,
indigová modř batiky na vodě a na fasádách, hnědá soga, tmavá tropická zeleň parků, terakotové
střechy, monzunově šedý asfalt, zlaté akcenty památek jako zlatý plamen na Monasu; plné ploché
výplně, vržené stíny a zebry jako styl A); zatím jen paleta a přepínače v `style`, vlastní efekt
(batikový vzor parang na plochách náměstí) až s vyšší verzí po style checku (`plans/M19_JAKARTA.md`).
Buenos Aires (M20) = **P, tango a filete porteño** (krémová omítka a pařížský pískovec
haussmannovských bloků, barvy plechových domků z Caminita kobaltová, červená, žlutá a zelená jako
akcenty fasád, kalně hnědá Río de la Plata „barvy lva“, tmavě okrový asfalt s filetovou žlutí
středových čar, jakarandová fialová na památkách, břidlicové mansardové střechy, měděnková zeleň
kupolí modelů; plné ploché výplně, vržené stíny a zebry jako styl A). Oproti J (Paříž) teplejší
okrový podklad a pestré akcenty z La Boca; zatím jen paleta a přepínače v `style`, vlastní efekt
(filetové ornamenty a linky na štítech bez textu) až s vyšší verzí po style checku
(`plans/M20_BUENOS_AIRES.md`).
Mexico City (M22) = **R, tezontle a papel picado** (rudohnědý sopečný tezontle na památkách a
fasádách Centra, šedý kámen cantera na náměstích, sytá růžová rosa mexicano, žluté a okrové zdi,
aksamitníková oranž cempasúchil na středových čarách, prašně světlý asfalt, zelená voda jezer
v Chapultepecu a ostré vysokohorské světlo; plné ploché výplně, vržené stíny a zebry jako styl A).
Oproti P (Buenos Aires) sytější teplé zdi a červený kámen místo krémové omítky; jakarandová
fialová patří jen stromům. Zatím jen paleta a přepínače v `style`, vlastní efekt (stíny
vystřihovaných praporků papel picado přes ulice, bez textu) až s vyšší verzí po style checku
(`plans/M22_MEXICO_CITY.md`).
Bangkok (M27) = **W, zlato a khlong** (zlatá a rumělková z chrámových střech, zelené a oranžové
glazované tašky a bílé štuky čedí na fasádách, hnědá řeka Čao Praja, sytá tropická zeleň parků,
šedý beton estakád na mostovkách, růžová a zelenožlutá z taxíků jako akcenty fasád, zlaté
památky; plné ploché výplně, vržené stíny a zebry jako styl A). Oproti O (Jakarta) zlato
a glazované tašky místo batiky a terakoty. Zatím jen paleta a přepínače v `style`, vlastní efekt
(třpyt zlata a skleněné mozaiky na střechách bez postav) až s vyšší verzí po style checku
(`plans/M27_BANGKOK.md`).
Bombaj (M21) = **Q, gotika a monzun** (buvolí a modrošedý čedič viktoriánské gotiky Fortu,
tmavý teak, vybledlé art deco krémové a mátové omítky podél Oválu, šedozelené monzunové moře,
mokrý tmavý asfalt, žlutá z černožlutých taxíků na středových čarách, aksamitníková oranž na
památkách; plné ploché výplně, vržené stíny a zebry jako styl A). Oproti I (Havana) tmavší kámen
a monzunová šeď místo slunných pastelů. Zatím jen paleta a přepínače v `style`, vlastní efekt
(monzunový déšť a lesk vozovky) až s vyšší verzí po style checku (`plans/M21_BOMBAJ.md`).
Sydney (M24) = **T, pískovec a přístav** (medově žlutý sydneyský pískovec The Rocks a CBD,
terakotové střechy federačních domů, temně modrý přístav Port Jackson, šedozelená blahovičníků
v parcích, ocelově šedý most, bílé středové čáry, zelená trajektů na památkách a zlatá jako akcent
fasád, ostré jižní světlo; plné ploché výplně, vržené stíny a zebry jako styl A). Oproti M (Řím)
chladnější modrá voda a žlutší kámen místo terakoty a travertinu; bez napodobování domorodého
umění. Zatím jen paleta a přepínače v `style`, vlastní efekt (třpyt přístavu) až s vyšší verzí
po style checku (`plans/M24_SYDNEY.md`).
Miami (M23) = **S, MiMo a soumrak** (jasně bílý beton tropického modernismu jako podklad,
tyrkysová laguna Biscayne Bay, plameňáková růžová na památkách, mátová, citronová, akvamarínová
a soumrakově oranžová na fasádách, palmová zeleň parků, písek pláží na náměstích, betonové hráze
causeways, žluté středové čáry amerických silnic, soumrakově fialové stíny; plné ploché výplně,
vržené stíny a zebry jako styl A). Oproti I (Havana) světlý bílý podklad a tyrkys místo
vybledlých koloniálních pastelů, oproti H (Hongkong) bez neonové noci. Zatím jen paleta
a přepínače v `style`, vlastní efekt (soumrakový gradient a odlesk na vodě) až s vyšší verzí
po style checku (`plans/M23_MIAMI.md`).
Káhira (M26) = **V, mašrabíja a nilský prach** (šedobéžový vápenec a pískovec mamlúckých staveb,
prašně okrové omítky Downtownu, tmavé dřevo mřížovaných oken mašrabíja jako akcent fasád, nilská
modrozelená voda, papyrusová zeleň parků, prašný teplý asfalt, zlaté památky jako akcent minaretů,
opar a teplé nízké světlo; plné ploché výplně, vržené stíny a zebry jako styl A). Oproti N
(Teherán) bez tyrkysových dlaždic, prašnější a světlejší, oproti F (Istanbul) bez modré íznické
dlaždice. Zatím jen paleta a přepínače v `style`, vlastní efekt (stíny mřížek mašrabíja na
chodnících) až s vyšší verzí po style checku (`plans/M26_KAHIRA.md`).
Soul (M25) = **U, dančchong a sklo** (světlý čistý podklad, tmavě šedé taškové střechy hanoků,
světlé dřevo a bílé omítky, chladné modrošedé sklo věží na fasádách, borovicová zeleň Namsanu,
modrý potok Cheonggyecheon, čistý světlý asfalt, rumělková z malby dančchong na palácích a branách
a její zelená na měděných prvcích modelů; plné ploché výplně, vržené stíny a zebry jako styl A).
Oproti D (Tokio) teplejší dřevo a pestré malby trámů místo neonů. Zatím jen paleta a přepínače
v `style`, vlastní efekt (vzor dančchong na okapech bez textu) až s vyšší verzí po style checku
(`plans/M25_SOUL.md`).
Barvy jsou v `design/tokens.json` → `color.city.<city>`, čísla efektu v `content/tuning.yaml` →
`style`. Pole `style: style.yaml` v `city.yaml` je zatím jen odkaz na tento dokument; soubor
nevzniká, protože barvy a čísla mají svá místa.

## Paleta
- `color.city.<city>` má stejné klíče jako `color.world.day` (land, water, park, plaza,
  pedestrian, rail, sidewalk, asphalt, alley, marking, centerLine, bridgeDeck, bridgeEdge,
  tunnel, landmark, facades) a navíc `shadow` (barva s alfou).
- Ve **dne** klient kreslí svět paletou města (`id` z manifestu balíčku). Světla (`light.day`:
  roofLight, slunce, ambient) zůstávají společná. Ovzduší a světlo města (obloha, opar,
  `ambient`, barva slunce, délka stínů) přidává `specs/citylook.md`. Město bez `color.city.<id>` = `color.world.day`.
- **Noc** zůstává v1 společná (`color.world.night`), skin se v noci neuplatní.
- Fasáda budovy: `facades[seed mod len]` jako dosud, památka `landmark`. Střecha = fasáda ×
  `roofLight` jako dosud.
- `shadow`: stín pod autem hráče, zaparkovanými auty, provozem, hlídkami a tramvajemi (kde klient
  stín kreslí); chodci mají svůj token. Ve stylu A jsou
  stíny modré, ne černé. Kde klient stín nekreslí, v1 nic nepřidává.
- Přepnutí města (`specs/cities.md`) přestaví geometrii v nové paletě jako přepnutí den/noc.
- Textury povrchů (v3) jen ztmavují barvu palety jemným vzorem, viz „Textury povrchů“ níže.

## Plochý vektor (v2, styl A)
Verze 1 měnila jen barvy, a to na styl A nestačí: na style boardu ho dělají hlavně dlouhé
modré stíny budov přes ulici, světlé ploché střechy s okrajem a zebry. Všechno níže platí jen
ve **dne** a jen pro města, kde to zapíná `content/tuning.yaml` → `style`. Počítá se jednou při
stavbě geometrie chunku, za běhu nic navíc.
- **Střechy:** má-li `color.city.<city>` klíče `roof` a `roofEdge`, střecha budovy (ne památky)
  je `roof` × jitter budovy (stejný jako u fasády) místo fasády × `roofLight`. Podél obrysu
  střechy (vnější prstenec i dvory) se kreslí pás `roofEdge` široký `style.roof_edge_m`
  dovnitř (atika). Rohy nemusí lícovat přesně, pás nesmí přečnívat ven z obrysu víc než o
  `roof_edge_m`. Památky zůstávají `landmark` × `roofLight` bez okraje, aby vynikly.
- **Vržené stíny** (`style.cast_shadow.<city>`): každá budova s `minHeight = 0` vrhá na zem stín
  ve směru od slunce `s = −(sunX, sunY) / |(sunX, sunY)|` (`light.day`) délky
  `L = min(height × style.shadow_ratio, style.shadow_max_m)`. Tvar stínu = obrys posunutý o
  `L·s` a pro každou hranu obrysu čtyřúhelník (a, b, b + L·s, a + L·s) – sjednocení dá přesný
  stín hranolu na rovné zemi, sjednocení se nepočítá. Barva `color.city.<city>.castShadow`
  (s alfou). Překryvy stínů (dva stíny přes sebe, stín pod budovou) se **nesčítají**: celá
  plocha stínů má jeden odstín (klient např. kreslí stíny do vlastní vrstvy neprůhledně a skládá
  ji s alfou, nebo použije test hloubky/stencilu). Pořadí: nad zemí, zónami, silnicemi,
  značením a zebrami ve vrstvě 0; pod budovami, mosty, kolejemi tramvají, auty, chodci a
  mobiliářem. Na mosty a do tunelů stín nepadá. Stín sahající do sousedního chunku se kreslí
  s chunkem budovy (na okraji načtené oblasti smí chybět).
- **Zebry** (`style.crosswalks.<city>`): v každém uzlu s aspoň třemi ponechanými hranami ve
  vrstvě 0 dostane každá taková hrana přechod. Vzdálenost od uzlu podél hrany
  `c = max(polovina šířky ostatních hran v uzlu) + style.crosswalk_gap_m`; přechod sahá od `c`
  do `c + style.crosswalk_len_m`. „Podél hrany“ = po ulici: od uzlu po hraně a dál přes uzly
  s právě dvěma ponechanými hranami ve vrstvě 0 (balíčky dělí silnice v každém konektoru),
  až k dalšímu uzlu se ≥ 3 hranami nebo ke slepému konci. Je-li takto spojená ulice kratší
  než `2 × (c + crosswalk_len_m)`, přechod na ní není. Šířka vozovky = vozovka výchozí hrany,
  poslední pruh se ořízne okrajem vozovky. Pruhy jsou rovnoběžné s osou silnice, široké `style.crosswalk_stripe_m`, mezera
  stejná, přes celou vozovku (bez chodníků), první pruh u okraje vozovky; barva `marking`.
  Kreslí se nad značením pruhů (přerušované čáry a osa v místě zebry zůstávají pod ní).
- Barvy jsou v `color.city.<city>` (`roof`, `roofEdge`, `castShadow`); chybějící klíč = daná
  věc se nekreslí (stín, okraj) nebo zůstává podle v1 (střecha).

## Risograf (Praha)
Zapíná `style.risograph.<city>`, jen ve dne. Efekt se týká jen **vrstvy světa** (země, silnice,
zóny, budovy, koleje); auta, chodci, mobiliář, tramvaje, ikony a HUD se kreslí až po něm a bez
něj. Inkousty `color.city.<city>.inks`, papír = `land`. Pro každý pixel obrazu světa `c` (px =
fyzické pixely, `dpr` = poměr pixelů zařízení):
1. **Posun tisku:** `o = misregistration_px × dpr`. Vzorek `c'` na pozici `p + (o, o/2)`. Hrana
   `e = min(1, |lum(c') − lum(c)| × 4)`. `c = mix(c, inks[0], fringe × e)` – tenký okraj prvního
   inkoustu vedle kontur, jako posunutá tisková deska.
2. **Raster:** v buňkách `halftone_cell_px × dpr`, tečka = kruh ve středu buňky s poloměrem
   `(1 − lum(c)) × buňka × 0,7071` (černá vyplní celou buňku). Jen když `halftone_low ≤ lum(c) ≤ halftone_high` (polotóny, ne kontury ani
   papír): uvnitř tečky `c ×= 1 − halftone_strength`.
3. **Zrno:** `n` = deterministický hash souřadnic buňky `grain_size_px × dpr` (rozsah −1…1,
   stálý mezi snímky, posouvá se se světem nebo je přilepený k obrazovce – obojí v pořádku);
   `c += n × grain_strength`.

`lum` = 0,299 r + 0,587 g + 0,114 b. Parita je vizuální (podobný dojem), ne po pixelech. Efekt
nesmí stáhnout snímkovou frekvenci pod 60 fps na referenčních telefonech; když klient neumí
efekt kreslit jen pod vrstvou aut, smí ho kreslit přes celý svět bez HUD.

## Textury povrchů (v3)
Plné barvy zůstávají základem všech stylů (A, C, D, E, F); textura do nich jen přidá jemný vzor
(spáry, kamínky, tašky), nikdy nemění odstín. Týká se **vozovky** (silnice, uličky, mostovky; ne
tunelů, značení, zeber ani zátarasů), **chodníků** (pás chodníku podél silnic; pěší zóny a náměstí
ve v3 ne) a **střech běžných budov** (ne památek, střešních plánů modelů ani modelů podle
`specs/models.md`, ne pásu atiky). Platí shora i v šikmých pohledech (chase, kokpit), ve dne i v noci.
- **Mapy detailu:** `assets/cities/<city>/surface/{road,sidewalk,roof}.png`, šedotónové 512²,
  bezešvé. Vyrábí je `tools/art/surface_detail.py` z barevných textur města (`asphalt.png`,
  `cobblestone.png`, `sidewalk*.png`, `roof*.png`): jas `lum` (viz Risograf), odchylka od
  typického tónu `dev = |lum / medián(lum) − 1|`, `s = min(0,15 / průměr(dev), 0,5 / p95(dev))`,
  `d = clamp(1 − s × dev, 0, 1)`, uloženo jako `d × 255`. Bílá = barva palety beze změny, tmavší =
  spára, kamínek (i světlejší skvrna ztmaví, textura nikdy nezesvětluje); každá mapa ztmaví
  v průměru nejvýš o 15 %, takže `k` znamená všude podobnou sílu.
  Žádné nápisy ani značky (R10). Chybí-li soubor (`assets/index.json`), daný povrch má plnou barvu.
- **Kombinace s paletou (násobení):** `c = barva × (1 − k × (1 − d))`, kde `barva` je výsledná
  barva povrchu jako dosud (paleta města nebo noční, jitter budovy, `roofLight`, mokro) a
  `k = surface.intensity.<road|sidewalk|roof>`, v noci `× surface.night_scale`. Textura tedy jen
  ztmavuje, nejvýš o `k`; plocha s `d = 1` má přesně barvu palety. Risograf (Praha) se počítá až
  z výsledku, jako z každé jiné barvy světa.
- **Měřítko, souřadnice:** UV ve světě, ne na ploše: `u = x / tile`, `v = y / tile` v metrech
  lokální projekce (y na sever), `tile = surface.<road|sidewalk|roof>_tile_m.<city>` (délka jedné
  dlaždice textury). Bez natočení podél silnice, opakování `repeat`, proto bez švů mezi chunky,
  hranami grafu i budovami. Shora s výškovým posunem (budovy, reliéf) se UV bere ze světové polohy
  bodu (půdorys střechy), ne z promítnuté: textura drží na střeše.
- **Filtrace a LOD:** mipmapy s lineární filtrací (trilineární), kde je klient má; jinak
  lineární filtrace. V šikmých pohledech `k` dál od oka slábne: `k × (1 − smoothstep(
  surface.fade_start_m, surface.fade_end_m, vzdálenost od oka))`, za `fade_end_m` plná barva
  (proti moaré). Shora fade není.
- **Počasí:** mokro (`specs/weather.md`) ztmaví barvu povrchu jako dosud a textura se násobí
  na výsledek beze změny `k`; odlesky ve v3 nejsou. Mlha a déšť se kreslí nad tím jako dosud.
- **Vypnutí:** `surface.enabled` (ladicí přepínač, změna se projeví bez restartu nebo při
  příští přestavbě geometrie) a `surface.cities.<city>`; vypnuto = přesně obraz v2. Slabé
  zařízení: klient smí mapy zmenšit na `surface.size_px` (256 = čtvrtina paměti a pásma) nebo
  textury vypnout; výchozí hodnoty musí držet rozpočet níže.
- **Výkon:** textury nepřidávají průchody přes celou obrazovku ani nové sítě na chunk, jen
  vzorek textury ve fragmentu (nebo shader na stávajícím tahu). Na referenčních telefonech čas
  snímku p99 nejvýš o 10 % horší než s `surface.enabled: false` a v rozpočtu 120 Hz (8,3 ms), kde
  ho zařízení drželo bez textur; jinak se sníží `surface.size_px`.

## Hraniční případy
- Noc: paleta, risograf, vržené stíny i zebry vypnuté, `color.world.night`.
- Šikmé pohledy (Za autem, Kokpit, `specs/camera.md`): paleta, světlé střechy s atikou, vržené
  stíny, zebry i risograf platí stejně jako shora (W kreslí tytéž sítě, F je staví do 3D scény).
  Stín leží na terénu pod budovou, ne na mostech. Risograf smí F kreslit přes celý 3D obraz bez HUD
  (3D obraz má auta ve stejné textuře, viz „Risograf“).
- Výkon: stíny a zebry přidají trojúhelníky, ne průchody; 60 fps na referenčních telefonech platí
  dál. Rozdělení budov na části (`building_part`) s `minHeight > 0` stín nevrhá.
- Ladicí přepínač schématu ovládání (`settings.scheme`) skin nemění.
- Neznámé město v tokenech: `color.world.day`, bez risografu, stínů a zeber.
- Město bez `surface.cities.<city>` nebo bez map detailu: plné barvy (v2). Noc: textury zůstávají,
  slabší o `surface.night_scale`. Tunel: střechy shora průsvitné jako dosud, bez textury.
