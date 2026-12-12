# Auta, přesedání a garáž (M1-S8)

**version: 2** · P0 vlastnictví a garáž (`vectors/cars.json`) · P2 zaparkovaná auta a kreslení ·
METROPOLE_PLAN 7.5, 10, M1 bod 8, M2 bod 8 · parita F-018, kreslení tříd v2 F-045 · v2 nemění pravidla P0 (`vectors/cars.json` jen
`specVersion` 2)

## Účel
Hráč má vlastní auta a smí přesednout do kteréhokoli zaparkovaného auta ve městě. V garáži si
vybere jedno ze svých aut. Převzetí cizího auta nastaví příznak `stolen`, který čte policie
(pozdější feature) a na který reaguje majitel hláškou (feature dialogů). Nákup aut přijde
s hotovostí (M1-S11); pravidla na něj jsou připravená už teď.

## Obsah
- Auta: `content/cars/<id>.json` podle `schema/car.schema.json`. M1 má 5 aut (plán 10), každé jiné
  třídy: `m0_coupe` (kupé), `hatch_pip` (hatchback), `muscle_brute` (muscle), `taxi_metro`
  (taxi, žlutý sedan), `pickup_hauler` (pick-up). Jména jsou smyšlená (R10).
- M3 (Praha, `plans/M3_PRAHA.md` bod 6): `lidovka` (malý sedan „Lidka 105“), `kolobezka` a `kolo`
  (třída `micro`, `specs/zones.md`). `tags` = id měst, kde auto parkuje; `hatch_pip` parkuje
  v obou městech. Koupit jde každé auto v kterékoli garáži.
- M6 (Moskva, `plans/M6_MOSKVA.md` bod 5, parita F-079): v Moskvě parkuje 12 obecných aut (`tags`
  obsahuje `moscow`) a dvě místní: `sedan_sokol` (sedan „Sokol 21“) a `taxi_sokol` (taxi
  „Sokol 21 Taksi“). `bus_iskra` (trolejbus „Iskra TB-9“, třída `bus`) je jako autobus jen kulisa
  garáže: neparkuje, provoz ho nekreslí (provoz má vlastní tvar), koupit jde. Laky stylu E
  (`sokol_ochre`, `sokol_cream`, `iskra_red`). Pravidla P0 se nemění (verze zůstává).
- M9 (Istanbul, `plans/M9_ISTANBUL.md` bod 5, parita F-101): v Istanbulu parkuje 12 obecných aut
  (`tags` obsahuje `istanbul`) a tři místní: `sedan_ceylan` (starý sedan „Ceylan 74“), `taxi_ceylan`
  (žluté taxi „Ceylan 74 Taksi“) a `van_dolmus` (minibus „Kervan Dolmuş“, třída `van`, parkuje jako
  dodávka). Laky stylu F (`ceylan_coral`, `ceylan_yellow`, `dolmus_yellow`). Pravidla P0 se nemění.
- M4 (Tokio, `plans/M4_TOKIO.md` bod 5, parita F-112): v Tokiu parkuje 12 obecných aut (`tags` obsahuje
  `tokyo`) a čtyři místní: `mini_momiji` (kei auto „Momiji K“, třída `mini`), `taxi_kumo` (taxi
  „Kumo 90 Cab“), `van_kotori` (kei dodávka „Kotori Kei Van“, třída `van`, rozvoz) a `micro_suzume`
  (skútr „Suzume 50“, třída `micro`; delší než 1,5 m, bez spritu by se kreslil jako kolo). Laky
  stylu D (`momiji_mint`, `kumo_green`, `kotori_white`, `suzume_red`). Pravidla P0 se nemění
  (verze zůstává 2, `vectors/cars.json` beze změny: vektory pracují s cenami z `config`).
- M10 (Rio, `plans/M10_RIO.md` bod 5, parita F-121): v Riu parkuje 12 obecných aut (`tags` obsahuje
  `rio`) a tři místní: `mini_tatu` (malý „brouk“ „Tatu 1300“, třída `mini`, motor vzadu, pohon `rwd`),
  `van_jangada` (dodávka „Jangada Lotação“, kombi s devíti místy, třída `van`) a `spec_mototaxi`
  (moto-taxi „Moto Morro“, třída `micro` přes prefix `spec_` z plánu: dvoukolka se kreslí jako
  `micro` (kolo shora, delší než 1,5 m), projede sloupky zón a uličky `micro_only`, nejde tunit;
  třída `special` by ji bez spritu kreslila jako tříkolou rikšu). Laky stylu G (`tatu_sky`,
  `jangada_coral`, `morro_orange`). Pravidla P0 se nemění.
