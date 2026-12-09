# M10 – Rio de Janeiro (pod-plán)

Šesté město, pokyn Ol1na 2026-12-07 („pridej Rio a Hongkong, nezastavuj“). Město č. 9
z METROPOLE_PLAN 5.6: jízda vpravo, pláže, kopce, favely, socha nad městem; místní vozidla
„brouk“, kombi a moto-taxi; prověří terén a nepravidelnou zástavbu. Rozsah jako Istanbul
(`plans/M9_ISTANBUL.md`) a s ním vše, co zdědil z Moskvy (`plans/M6_MOSKVA.md`): portréty po
městech, fotomísta, suvenýry, rádio s vtipy, Spolu, 3D památky. Souběžně běží M11 Hongkong;
Rio má paritu F-120 až F-139 a styl G.

**Cíl:** jezdit po Centru, Lapě a Santa Terese, po Aterru do Botafoga a Urky, tunelem do Copacabany,
po pobřeží do Ipanemy, kolem laguny k Botanické zahradě a serpentinami na Corcovado, ve vlastním
stylu, se všemi funkcemi ostatních měst, s terénem, vodou a zelení (M5) a pasem s 25 pohlednicemi.
Zvláštností Ria jsou strmé kopce: auto musí vyjet Santa Teresu i silnici na Corcovado.

Platí plány 00–07 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Rio** (`content/cities/rio/`): oblast X1, 25 hero památek s pohlednicí, spoty pro
   obecné minihry (14 her z katalogu bez městských omezení a bez kvízu), garáž, 2 budky,
   12 vstupů do metra, 8 fotomíst, 4 občerstvení, 3 suvenýry, bar. Celá pipeline M5 (výšky, voda,
   zeleň, stromy, štěrbiny), záliv Guanabara a Atlantik jako moře, Rodrigo de Freitas jako jezero,
   tunely (Túnel Novo, Rebouças, Santa Bárbara) ve vrstvách. `citypack validate rio` projde,
   balíček je v `packs.lock` a v `bundle_cities`.
2. **Rio v klientech** (parita F-120): registrace města (`CityId`), F bundluje balíček,
   W ho stahuje jako ostatní; paleta `color.city.rio`, přepínače stylu po městech, soak šesti měst.
3. **Styl G – tropický plakát** (`specs/style.md`): bílé vápno a písek, oceánská tyrkysová,
   tmavá zeleň Mata Atlântica, korál západu slunce, pastelové fasády (žlutá, růžová, nebeská),
   terakotové střechy; plné ploché výplně, vržené stíny a zebry. V1 = paleta; vlastní efekt
   (vlnitá dlažba promenády jako vzor) až se specifikací a style checkem – vlastní vzor, ne
   kopie skutečné promenády.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image):** style check G, 25 pohlednic
   `assets/postcards/rio/<id>.png`, textury `assets/cities/rio/`, fotomísta `assets/photos/rio/`,
   suvenýry, portréty NPC `assets/npc/rio/`, sprity místních aut. Bez čitelného textu, log, vlajek,
   klubových barev a dresů; socha na Corcovadu na pohlednici jen jako malá silueta na vrcholu (X7, pohlednice zůstává hora).
5. **Místní vozidla** (`content/cars/`): fiktivní „brouk“ `mini_tatu` (Tatu 1300), dodávka
   `van_jangada` (Jangada Lotação, kombi) a moto-taxi `spec_mototaxi` (Moto Morro). Do té doby
   v Riu parkuje 12 obecných aut (`tags` obsahuje `rio`).
6. **Místní minihry** z katalogu METROPOLE_PLAN 9.4 (č. 95–97): Futevôlei `futevolei` (sport,
   nohejbal na pláži, staví na `nohejbal`), Knoflíkový fotbal `botao` (flick), Souboj draků `pipa`
   (arcade, přeřízni soupeři šňůru). Každá: spec, vektory, W, F, spot v balíčku.
7. **Skity a pas** (`content/npc/skits/*`, `city: rio`), portréty z bodu 4. Místní příchuť jen
   místa, jídlo, pláž a doprava; favely s respektem jako čtvrti, kde se žije, žádná kriminalita,
   drogy ani policejní razie.
8. **Rádio:** `content/radio/jokes.pt.yaml` (brazilské lidové vtipy o Pedru Malasartesovi,
   převyprávěné, brazilská portugalština), namluvení offline na SPARKu (`tools/radio/voice.py`).
9. **Spolu:** místnost Ria (seznam měst generuje `metro gen` do `server/coop`), nasazení serveru
   na JODA (`docker compose`, jako u Istanbulu).
