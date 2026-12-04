# M9 – Istanbul (pod-plán)

Páté město, pokyn Ol1na 2026-12-04 („pokracuj Istanbul, nezastavuj, kompletni features jako
v ostatnich existujicich mestech“). Město č. 7 z METROPOLE_PLAN 5.6: jízda vpravo, dva kontinenty,
Bospor, trajekty, bazar; místní vozidla dolmuš a starý sedan; prověří „velká voda, trajekt jako
přesun“. Rozsah jako Moskva (`plans/M6_MOSKVA.md`) a vše, co ostatní města mají od té doby
(portréty po městech, fotomísta, suvenýry, rádio s vtipy, Spolu, 3D památky).

**Cíl:** jezdit po historickém poloostrově, Beyoğlu a Beşiktaşi, přes Bosporský most do Asie
a po asijském břehu do Üsküdaru a Kadıköy, ve vlastním stylu, se všemi funkcemi ostatních měst,
s terénem, vodou a zelení (M5), pasem s 25 pohlednicemi a trajekty přes Bospor jako rychlým přesunem.

Platí plány 00–07 a jejich uzavřená rozhodnutí: R7, R8, R9 (žádné LLM za běhu), R10 (fiktivní auta
a podniky, žádné značky), DUALSTACK (sdílená vrstva, pak W a F, matice parity).

## Rozsah (každý bod samostatná feature, v tomto pořadí)

1. **Balíček Istanbul** (`content/cities/istanbul/`): oblast X1, 25 hero památek s pohlednicí, spoty
   pro obecné minihry (14 her z katalogu bez městských omezení a bez kvízu), garáž, 2 budky,
   12 vstupů do metra, 8 fotomíst, 4 občerstvení, 3 suvenýry, bar. Celá pipeline M5 (výšky, voda,
   zeleň, stromy, štěrbiny), Bosporský most s výškou mostovky 64 m. `citypack validate istanbul`
   projde, balíček je v `packs.lock`.
2. **Istanbul v klientech** (parita F-100): registrace města (`CityId`), F bundluje balíček,
   W ho stahuje jako ostatní; paleta `color.city.istanbul`, přepínače stylu po městech.
3. **Styl F – íznická dlaždice a miniatura** (`specs/style.md`): slonovinový papír, kobalt, tyrkys,
   korálová červeň, šalvěj, zlatý okr, terakotové střechy; plné ploché výplně, vržené stíny a zebry.
   V1 = paleta; vlastní efekt (ornament, zlacené okraje) až se specifikací a style checkem.
4. **Grafika (ComfyUI na SPARKu přes `sparkctl`, Qwen-Image):** style check F, 25 pohlednic
   `assets/postcards/istanbul/<id>.png`, textury `assets/cities/istanbul/`, fotomísta
   `assets/photos/istanbul/`, suvenýry, portréty NPC `assets/npc/istanbul/`, sprity místních aut.
   Bez čitelného textu, log, vlajek a náboženské kaligrafie.
5. **Místní vozidla** (`content/cars/`): fiktivní starý sedan, jeho taxi a dolmuš (minibus).
   Do té doby v Istanbulu parkuje 12 obecných aut (`tags` obsahuje `istanbul`).
6. **Místní minihry** z katalogu METROPOLE_PLAN 9.4 (č. 86–88): Okey (tiles), Rybaření z mostu
   (arcade, Galatský most), Chyť zmrzlinu (arcade, zmrzlinář uhýbá kornoutem).
7. **Istanbulské skity a pas** (`content/npc/skits/*`, `city: istanbul`), portréty z bodu 4.
8. **Rádio:** `content/radio/jokes.tr.yaml` (lidové vtipy o Nasreddinu Hodžovi, převyprávěné),
   namluvení offline na SPARKu (`tools/radio/voice.py`).
9. **Spolu:** místnost Istanbulu (seznam měst generuje `metro gen` do `server/coop`), nasazení
   serveru na JODA.
10. **3D památky** (`content/cities/istanbul/models.yaml`, specs/models.md): ruční parametrické
    modely jako v Moskvě (Hagia Sofia, Modrá mešita, Galatská věž, Süleymaniye, Nová mešita,
    Dívčí věž) – otevřený úřední 3D model se licencí neověřil.
11. **Trajekty přes Bospor jako přesun** (samostatná fáze po základu města, specs/ferry.md):
    přístaviště jako spoty `kind: ferry`, odemknou se návštěvou, přesun za poplatek mezi
    přístavišti (Eminönü, Karaköy, Kabataş, Beşiktaş, Üsküdar, Kadıköy); lodě jako kulisa na
    trasách (Prompts/03 „Lodě“).

## Akceptace

- `citypack validate istanbul` projde a balíček má nejvýš 40 MB (cíl pod 5 MB).
- 60 fps v Istanbulu na obou referenčních telefonech na İstiklalu a na Bosporském mostě.
- Přepnutí NYC → Praha → Tokio → Moskva → Istanbul → NYC 10× bez pádu.
- 25 pohlednic Istanbulu v pasu, žádná bez obrázku.
- Matice parity pro rozsah M9 zelená.