- M11 (Hongkong, `plans/M11_HONGKONG.md` bod 5, parita F-141): v Hongkongu parkuje 12 obecných aut
  (`tags` obsahuje `hongkong`) a dvě místní: `taxi_hk_red` (červené taxi „Fung 88 Cab“) a
  `van_hk_minibus` (zelený minibus „Pak Hok 16“ pro 16 lidí, třída `van`, parkuje jako dodávka;
  krémovou střechu dostane se spritem). Laky stylu H (`fung_red`, `pak_hok_green`). Patrová
  tramvaj není auto, je to vzhled tramvají v Hongkongu (`specs/trams.md` v4, F-142). Pravidla P0
  se nemění.
- M13 (Havana, `plans/M13_HAVANA.md` bod 5, parita F-195): v Havaně parkuje 12 obecných aut
  (`tags` obsahuje `havana`) a tři místní: `taxi_almendra` (americký sedan 50. let „Almendra 56 Taxi“
  s chromem, ploutvemi a světlou střechou, třída `taxi`, bez šachovnice), `coupe_salitre` (kabriolet pro turisty
  „Salitre 57 Descapotable“, třída `coupe`; bez spritu se kreslí jako kupé s pruhy) a `spec_coco` (kokotaxi
  „Coco Caracol“, žlutý tříkolý skútr, třída `special` pod 2,8 m, bez spritu jako rikša, nejde tunit).
  Laky: `salitre_pink`, `coco_yellow`, `almendra_turquoise`. Pravidla P0 se nemění.
- M14 (Paříž, `plans/M14_PARIZ.md` bod 5, parita F-196): v Paříži parkuje 12 obecných aut
  (`tags` obsahuje `paris`) a dvě místní: `mini_canette` („kachna“ „Canette 4“, malé auto
  s plátěnou střechou, třída `mini`) a `micro_moineau` (skútr „Moineau 50“, třída `micro`).
  Laky: `moineau_blue`, `canette_grey`. Pravidla P0 se nemění.
- M15 (Londýn, `plans/M15_LONDYN.md` bod 5, parita F-197): v Londýně parkuje 12 obecných aut
  (`tags` obsahuje `london`) a dvě místní: `taxi_wexcombe` (černý taxík „Wexcombe Cab“, bez
  šachovnice) a `bus_marchmont` (červený patrový autobus „Marchmont Twin 56“, třída `bus`; jako ostatní autobusy
  jen kulisa garáže: neparkuje, provoz ho nekreslí, koupit a řídit jde).
  Laky: `marchmont_red`, `wexcombe_black`. Pravidla P0 se nemění.
- M16 (Berlín, `plans/M16_BERLIN.md` bod 5, parita F-198): v Berlíně parkuje 12 obecných aut
  (`tags` obsahuje `berlin`) a tři místní: `taxi_panke` (slonovinové taxi „Panke 82 Taxi“),
  `mini_fips` (plastový kompakt „Fips 26“, třída `mini`) a `bus_mueggel` (žlutý patrový autobus „Müggel
  Doppel 80“, třída `bus`, kulisa garáže jako `bus_marchmont`). Tramvaje jsou žluté (`specs/trams.md` v6).
  Laky: `mueggel_yellow`, `fips_blue`, `panke_ivory`. Pravidla P0 se nemění.
- M17 (Řím, `plans/M17_RIM.md` bod 5, parita F-199): v Římě parkuje 12 obecných aut
  (`tags` obsahuje `rome`) a tři místní: `hatch_briciola` (malý hatchback „Briciola 60“),
  `micro_ronzio` (skútr „Ronzio 125“ se spolujezdcem, třída `micro`, parkuje v ulicích) a `taxi_tevere` (bílé taxi
  „Tevere 90 Taxi“). Tramvaje jsou zelené (`specs/trams.md` v6).
  Laky: `briciola_sage`, `ronzio_red`, `tevere_white`. Pravidla P0 se nemění.
