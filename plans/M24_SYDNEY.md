# M24 – Sydney (pod-plán)

Další město, pokyn Ol1na 2026-12-17 („Přidej Bombaj, Mexico City, Miami, Sydney, Soul, Káhira
a Bangkok“). Sydney z lavičky náhradníků METROPOLE_PLAN 5.6: jízda **vlevo** (jako Londýn
a Tokio), metrické jednotky, členitý přístav Port Jackson, Harbour Bridge a Opera, pískovcové
domy v The Rocks, mrakodrapy CBD a zelené trajekty z Circular Quay. Rozsah jako Buenos Aires
(`plans/M20_BUENOS_AIRES.md`), levostranný provoz a lodě jako rychlý přesun z Londýna
(`plans/M15_LONDYN.md`). M24 má paritu **F-213** a styl **T**.

**Cíl:** jezdit po George Street z Circular Quay přes CBD k Town Hall a Central, přes The Rocks
na Harbour Bridge a do North Sydney, podél Royal Botanic Garden k Opeře a Mrs Macquarie's
Chair, kolem Hyde Parku a St Mary's do Surry Hills, přes Darling Harbour a Pyrmont Bridge do
Barangaroo, ve vlastním stylu, se všemi funkcemi ostatních měst, s terénem, vodou a zelení (M5),
pasem s 25 pohlednicemi a trajekty po přístavu i stanicemi vlaků a metra jako rychlým přesunem.
iPad 6. gen. musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–09 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity). Sydney bude
placený balíček (`docs/city-purchases.md`).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Sydney** (`content/cities/sydney/`): oblast X1, 25 hero památek s pohlednicí, spoty
   pro obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky,
   12 vstupů do vlaků a metra (jen jména stanic), 8 fotomíst, 4 občerstvení, 3 suvenýry, bar
   (pub v The Rocks), 5 přístavišť trajektů (X9). Celá pipeline M5 (výšky, voda, zeleň, stromy,
   štěrbiny), přístav jako moře, Harbour Bridge a Anzac Bridge jako mosty. Levostranný provoz
   (`drive_side: left`). `citypack validate sydney` projde, balíček je v `packs.lock`; hlídá se
   velikost (X11).
   Návrh 25 památek (upřesní se podle dat a X7): Harbour Bridge, Opera (X7), Circular Quay, The Rocks, Observatory Hill, Royal Botanic Garden, Mrs Macquarie's Chair, Art Gallery of NSW, katedrála St Mary's, Hyde Park s Archibaldovou fontánou, Queen Victoria Building, Town Hall, katedrála St Andrew's, věž Sydney, nádraží Central, Darling Harbour, Pyrmont Bridge, Chinese Garden of Friendship, námořní muzeum, Barangaroo Reserve, Customs House, Museum of Contemporary Art, rybí trh v Pyrmontu, Anzac Bridge, Finger Wharf ve Woolloomooloo.
2. **Sydney v klientech** (parita F-213): registrace města (`CityId`), F balíček nabízí ke
   stažení (`specs/cities.md`), W ho stahuje jako ostatní; paleta `color.city.sydney`, přepínače
   stylu po městech; soak přepínání všech měst.
3. **Styl T – pískovec a přístav** (`specs/style.md`): medově žlutý sydneyský pískovec,
   terakotové střechy federačních domů, temně modrý přístav, šedozelená blahovičníků, bílé
   plachty Opery, zelená a zlatá trajektů jako akcenty, ostré jižní světlo; plné ploché výplně,
   vržené stíny a zebry. Oproti M (Řím) chladnější modrá voda a žlutší kámen místo terakoty
   a travertinu. Bez napodobování domorodého umění. V1 = paleta; vlastní efekt (třpyt přístavu)
   až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image, ne FLUX):** style check T,
   25 pohlednic `assets/postcards/sydney/<id>.png`, textury `assets/cities/sydney/`, fotomísta
   `assets/photos/sydney/`, suvenýry, portréty NPC `assets/npc/sydney/`, sprity místních aut.
   Bez čitelného textu, log, vlajek, politických symbolů a domorodých motivů. Pohlednice Opery
   jen po rozhodnutí Ol1na (X7).
5. **Místní vozidla** (`content/cars/`): fiktivní ute (sedan s korbou), modrobílý městský autobus
   a taxi s pruhem. Do té doby v Sydney parkuje 12 obecných aut (`tags` obsahuje `sydney`).
6. **Místní minihry** (X8, **nápady, rozhodne Ol1n**): kriket na dvorku (sport, pálka a míček
   o popelnici; výchozí kandidát), surfařská záchrana (drive/arcade, doplav pro tonoucího mezi
   vlnami) a závod trajektů (rhythm, přistání u mola do rytmu). Bumerang a didgeridoo ne
   (domorodá kultura). Nic se nestaví, dokud Ol1n nevybere.
