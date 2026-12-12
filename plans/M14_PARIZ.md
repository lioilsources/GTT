# M14 – Paříž (pod-plán)

Nové město, pokyn Ol1na 2026-12-11 („pridej Havanu, Pariz, Londyn a Berlin“, „a Rim“). Město
č. 4 z METROPOLE_PLAN 5.6: jízda **vpravo**, bulváry, jednotná výška střech, kruhové objezdy
a hvězdicové křižovatky (Étoile); místní vozidla „kachna“ a skútr; prověří hustou blokovou
zástavbu a kruhové objezdy. Rozsah jako Hongkong (`plans/M11_HONGKONG.md`) a Istanbul
(`plans/M9_ISTANBUL.md`). Souběžně přibývají další města v jiných sessions; M14 má paritu
**F-181** a styl **J**.

**Cíl:** jezdit od Trocadéra a Eiffelovy věže přes Étoile a Champs-Élysées na Concorde, podél
Seiny kolem Louvru na ostrovy Cité a Saint-Louis, Marais až na Bastilu, Latinskou čtvrť
a Saint-Germain k Lucemburské zahradě, přes Opéru a Pigalle nahoru na Montmartre k Sacré-Cœur,
ve vlastním stylu, se všemi funkcemi ostatních měst, s terénem, vodou a zelení (M5) a pasem
s 25 pohlednicemi. iPad 6. gen. musí zůstat hratelný (`specs/quality.md`).

Platí plány 00–07 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Paříž** (`content/cities/paris/`): oblast X1, 25 hero památek s pohlednicí, spoty pro
   obecné minihry (hry z katalogu bez městských omezení a bez kvízu), garáž, 2 budky, 12 vstupů
   do metra, 8 fotomíst, 4 občerstvení, 3 suvenýry, bar (Saint-Germain). Celá pipeline M5 (výšky,
   voda, zeleň, stromy, štěrbiny), Seina jako řeka, Montmartre do kopce (uličky přes
   `road_keep_names`). `citypack validate paris` projde, balíček je v `packs.lock`; hlídá se
   velikost (X10).
2. **Paříž v klientech** (parita F-181): registrace města (`CityId`), F bundluje balíček
   (`bundle_cities`), W ho stahuje jako ostatní; paleta `color.city.paris`, přepínače stylu po
   městech; soak přepínání všech měst.
3. **Styl J – pařížský akvarel / Haussmann** (`specs/style.md`): krémový vápenec fasád, modrošedé
   zinkové a břidlicové střechy, kaštanová zeleň parků, šedozelená Seina, teplý šedý asfalt,
   zlacené akcenty památek. V1 = paleta; vlastní efekt (akvarelové rozpití okrajů, zrno papíru) až
   se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image):** style check J, 25 pohlednic
   `assets/postcards/paris/<id>.png`, textury `assets/cities/paris/`, fotomísta
   `assets/photos/paris/`, suvenýry, portréty NPC `assets/npc/paris/`, sprity místních aut.
   Bez čitelného textu, log, vlajek a politických symbolů (ani nápis Moulin Rouge).
5. **Místní vozidla** (`content/cars/`): fiktivní „kachna“ (malé auto s plátěnou střechou)
   a skútr, oba bez značky (R10). Do té doby v Paříži parkuje 12 obecných aut (`tags` obsahuje
   `paris`).
6. **Místní minihry** z katalogu METROPOLE_PLAN 9.4 (č. 77–79). Rozhodnutí Ol1na 2026-12-12: do 0.5.0
   jde **Pétanque** (flick, `specs/minigames/petanque.md`, parita F-193, spot Place Dauphine). 421
   (barová kostková hra, dice) a Závod číšníků (service, podnos v běhu) zůstávají jako nápady.
7. **Pařížské skity a pas** (`content/npc/skits/*`, `city: paris`), portréty z bodu 4; titulky
   pohlednic francouzsky v obou jazycích (`specs/passport.md`).
8. **Rádio:** `content/radio/jokes.fr.yaml` (lidové francouzské vtipy, převyprávěné), namluvení
   offline na SPARKu (`tools/radio/voice.py`), francouzsky.
9. **Spolu:** místnost Paříže (seznam měst generuje `metro gen` do `server/coop`), nasazení serveru
   na JODA.

## Akceptace

- `citypack validate paris` projde a balíček má nejvýš 40 MB (cíl pod 12 MB).
- 60 fps v Paříži na obou referenčních telefonech na Champs-Élysées a v Marais;
  iPad 6. gen. hratelný na Q0 (`specs/quality.md` v2).
- Přepnutí všech měst 10× bez pádu.
- 25 pohlednic Paříže v pasu, žádná bez obrázku.
- Matice parity pro rozsah M14 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Volba |
|---|---|---|
| X1 | Rozsah mapy | Trocadéro a Champ de Mars s Eiffelovou věží, Étoile a Champs-Élysées, Concorde, Tuileries a Louvre, Île de la Cité a Île Saint-Louis, Marais po Bastilu, Latinská čtvrť, Saint-Germain a Lucemburská zahrada, Invalidovna, Opéra, Pigalle a Montmartre (Sacré-Cœur); asi 25 km². La Défense, Montparnasse, Belleville a Bois de Boulogne až v rozšíření |
| X2 | Start | dolní Champs-Élysées u Concorde, směr Arc de Triomphe |
| X3 | Styl | J – pařížský akvarel / Haussmann (jiný než A, C, E, F, G, H) |
| X4 | Výšky budov | Overture, default 20 m (haussmannovské bloky o šesti až sedmi podlažích); terén AWS Terrain Tiles (povrchový model, krok `clean`), převýšení z `tuning.yaml` |
| X5 | Jména podniků | fiktivní (R10); památky, kostely, muzea, mosty a zahrady skutečným jménem; Moulin Rouge jen jako historické místo podle jména, bez loga |
| X6 | Jména ulic | francouzsky z Overture (`name_langs: [fr]`); titulky pohlednic francouzsky v obou jazycích |
| X7 | Citlivá místa | žádné vlajky ani politické symboly; Hôtel de Ville a Invalidovna jako historické stavby (náměstí, kupole), ne jako úřady; hrob Neznámého vojína pod Vítězným obloukem se nezmiňuje |
| X8 | Místní minihry | rozhodnuto 2026-12-12: Pétanque (F-193); 421 a Závod číšníků zatím ne (katalog 9.4 č. 77–79) |
| X9 | Lodě po Seině | bez trajektu: říční kyvadlová loď nevozí auta a mosty jsou blízko sebe (`specs/travel.md` v2 je přesun přes velkou vodu); lodě jako kulisa jen pokud je dá `ferries.pb` |
| X10 | Hustota a velikost | strop 40 MB, cíl pod 12 MB; při překročení se zúží oblast (nejdřív okraje u Saint-Lazare a République) |

## Stav (2026-12-11)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #625 | čeká na Ol1na (balíček v packs.lock, validate projde) |
| 2 klienti | #626 #627 #628 #629 | čeká na Ol1na (parita done ve W i F) |
| 3 styl J | – | čeká (paleta připravená) |
| 4 grafika | – | čeká |
| 5 auta | #682, #692, #693 | čeká na Ol1na (Canette 4 a Moineau 50; parita F-196 done) |
| 6 minihry | #670, #676, #677 | pétanque v obou klientech (F-193), čeká na zahrání |
| 7 skity | – | čeká |
| 8 rádio | – | čeká |
| 9 Spolu | – | čeká |