- M18 (Teherán, `plans/M18_TEHERAN.md` bod 5, parita F-200): v Teheránu parkuje 12 obecných aut
  (`tags` obsahuje `tehran`) a tři místní: `sedan_alborz` (malý hranatý sedan 70. let
  „Alborz 54“), `taxi_alborz` (totéž auto jako žlutozelené taxi „Alborz 54 Taksi“) a `kombi_chenar` (sdílený
  taxík „Chenar Savari“, oranžové kombi s bílým pruhem, parkuje v ulicích).
  Laky: `chenar_orange`, `alborz_cream`, `alborz_yellow`. Pravidla P0 se nemění.
- M19 (Jakarta, `plans/M19_JAKARTA.md` bod 5, parita F-201): v Jakartě parkuje 12 obecných aut
  (`tags` obsahuje `jakarta`) a tři místní: `taxi_nusa` (modré taxi „Nusa 12 Taksi“), `spec_tokek`
  (tříkolka „Tokek Tiga“, třída `special` pod 2,8 m, bez spritu jako rikša, parkuje v ulicích, nejde tunit)
  a `van_melati` (minibus „Melati Angkot“, třída `van`).
  Laky: `tokek_orange`, `nusa_blue`, `melati_red`. Pravidla P0 se nemění.
- M20 (Buenos Aires, `plans/M20_BUENOS_AIRES.md` bod 5, parita F-202): v Buenos Aires parkuje 12 obecných aut
  (`tags` obsahuje `buenosaires`) a tři místní: `taxi_ceibo` (černožluté taxi „Ceibo 78
  Taxi“), `van_jacaranda` (malovaný autobus „Jacarandá 60 Colectivo“ s ornamenty filete, 7,2 m, třída `van`, aby
  parkoval v ulicích jako minibusy) a `sedan_ombu` (rodinný sedan 70. let „Ombú 71“).
  Laky: `ombu_tan`, `ceibo_black`, `jacaranda_blue`. Pravidla P0 se nemění.
- `vega_roadster` („Vega Roadster“, supersport) má kontejner vzduchu na skok přes kolonu
  (`hop`, `specs/hop.md`); garáž ho zdarma doplní.
- M2 (`plans/M2_NYC.md` bod 8): New York má 40 aut (`tags` obsahuje `nyc`), napříč všemi třídami
  plánu 10: 3 mini, 3 hatchback, 3 sedan, 2 kombi, 3 kupé, 3 muscle, 4 supersport, 2 veterán,
  2 terénní, 2 pick-up, 3 dodávka, 2 taxi, 2 limuzína, 1 autobus, 2 mikro, 3 speciální (food truck,
  tříkolka, rikša). Značky i modely jsou smyšlené (R10), ceny 5 000–60 000 (N5), mikro a rikša levněji.
  Mikro, rikša a vozidla bez slotů nejdou tunit (`specs/garage.md`), autobus a food truck mají jen
  motor, pneumatiky a brzdy.
- Každé auto jde koupit v garáži; všechna kromě autobusů (autobus, trolejbus) a Vegy (kontejner vzduchu) taky parkují ve
  městě (`cars.parked.models`). Provoz (`specs/traffic.md`) si kreslí vlastní paletu a katalog
  nepoužívá.
- Kreslení podle třídy: `micro` se kreslí jako koloběžka (`length_m` < 1,5) nebo kolo shora
  (rám, dvě kola, jezdec), bez světlometů a kuželu; ostatní třídy jako dosud.
- `paint` v autě je klíč do `design/tokens.json` → `color.carPaint` (mapa klíč → barva). Barva
  karoserie tak žije jen v tokenech; klient ji najde přes `Tokens.colorCarPaint[paint]`
  (TS `tokens.colorCarPaint[paint]`).
- Čísla: `content/tuning.yaml` → `cars` (start, prahy přesedání a garáže, zaparkovaná auta).
- Garáž je spot `kind: garage` v `content/cities/<město>/spots.yaml` (balíček města ho nese
  v `spots.pb`; po změně YAML se balíček přestaví a publikuje). Jedna garáž na město v M1.