10. **3D památky** (`content/cities/rio/models.yaml`, specs/models.md): ruční parametrické modely
    jako v Moskvě a Istanbulu (Metropolitní katedrála, Candelária, Městské divadlo, Lapské oblouky,
    Kostel Glória, Pevnost Copacabana; volitelně Muzeum zítřka). Socha na Corcovadu jako vzdálená silueta (X7, specs/models.md v10).
11. **Strmé kopce** (zvláštnost Ria, samostatná fáze po základu města, specs/terrain.md):
    Santa Teresa (Ladeira de Santa Teresa, Rua Almirante Alexandrino), Cosme Velho a silnice
    Paineiras – Corcovado až k horní stanici. Silnice drží terén bez výjimek nad tolerance
    `validate_terrain`, auto vyjede nejprudší úsek s plným plynem a nesjede z kopce v klidu
    (scénáře a ověřovací trasy jako Praha L-S1), serpentiny bez děr mezi hranami. Lanovka na
    Cukrovou homoli není přesun, jen kulisa (X9).

## Akceptace

- `citypack validate rio` projde a balíček má nejvýš 40 MB (cíl pod 8 MB).
- 60 fps v Riu na obou referenčních telefonech na Avenida Atlântica a v Santa Terese.
- Přepnutí NYC → Praha → Tokio → Moskva → Istanbul → Rio → NYC 10× bez pádu.
- 25 pohlednic Ria v pasu, žádná bez obrázku.
- Auto vyjede z Cosme Velho na Corcovado a z Lapy do Santa Teresy bez zaseknutí.
- Matice parity pro rozsah M10 zelená.

## Identifikátory (pevné, aby grafika a balíček běžely souběžně)

- Hero památky (25): `corcovado_summit`, `sugarloaf`, `copacabana_beach`, `ipanema_beach`,
  `copacabana_fort`, `lapa_arches`, `santa_teresa`, `municipal_theatre`, `metropolitan_cathedral`,
  `candelaria_church`, `museum_of_tomorrow`, `praca_maua`, `national_library`, `paco_imperial`,
  `flamengo_park`, `gloria_church`, `catete_palace`, `botafogo_cove`, `urca_wall`, `lagoa`,
  `botanical_garden`, `parque_lage`, `dona_marta_lookout`, `arpoador`, `sambadrome`.
- Fotomísta (8): `photo_sugarloaf_botafogo`, `photo_corcovado_lagoa`, `photo_copacabana_leme`,
  `photo_ipanema_arpoador`, `photo_lapa_arches`, `photo_santa_teresa_tram`,
  `photo_dona_marta_city`, `photo_flamengo_sugarloaf`.
- Občerstvení (4): `food_acai_ipanema`, `food_coco_copacabana`, `food_pastel_lapa`,
  `food_biscoito_leme`; suvenýry (3): `souvenir_santa_teresa`, `souvenir_ipanema_fair`,
  `souvenir_copacabana`; bar `bar_lapa`; garáž `botafogo_garage`.
- Auta: `mini_tatu`, `van_jangada`, `spec_mototaxi`. Minihry: `futevolei`, `botao`, `pipa`.
- Parita: F-120 klienti, F-121 auta, F-122 futevôlei, F-123 knoflíkový fotbal, F-124 souboj draků,
  F-125 kopce (jen když bod 11 potřebuje kód klientů), F-126 až F-139 rezerva.

## Volby (potvrzeno Ol1nem 2026-12-09)