7. **Sydneyské skity a pas** (`content/npc/skits/*`, `city: sydney`), portréty z bodu 4; titulky
   pohlednic anglicky v obou jazycích.
8. **Rádio:** `content/radio/jokes.sydney.yaml` (lidové australské vtipy a anekdoty, převyprávěné,
   bez politiky), namluvení offline na SPARKu (`tools/radio/voice.py`), anglicky s australským
   přízvukem, pokud ho model umí.
9. **Spolu:** místnost Sydney (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.

## Akceptace

- `citypack validate sydney` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Sydney na obou referenčních telefonech na George Street a v Darling Harbour;
  iPad 6. gen. hratelný na Q0 (`specs/quality.md` v2).
- Jízda vlevo; přepnutí všech měst 10× bez pádu.
- 25 pohlednic Sydney v pasu, žádná bez obrázku.
- Matice parity pro rozsah M24 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | The Rocks a Circular Quay, Bennelong Point s Operou, Royal Botanic Garden a Domain s Mrs Macquarie's Chair, CBD, Hyde Park, Darling Harbour, Barangaroo, Pyrmont a Ultimo, Haymarket s čínskou čtvrtí, Surry Hills, Woolloomooloo a Potts Point, přes Harbour Bridge Milsons Point, Kirribilli a North Sydney; asi 32 km² včetně přístavu. Bondi, Manly a Taronga až v rozšíření |
| X2 | Start | George Street u Circular Quay směr jih do CBD |
| X3 | Styl | T – pískovec a přístav (jiný než A–S) |
| X4 | Výšky budov | Overture, default 15 m (viktoriánské řadovky, věže CBD z Overture); terén AWS Terrain Tiles (povrchový model, krok `clean`), pískovcové útesy přístavu |
| X5 | Jména podniků | fiktivní (R10); kostely, muzea, parky, mosty, tržnice a Opera skutečným jménem; zábavní park v Milsons Point jen jako „zábavní park“ bez brány s tváří; bez kasina, bank a obchodních domů |
| X6 | Jména ulic | anglicky z Overture (`name_langs: [en]`); titulky pohlednic anglicky v obou jazycích |
| X7 | Citlivá místa | bez Kirribilli House, Admiralty House, Government House a parlamentu NSW jako památek; bez námořní základny Garden Island; Opera má ochrannou známku na svůj obraz (komerční použití chce svolení správce): **rozhodne Ol1n**, zda bude pohlednicí, výchozí je budova ve hře bez pohlednice; žádné vlajky ani domorodé motivy |
| X8 | Místní minihry | otevřené, rozhodne Ol1n; výchozí kandidát kriket na dvorku, dál surfařská záchrana a závod trajektů |
| X9 | Rychlý přesun | trajekt jako v Londýně a Istanbulu (`specs/travel.md` v2): přístaviště Circular Quay, Barangaroo, Pyrmont Bay, Milsons Point a McMahons Point jako `kind: ferry`, ve hře „přístavní trajekt“ bez dopravce (R10); stanice vlaků a metra (`kind: subway`, jen jméno stanice), taxi ano |
| X10 | Voda | Port Jackson a Darling Harbour jako moře (`sea`) podle dat Overture, rybníky v Hyde Parku a zahradě jako voda; Royal Botanic Garden a Domain jako zeleň |
| X11 | Hustota a velikost | strop velikosti balíčku 40 MB, cíl pod 12 MB |
| X12 | Jazyk rádia | angličtina (`en`, australská) |

## Stav (2026-12-18)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | shared/sydney-pack, shared/sydney-gadigal, shared/kriket-done | hotovo (pack-sydney-c1b0845af602 se spotem kriketu, dříve 1a078be8e108, 2,7 MB, validate projde; oblast 27 km², převýšení terénu 1,0; Opera jako budova bez pohlednice a stanice Gadigal podle rozhodnutí 2026-12-18; Harbour Bridge 49 m ověřen) |
| 2 klienti | #751 #753 #755 | čeká na Ol1na (parita done ve W i F; placený balíček ke stažení city-sydney-90430b102e2b, se spotem kriketu) |
| 3 styl T | shared/sydney-clients | paleta V1 (`color.city.sydney`, `specs/style.md`); vlastní efekt čeká na style check |
| 4 grafika | – | čeká |
| 5 auta | – | čeká |
| 6 minihry | #767, web/kriket, flutter/kriket, shared/kriket-done | kriket na dvorku hotový v obou klientech (F-223); spot `domain_kriket` (The Domain) v balíčku c1b0845af602 |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |

## Rozhodnutí Ol1n 2026-12-18 („1 ano 2 ano 3 b 4 ano 5 c 6 ano 7 ano 8 ano 9 ano 10 ano 11 ano“)

- X8: místní minihra **kriket na dvorku**.
- X7: Opera je ve hře jako budova, bez pohlednice.
- X7: stanice metra Gadigal zůstává pod oficiálním jménem (vrací se do balíčku).