## Stav (P0, modul `cars`)
```
config: {prices: {<carId>: int}, cash: int, owned: [carId], driving: carId}
state:  {cash: int, owned: [carId], driving: carId, stolen: bool, thefts: int}
```
- `prices` – ceny všech aut katalogu (z `price` v autech); klíč = známé auto.
- `owned` – vlastní auta v pořadí, jak přibyla. `driving` – auto, které hráč právě řídí.
- `stolen` – hráč řídí cizí auto. `thefts` – kolikrát za hru převzal cizí auto.
- Start: `cash = cars.start_cash`, `owned = cars.start_owned`, `driving = cars.start_car`.

## Akce
Každá akce má `by: "player"` a `op`:
- `{op: "board", car, owner}` – přesednutí do zaparkovaného auta; `owner` je `"player"`
  (vlastní auto, které hráč dřív odstavil) nebo `"npc"` (cizí auto).
- `{op: "select", car}` – v garáži: vyjet s vlastním autem.
- `{op: "buy", car}` – v garáži: koupit auto (UI ho nabídne až s hotovostí, M1-S11).

Kde smí hráč akci udělat (u zaparkovaného auta, v garáži), hlídá UI; pravidla řeší jen stav.

## Pravidla
- `init(config, seed)` – stav ze startu výše; `seed` se nepoužívá (žádná náhoda).
- `board`: `car` musí být v `prices` (je to model; stejný model jako `driving` je povolený – ve
  městě parkuje víc aut stejného modelu); `owner = "player"` vyžaduje `car ∈ owned`. Výsledek: `driving = car`, `stolen = (owner == "npc")`,
  `thefts += 1`, pokud `owner == "npc"`.
- `select`: `car ∈ owned` a zároveň (`car ≠ driving` nebo `stolen`). Výsledek: `driving = car`,
  `stolen = false`.
- `buy`: `car ∈ prices`, `car ∉ owned`, `cash ≥ prices[car]`. Výsledek: `owned` + `car` na konec,
  `cash −= prices[car]`; `driving` se nemění.
- Cokoli jiného je nepovolená akce (`IllegalAction`).
- `legalActions(state)`: nejdřív `select` pro každé auto z `owned` (v pořadí `owned`), které
  splňuje podmínku, potom `buy` pro každé dostupné auto v abecedním pořadí id. `board` se
  nevyjmenovává (záleží na světě).
- `result(state)` je vždy `null` (modul nekončí), `aiAction` neexistuje (žádný soupeř).

## Události (háčky pro další feature)
Klient po každé úspěšné akci porovná stav před a po a ohlásí:
- `stolen {car, x, y}` – `board` s `owner = "npc"`; čte ho policie (7.4: hledanost 1, když to
  vidí hlídka) a ukládá se jako příznak `stolen` ve stavu.
- `ownerQuip {car, x, y}` – totéž přesednutí; feature dialogů na něj pustí hlášku majitele z poolu.
- `carChanged {car}` – po každém `board` a `select` (HUD, uložení).

## Přesedání (P2, svět)
- Hráč stojí: rychlost auta ≤ `cars.board_speed_mps`, vrstva 0.
- Kandidát je zaparkované auto, jehož střed je od středu hráčova auta nejvýš `cars.board_distance_m`;
  z více kandidátů nejbližší. Pak HUD ukáže kontextové tlačítko „Přesednout“ (`boardCar`).
- Auto samo přidává plyn (controls A), takže hráč zastaví jen na chvíli (brzda, ruční brzda).
  Tlačítko proto zůstane `cars.action_hold_s` od posledního splnění podmínek, dokud je vybrané
  auto pořád do `board_distance_m` (rychlost se v té době nehlídá). Stejně tlačítko Garáž
  (do `garage_radius_m`).
- Stisk: hráčovo auto zůstane zaparkované na místě (zaparkované těleso, vlastník podle toho, jestli je
  v `owned` a hráč ho neukradl), vybrané zaparkované auto zmizí a na jeho místě vznikne nové
  dynamické těleso s parametry nového auta (rozměry × `car_scale`, hmotnost, grip, …). Rychlost 0.