| # | Otázka | Volba | Ol1n |
|---|---|---|---|
| X1 | Rozsah mapy | Centro (Praça Mauá, Candelária, Praça XV, Cinelândia, Sambódromo), Lapa, Santa Teresa, Glória, Catete, Flamengo s Aterrem, Laranjeiras, Cosme Velho, silnice Paineiras – Corcovado, Botafogo, Urca s Praia Vermelha, Leme, Copacabana, Arpoador, Ipanema, Lagoa, Jardim Botânico, Humaitá; Leblon, Gávea, Rocinha, Vidigal, Barra, Niterói a most Rio–Niterói až v rozšíření | potvrzeno 2026-12-09 |
| X2 | Start | Avenida Atlântica v Leme, směr Copacabana podél pláže | potvrzeno 2026-12-09 |
| X3 | Styl | G – tropický plakát (jiný než A, C, D, E, F; H má Hongkong) | potvrzeno 2026-12-09 |
| X4 | Výšky budov | Overture, default 9 m (nízká a nepravidelná zástavba svahů); terén AWS Terrain Tiles (povrchový model, krok `clean`) | potvrzeno 2026-12-09 |
| X5 | Jména podniků | fiktivní (R10); veřejné stavby, pláže a památky skutečným jménem | potvrzeno 2026-12-09 |
| X6 | Jména ulic | portugalsky z Overture (ã, ç, é renderují systémová písma); titulky pohlednic anglicky jako v ostatních městech | potvrzeno 2026-12-09 |
| X7 | Socha na Corcovadu | památka se jmenuje podle hory (`Corcovado`); socha Krista Spasitele jako věrná silueta jen v dálce: dominanta viditelná z města (rozpažené paže, podstavec, jednobarevný mastek, málo detailů), bez detailu zblízka; pohlednice zůstává hora (specs/models.md v10 „Vzdálená silueta“). Brazilský zákon 9.610/98 čl. 48 vyobrazení díla na veřejném místě dovoluje, arcidiecéze ale licencování uplatňuje, proto jen v dálce | změněno 2026-12-09: „Skutečná, ale jen v dálce“ (dřív obecná silueta jen na pohlednici, bez 3D) |
| X8 | Favely | čtvrti jako ostatní (nepravidelná zástavba z Overture, barevné fasády), skity a pohlednice bez kriminality, zbraní, drog a policie; vyhlídka Dona Marta jako hero | potvrzeno 2026-12-09 |
| X9 | Lanovka na Cukrovou homoli | lanovka jako kulisa teď: lana a jezdící kabinky na trase Praia Vermelha → Morro da Urca → Pão de Açúcar, bez nástupu a bez přesunu (specs/models.md v10 „Lanovka“); Cukrová homole je dál pohlednice u dolní stanice Praia Vermelha | změněno 2026-12-09: „Kulisa teď“ (dřív až v rozšíření) |
| X10 | Místní minihry | Futevôlei, Knoflíkový fotbal, Souboj draků (katalog 9.4 č. 95–97) | potvrzeno 2026-12-09 (všechny tři) |
| X11 | Tramvaj Santa Teresa | jen pokud ji `specs/trams.md` vezme z dat sama; jinak kulisa až v rozšíření | potvrzeno 2026-12-09 |
| X12 | Kluby a fotbal | knoflíkový fotbal s fiktivními barvami týmů, žádné skutečné kluby ani dresy | potvrzeno 2026-12-09 |

**Rozhodnutí Ol1na 2026-12-09:** X1–X6, X8, X10 (všechny tři hry), X11 a X12 potvrzeny, X7 a X9
změněny (viz tabulka); skity Ria schváleny (bez DRAFT); obtížnost NPC v minihrách zůstává výchozí,
Ol1n ji doladí po jednotlivých hrách po zahrání.

## Stav (2026-12-07)

Stav bodů vede `plans/progress.yaml` (M10-S1 až M10-S10, M10-A1 až M10-A5).

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #538, #575 | `pack-rio-0ffa415e2ada` (52 spotů, 6 modelů, archiv 6,9 MB), validate projde; čeká na Ol1na |
| 2 klienti | W #547, F #548 | čeká na Ol1na (parita F-120 done); F přibalí balíček s portréty Ria |
| 3 styl G | #538 (paleta v1) | paleta v1 v obou klientech; vlastní efekt (vlnitá dlažba) až se style checkem |
| 4 grafika | #519 (textury), #572 (auta), #576 (portréty NPC), #577 (pohlednice, fotomísta, suvenýry) | wip: #577 čeká na merge |
| 5 auta | #522 | čeká na Ol1na (F-121 done) |
| 6 minihry | Futevôlei a Souboj draků #521 #535 #536 #552 #555; Knoflíkový fotbal #561; spoty #575 | čeká na Ol1na (F-122 až F-124 done) |
| 7 skity | #524 | čeká na Ol1na (DRAFT texty); pas čeká na pohlednice |
| 8 rádio | #527, F #558, W #559 | čeká na Ol1na (Chatterbox Multilingual, MIT) |
| 9 Spolu | #538, server na JODA | čeká na Ol1na (/v1/cities má rio) |
| 10 3D památky | #557, #575 | čeká na Ol1na (6 modelů v balíčku) |
| 12 socha Krista (X7) a lanovka (X9) | #594, W #598, F #599 | čeká na Ol1na (models.md v10, balíček `pack-rio-7b108ca15de0`, F-126 a F-127) |
| 11 kopce | #546, #547, #548, #556 | čeká na Ol1na (rioHills test, climb_33, hold_33) |

Zbývá: grafika (bod 4) a F přibalení balíčku s portréty, 60 fps na telefonech (A2), Ol1novo
vyzkoušení na telefonu.