## Výchozí volby (dokud Ol1n neřekne jinak)

| # | Otázka | Default |
|---|---|---|
| X1 | Rozsah mapy | historický poloostrov (Sultanahmet, Eminönü, Beyazıt, Fatih, Aksaray, Yenikapı), Zlatý roh s Galatským a Atatürkovým mostem, Karaköy, Galata, Beyoğlu, Taksim, Kabataş, Beşiktaş, Ortaköy, Bosporský most s nájezdy, asijský břeh Beylerbeyi – Kuzguncuk – Üsküdar – Harem – Kadıköy; most Fatiha Sultana Mehmeda, Princovy ostrovy a Eurasijský tunel až v rozšíření |
| X2 | Start | Galatský most od Karaköy, směr Eminönü a Nová mešita |
| X3 | Styl | F – íznická dlaždice a miniatura (jiný než A, C, D, E) |
| X4 | Výšky budov | Overture, default 15 m; terén AWS Terrain Tiles (povrchový model, krok `clean`) |
| X5 | Jména podniků | fiktivní (R10); veřejné stavby a památky skutečným jménem |
| X6 | Jména ulic | turecky latinkou z Overture (systémová písma mají ş, ğ, ı, İ); titulky pohlednic anglicky jako v ostatních městech |
| X7 | Citlivá místa | jen historické a kulturní stavby; žádné vojenské objekty, vlajky ani kaligrafie na pohlednicích |
| X8 | Místní minihry | Okey, Rybaření z mostu, Chyť zmrzlinu (katalog 9.4 č. 86–88); výběr potvrdí Ol1n |
| X9 | Trajekt | rychlý přesun jako metro (specs/travel.md), řídit loď hráč nebude |

## Stav (2026-12-04)

| Bod | PR | Stav |
|---|---|---|
| 1 balíček | #437, #438, #444, opravy M9 kolo 2 | `pack-istanbul-39c85156409f`, validate projde |
| 2 klienti | W #446, F #447, #467 | F přibaluje balíček, portréty, pohlednice a sprity aut |
| 3 styl F | #437 (paleta) | vlastní efekt zatím ne |
| 4 grafika | #443, #451, #464, #466 | portréty, textury, sprity aut, 25 pohlednic, 8 fotomíst, 3 suvenýry |
| 5 auta | #445 | |
| 6 minihry | Okey #440, #453, #457, #458; Rybaření a Zmrzlina #439, #441, #442, #456, #459 | |
| 7 skity | #449 | 20 skitů, DRAFT |
| 8 rádio | #450, #454, #455 | Chatterbox Multilingual (MIT) |
| 9 Spolu | #437 + nasazení na JODA | místnost Istanbulu živě |
| 10 3D památky | #448 | 5 modelů |
| 11 trajekty | #452, #460, #461, #465 | specs/travel.md v2 |

**Opraveno v kole 2 (2026-12-04, specs/terrain.md v5, nature.md v2, citypack.md v7):**
- Bosporský most: nájezd z asijské země se u břehu rozdělí (nájezd 336 m + mostovka 2,1 km ve
  vrstvě 1), nad úžinou už auto nejede ve vrstvě 0; pozemní polovina nájezdu ořezává budovy
  (strojový půdorys pod nájezdem zastavil auto u zábradlí). `deck_height_m` je skutečná výška,
  převýší se: mostovka nad úžinou 90 → 128 herních m (HUD 45 → 64 m; výš od asijského portálu
  nepustí `bridge.max_grade`). Výjimka `noRail` v `web/test/bridges.test.ts` pryč.
- Nadjezd Haydarpaşa: pozemní hrana k patě nadjezdu ležela 1–2,3 m pod terénem, který u paty
  vlastnila o 10 m vyšší Tıbbiye Caddesi; `elevated_flag` ji teď (`buried_m`) dělá mostem, auto
  jede po profilu. Výjimka `KNOWN` v testu pryč.
- Pás chráněného území u Haydarpaşa a Yenikapı: mořská zóna (`protected` z víc než poloviny ve
  vodě) už není zeleň.
- Lodě po trasách trajektů: `ferries.pb` (54 tras), kulisa ve W a F (parita F-106, klientské PR po shared).
- Tolerance terénu ve validate jsou per-city (`city.yaml` `validate_terrain`), `tuning.yaml` má
  zase přísné výchozí hodnoty.

**Známé:**
- Ostatní balíčky (NYC, Praha, Tokio) s novým kódem lokálně projdou `validate` i všemi testy mostů
  (70/70), ale nejsou znovu publikované: lodě (NYC 89, Tokio 17, Praha 5 linek v Overture)
  a vyšší mostovka Brooklynského mostu (39 m skutečných) přibudou při jejich příštím buildu.