- Zaparkovaná auta jsou dynamická tělesa v kategorii `CAT_PARKED` (hmotnost auta ×
  `cars.parked.mass_factor`, útlum `cars.parked.linear_damping`, `angular_damping`). Kolidují s hráčem
  jen ve vrstvě 0, s budovami, mezi sebou a s provozem, takže je hráč i provoz odtlačí. Po kroku fyziky
  se poloha a natočení probuzeného tělesa zapíšou zpět do zaparkovaného auta (kreslení, přesedání).

## Zaparkovaná auta (P2, generují se po chunku)
- Generují se při načtení chunku a zahodí s ním (jako mobiliář, plán 6.4). Generátor je sdílený
  PRNG: `Prng((cx · 73856093 XOR cy · 19349663 XOR cars.parked.salt) mod 2³²)`.
- Způsobilé úseky (v pořadí hran a bodů grafu): hrana `kept`, na zemi, ne most, `roadClass` v
  `cars.parked.classes`, střed úseku v chunku, délka úseku > 2·`cars.parked.segment_margin_m`.
- Až `cars.parked.attempts` pokusů, nejvýš `cars.parked.per_chunk` aut. Každý pokus vždy vytáhne
  čtyři čísla v tomto pořadí: úsek `nextInt(počet)`, místo `nextInt(1000)`, strana `nextInt(2)`
  (0 = vpravo po směru úseku, normála `(dy, −dx)/l`), model `nextInt(počet modelů města)`; modely města =
  `cars.parked.models` v pořadí seznamu, jen auta, jejichž `tags` obsahují id města (M3; od M2 je v New Yorku
  39 modelů, takže se rozložení zaparkovaných aut proti M1 změnilo – P2, vektory ho nehlídají). Bez způsobilého úseku
  se nic negeneruje.
- Místo podél úseku: `margin + (l − 2·margin) · místo / 1000`, `margin = segment_margin_m`.
  Střed auta je `width/2 − sidewalk_width_m − půlšířka − curb_gap_m` od osy hrany (když vnitřní bok
  auta, tj. offset − půlšířka, je blíž ose než `cars.parked.min_inner_m`, pokus se zahodí). Natočení: vpravo směr úseku, vlevo +π.
- Pokus se zahodí, když je střed blíž než `cars.parked.min_spacing_m` k jinému autu téhož chunku
  nebo k autu, které hráč odstavil, nebo blíž než `cars.parked.clear_player_m` k hráčovu autu.
- Auto, které hráč odstavil, se nezahazuje s chunkem; zmizí, až je dál než `cars.parked.forget_m`
  (vlastní auto zůstává ve vlastnictví a jde vybrat v garáži).
- Klienty F a W počítají stejně, ale shodu umístění nehlídají vektory (P2).

## Garáž
- Hráč je v garáži, když stojí (≤ `cars.garage_speed_mps`) nejvýš `cars.garage_radius_m` od
  parkovacího bodu spotu `garage`. HUD ukáže tlačítko „Garáž“ (`garage`). Z aplikace Garáž
  v telefonu jde seznam otevřít kdekoli (`specs/testdrive.md` v2 „Garáž z telefonu“).
- Seznam ukazuje vlastní auta (jméno, třída, vyznačené řízené). Výběr = akce `select`: nové auto
  vznikne na parkovacím bodě garáže natočené podle `park_heading`, řízené auto zajede do garáže
  (vlastní) nebo ho odveze odtahovka (cizí; nezůstane stát). Odstavené vlastní auto jinde ve městě
  zmizí (je teď v garáži / venku).
- Dokud je seznam garáže otevřený, svět stojí (jízda se nekrokuje).
- Nákup: pod vlastními auty seznam aut na prodej s cenou; koupit jde auta z `buyable` (`specs/economy.md` „Nákup auta“).
  Od v2 (40 aut) je seznam na prodej seřazený: nejdřív auta s `tags` aktuálního města, pak ostatní;
  uvnitř podle třídy v pořadí schématu (`mini` … `special`), pak ceny, pak id. U každého auta jméno,
  třída (`carClass.<třída>` v `i18n`), cena a malý náhled kreslený stejně jako ve světě.
  Od `specs/drive.md` v6 navíc štítek pohonu a krátký popis charakteru (P2, „Garáž“ tamtéž).
- Zkušební jízda auta na prodej (tlačítko „Vyzkoušet“): `specs/testdrive.md` (P2, pravidla
  `cars` se nemění).

## Kreslení (P2)
Pohled shora, vektorové obdélníky v souřadnicích auta (x dopředu, y doleva, `hl`, `hw` = půldélka
a půlšířka po `car_scale`). Všechny třídy: stín, kola (přední se natáčí), karoserie (`paint`),
kabina, sklo (lak + 12 % bílé), světla vpředu i vzadu. Podle třídy:
- `coupe` – kabina −0,42…0,30 hl, pruhy přes kapotu a víko (stripe).
- `hatchback` – kabina −0,70…0,25 hl (krátká záď).
- `muscle` – kabina −0,50…0,10 hl, dva pruhy ±0,22 hw přes celé auto (`carDetail.muscleStripe`).
- `taxi` – kabina −0,45…0,30 hl, střešní cedule −0,15…0,05 hl × ±0,35 hw (`carDetail.taxiSign`),
  šachovnicový pruh na boku (`carDetail.taxiChecker`).
- `pickup` – kabina 0,05…0,45 hl, korba −0,95…−0,05 hl (`carDetail.bed`, lem `carDetail.bedRim`).
Od v2 (M2, F-045) má vlastní tvar každá třída plánu 10 (dřív „ostatní jako `coupe` bez pruhů“).
Barvy detailů `design/tokens.json` → `color.carDetail`:
- `mini` – kabina −0,55…0,35 hl (krátká kapota i záď).
- `sedan` – kabina −0,45…0,25 hl.
- `kombi` – kabina −0,75…0,25 hl (střecha až k zádi), dvě střešní ližiny −0,70…0,20 hl na ±0,70 hw,
  šířka 0,06 hw (`roofRail`).
- `supersport` – kabina −0,30…0,15 hl jen ±0,70 hw, spoiler −1,00…−0,90 hl × ±0,95 hw (`spoiler`).
- `veteran` – karoserie jen ±0,80 hw, přes každé kolo blatník 0,32 hl × 0,30 hw na vnější straně
  (`fender`), kabina −0,40…0,15 hl.
- `offroad` – kabina −0,60…0,30 hl, rezerva na zádi: kruh o poloměru 0,45 hw se středem −0,98 hl
  (`spare`).
- `van` – jen přední sklo 0,62…0,85 hl, zbytek střechy −0,98…0,55 hl jako nákladový prostor
  (lak + `cargoRoof`).
- `limo` – kabina −0,55…0,35 hl, dvě příčky ve skle na −0,25 a 0,05 hl, šířka 0,04 hl (`limoPillar`).
- `bus` – bez kabiny: střecha v laku, přední sklo 0,92…1,00 hl, dvě klimatizace −0,30…−0,10 hl a
  0,20…0,40 hl × ±0,40 hw (`busRoofUnit`); kola na −0,70 a 0,60 hl.
- `special` podle délky: ≥ 5 m food truck (jako `van`, na pravém boku markýza −0,60…0,30 hl, y
  −1,00…−0,80 hw, pruhy po 0,15 hl střídavě `awningA` a `awningB`); 2,8–5 m tříkolka (jedno přední kolo
  uprostřed na 0,75 hl, karoserie zúžená vpředu na ±0,45 hw od 0,30 hl, kabina −0,35…0,10 hl);
  < 2,8 m rikša (tři kola jako tříkolka, plachta −0,90…0,10 hl přes celou šířku `canopy`, jezdec
  vpředu jako u `micro` kola).
- `coupe`, `hatchback`, `muscle`, `taxi`, `pickup`, `micro` beze změny.
Zaparkovaná auta stejně, bez světlometů a kuželu. Sprity z ComfyUI (plán 10: maska, lak, kola)
přijdou později a nahradí jen kreslení; rozměry a kolize zůstávají z JSON.

## Hraniční případy
- Přesednout zpátky do vlastního odstaveného auta: `board` s `owner = "player"`, `stolen = false`.
- Ukradené auto se dá znovu opustit a vzít jiné cizí: každé převzetí zvedne `thefts`.
- Garáž, když hráč řídí vlastní auto a vybere to samé: nepovoleno (nic se neděje).
- Balíček bez spotu `garage`: tlačítko Garáž se neukáže, zbytek funguje.
- Respawn (tlačítko) nechává řízené auto a stav beze změny, jen přesune těleso.
