# METROPOLE_ARTERIES_PLAN.md

**Stav:** návrh nového milníku **M30 – Tepny města**. Otázky zodpovězené (kap. 13), staví se od 2026-12-31 (stav a naměřená čísla V0: `plans/M30_TEPNY.md`). Doplňuje plány 00–11; kde se liší, platí tento.
**Datum:** 2026-12-31
**Pro:** kódovací model. **OVĚŘ** = ověř v kódu nebo měřením, než na tom postavíš kód. Čísla označená „odhad“ nejsou změřená.

---

## 1. Zadání Ol1na (2026-12-31)

- „Chyběla mi rychlá jízda. Centra jsou hustá, hodně traffic.“ Jet z místa na místo po rychlých tazích, ne se motat na červenou v zácpě.
- **Centrum s památkami v klidu, potkávačka.** Závody, sjížďky a tuningové srazy na okruhu a na svižných spojkách z centra.
- Rozšířit města klidně na 200 km², všechna. Hlavní jsou silniční tepny.

## 2. Hlavní myšlenka

Hra zůstává jedna. Město má tři vrstvy a zážitek je v přechodu mezi nimi: z ucpané ulice nájezdem na okruh, prostor a rychlost, sjezd zpátky do uliček.

| Vrstva | Co v ní je | K čemu slouží |
|---|---|---|
| **Centrum** | dnešní herní oblast, plný detail, památky, chodci, minihry | poznávání a potkávání |
| **Tepna** | okruh, dálnice a rychlostní spojky s pásem okolí po stranách | rychlá jízda, závody, projížďky |
| **Ostrůvek** | malá plná oblast u tepny: vyhlídka, stadion, přístav, velké parkoviště | cíl cesty, srazy |
| **Pozadí** | zbytek rámce: jen terén, voda, zeleň a hmoty budov (dnešní vzdálený prstenec) | výhled, nejezdí se tam |

**Rámec** města má kolem 200 km², ale plný detail jen na 40–120 km². Důvod je v kap. 4.

## 3. Co je dnes v kódu (zjištěno)

| Věc | Dnes | Důsledek |
|---|---|---|
| Hranice města | `readAreaRing` čte jen vnější obrys prvního polygonu | pás kolem okruhu má uvnitř díru, dnešní formát ho nepopíše |
| Chunky | 256 m, načítá se okolí auta (`streaming`: 3 vpřed, 1 vzad a do stran) | plocha sama vykreslování nezatíží |
| Silniční síť | `graph.pb` se načítá celý; mapa v telefonu, provoz, zaparkovaná auta i GPS procházejí všechny hrany | **hlavní riziko velkých map**: paměť a doba startu |
| Velikost | Praha 30 km²: chunky 2,5 MB, síť 0,5 MB (0,9 MB rozbalená), prstenec 0,4 MB; Tokio 48 km²: 6,3 / 1,1 / 0,7 MB | asi 0,12–0,17 MB na km² plného detailu |
| Provoz | cílová rychlost aut podle třídy: dálnice 22, rychlostní 17, hlavní 14 m/s | na tepně už dnes jede rychleji, ale jen 79 a 61 km/h |
| Hráč | bez boostu 14 m/s (50 km/h) všude; s boostem běžná auta 90–125, supersporty nejvýš 132 km/h (změřeno; dřívější výpočet 170 byl špatně, brzdí je `speed_mps.top_default`) | na okruhu by hráč bez boostu brzdil provoz |
| Strop rychlosti | žádný strop 70 km/h ve hře není, ani v závodech | není co rušit, chybí jen silnice |
| Závody | uzavřené kolo nejvýš 12 km, `time_cap_s` 900 | velký okruh ani jízda z A do B se nevejdou |
| Spolu | 24 lidí v místnosti, polohy do 400 m, srazy v celou hodinu u památky, společná fotka | základ pro srazy na okruhu |
| Web | všechny balíčky měst jsou součást GitHub Pages | limit stránek je 1 GB |

## 4. Proč ne 200 km² v plném detailu

| | Plný detail | Vrstvy z kap. 2 |
|---|---|---|
| Mapa Prahy (280 km²) | asi 35 MB | asi 10 MB |
| Mapa Tokia (257 km²) | asi 45 MB | asi 22 MB |
| Web, 22 měst | 550–750 MB, blízko limitu | asi 250–300 MB |
| Silniční síť v paměti | asi 7–9× dnešek | asi 2–3× dnešek |
| Obsah | stovky km ulic bez památek a miniher | plocha roste jen tam, kde se jede |

Všechno odhad úměrou z kap. 3, bez obrázků fasád. V0 ho potvrdila: Praha 10,0 MB, Tokio 21,1 MB.

## 5. Rozhodnutí

| # | Rozhodnutí |
|---|---|
| A1 | **Jedna souvislá mapa.** Okruh není zvláštní město ani režim; z centra se na něj vyjede. |
| A2 | **Rámec asi 200 km² na město, tvar určují tepny, ne kruh.** Kde celý okruh leží dál, vede se k němu jen tepna. |
| A3 | **Centrum zůstává, jak je**, včetně památek, spotů, tratí a hustoty. Žádná dosavadní trať ani spot nezmizí. |
| A4 | Kolem tepny je pás **250 m na každou stranu** (vyjde na 2 chunky). Na okraji pásu navazuje pozadí. |
| A5 | V pásu jezdí jen tepna, nájezdy a silnice, které ji spojují s centrem a ostrůvky. Ostatní ulice končí uzavírkou jako dnes na okraji města. |
| A6 | Rychlost patří silnici: na tepně jede auto samo 100 km/h, s boostem **až 220 km/h**. V centru zůstává dnešní tempo i boost. |
| A7 | **Srazy a závody na tepnách a ostrůvcích, klid v centru.** Závody v centru zůstávají jen dosavadní. |
| A8 | Pilot jsou **Praha a Tokio najednou**, pak Ol1nova jízda na telefonu, teprve potom další města. |
| A9 | Bez značek aut, čerpacích stanic a tunerů (R10). |

## 6. Mapa a pipeline (`citypack`, specs/citypack.md nová verze)

- `content/cities/<město>/frame.geojson`: rámec. `area.geojson` zůstává a znamená centrum.
- `arteries.yaml`: seznam tepen podle jména nebo čísla silnice, spojky do centra, ostrůvky (bod, poloměr, jméno).
- Nový krok `zones_detail` z toho spočítá pro každý chunk druh `core | artery | island | far`. Chunk `far` se nepeče, kreslí ho jen prstenec.
- `roads`: v pásu drží jen tepny, nájezdy a spojky. Největší souvislá komponenta musí obsahovat centrum, všechny tepny i ostrůvky.
- `buildings`, `trees`: v pásu bez vnitrobloků a s nižším stropem stromů.
- `validate` navíc: každá tepna souvislá v obou směrech; na každý nájezd a z každého sjezdu se dá dojet; z centra ke každému ostrůvku vede cesta; na tepně není semafor.
- **Mimoúrovňové křižovatky a dlouhé tunely** jsou největší technické riziko: více vrstev nad sebou, změna vrstvy jen přes sousední hranu, tunelový komplex Blanka. OVĚŘ ve V0 na Městském okruhu a na tokijské C1 (estakády nad ulicemi, jízda vlevo).
- Terén: mosty a zářezy na dálnicích, stejná pravidla sklonu.

## 7. Klienti (F i W)

- **Síť po částech:** mapa v telefonu, zaparkovaná auta a provoz nesmí při startu ani za jízdy procházet celý graf. Rejstřík hran po chuncích, výpočty jen v okolí.
- **Prstenec blíž:** mimo pás začíná pozadí už 250 m od silnice. Přechod musí skrýt mlha, zeleň nebo protihlukové stěny. OVĚŘ v pohledu Za autem a z Kokpitu.
- **Mapa v telefonu:** celý rámec, tepny výrazně, pozadí ztlumené.
- **Vznik aut:** kruh vzniku (dnes 150–250 m) roste s rychlostí hráče. Při 220 km/h proti autu jedoucímu 90 km/h se 250 m ujede za necelé 3 s; pro 6 s výhledu je potřeba asi 520 m.
- **Načítání chunků:** 3 chunky vpřed (768 m) jsou při 220 km/h asi 12 s jízdy. OVĚŘ na slabším telefonu, jinak dohled vpřed zvětšit podle rychlosti.
- **Rozpočet:** start hry nejvýš o 20 % delší než dnešní Praha, paměť nejvýš o 30 %, čas snímku beze změny.

## 8. Rychlá jízda

- **Tempo podle silnice** (specs/drive.md nová verze): bez boostu dálnice 100, rychlostní 80, jinak 50 km/h. Přechod plynule na nájezdu.
- **Boost na tepně až 220 km/h** (61 m/s) pro nejrychlejší auta; ostatní pod tím v dnešním pořadí, aby rozdíly mezi auty zůstaly. Dnes jedou nejvýš 132 km/h, takže se mění výkon nebo odpor na tepně, ne jen strop v tabulce aut. Platí i v závodech.
- **Ovladatelnost ve 220:** citlivost řízení klesá s rychlostí, brzdná dráha a poloměry zatáček se ověří autopilotem na obou okruzích; náraz do svodidla auto zpomalí, nevyhodí z trati. Kolize OVĚŘ na průlet: za krok simulace nesmí auto přeskočit svodidlo ani jiné auto.
- **Spolu:** polohy se posílají do 400 m, dvě auta proti sobě ve 220 to ujedou za 3,3 s. OVĚŘ, jestli na tepně dosah zvětšit.
- **Provoz na tepně:** rychlejší (90 a 75 km/h), řidší, drží se vpravo (vlevo podle města), levý pruh volný na předjíždění.
- **Bez semaforů** na tepně; semafor začíná až na konci sjezdu.
- **Navigace „rychlejší“ a „kratší“:** dvě trasy s časem u každé. Dnešní GPS počítá cenu z délky a třídy, ne z času (specs/route.md nová verze + vektory).
- **Pocit rychlosti:** pohled se s rychlostí oddálí, hučí vítr, v tunelu dozvuk motoru.
- Policie na tepně podle dnešních pravidel, žádná nová honička.

## 9. Co se na tepnách dělá

1. **Zkratka** (denní úkol): dojeď z památky na ostrůvek. Vyhrává nejlepší čas, trasu si volí hráč. Tohle spojuje znalost města s rychlostí.
2. **Kolo na okruhu:** nový druh trati `ring`, jedno kolo, s provozem jako výchozí volbou. Strop času podle délky.
3. **Spojka:** otevřená trať z A do B, z centra ven nebo zpět (`dash`). Pravidla závodu dnes počítají s kolem, chce to novou verzi `specs/race.md` a vektory.
4. **Projížďka:** kolona ve Spolu, vedoucí určí trasu. Odměna za společně ujeté kilometry, ne za pořadí. Žádný cíl, jen rádio a jízda.
5. **Rekordy úseků:** nejlepší čas mezi dvěma nájezdy, měří se samo.

## 10. Tuningové srazy (Spolu)

- **Místo:** ostrůvek s velkým parkovištěm u okruhu, 12–24 stání. Aspoň jedno na město.
- **Kdy:** večer herního času a tlačítkem „Svolat sraz“. Navazuje na dnešní srazy v celou hodinu.
- **Co se tam dělá:** zaparkuješ, auta stojí v řadách se světly, kdokoli si prohlédne cizí auto (lak, polep, kola, výkon), dá palec. Večer má jedno **auto srazu** a společnou fotku do Pasu.
- **Odtud** se vyráží na projížďku nebo na kolo okruhu.
- Bez volného textu a hlasu, jen signály jako dnes. Jeden palec na auto a sraz; odměna má denní strop.
- Sám nebo offline: na srazu stojí auta počítače, ať místo není mrtvé.
- Server: nová verze protokolu, starší klienti sraz neuvidí.

## 11. Města

„Tepny“ = plocha centra a pásu 250 m kolem dálnic a rychlostních silnic uvnitř rámce. „+ hlavní“ přidává i hlavní třídy, tedy horní mez. Měřeno z OpenStreetMap 31. 12.

**Rámec nakreslený Ol1nem**

| Město | Rámec km² | Dnes | Tepny | + hlavní | Okruh |
|---|---|---|---|---|---|
| Praha | 279 | 30 | 66 | 95 | Městský celý; Pražský zčásti (62 %) |
| Bangkok | 286 | 33 | 71 | 138 | Ratchadaphisek celý; Kanchanaphisek mimo |
| Berlín | 165 | 26 | 41 | 69 | A 100 celá (není uzavřená); A 10 daleko mimo |
| Buenos Aires | 320 | 37 | 72 | 114 | General Paz z 89 % |
| Hongkong | 390, z toho 37 % voda | 29 | 92 | 117 | okruh nemá, dálnice a tunely ano |
| Řím | 138 | 25 | 37 | 63 | GRA mimo, dotáhnout tepnou |
| Soul | 261 | 25 | 78 | 150 | Naebu celý |
| Sydney | 179 | 27 | 53 | 87 | okruh nemá, dálnice ano |
| Teherán | 109 | 44 | 71 | 86 | okruh nemá, hustá síť dálnic |
| Tokio | 257 | 48 | 120 | 169 | C1 a C2 celé |

**Zbývajících 12: zatím jen kruh 200 km² kolem dnešního středu**

| Město | Dnes | Tepny | + hlavní | Poznámka |
|---|---|---|---|---|
| New York | 53 | 84 | 120 | dálnice podél řek |
| Londýn | 26 | 84 | 138 | North Circular a M25 mimo; South Circular jen zčásti |
| Paříž | 24 | 55 | 118 | Périphérique celý |
| Moskva | 31 | 31 | 86 | Sadovoje a Třetí okruh celé, jsou vedené jako hlavní třídy; MKAD mimo |
| Istanbul | 57 | 74 | 111 | O-1 celá |
| Mexiko | 28 | 69 | 128 | Circuito Interior z 85 % |
| Jakarta | 40 | 66 | 101 | vnitřní okruh, data v OSM neúplná |
| Káhira | 50 | 96 | 118 | Ring Road většinou mimo |
| Miami | 38 | 56 | 74 | polovina rámce voda |
| Rio | 55 | 64 | 73 | skoro polovina voda |
| Havana | 25 | 37 | 64 | málo tepen, 44 % voda |
| Bombaj | 42 | 50 | 57 | 75 % voda, rámec posunout na sever |

U Havany, Bombaje a Ria má rozšíření nejmenší smysl. Tam rozhodnout až po pilotu.

## 12. Fáze

| Fáze | Obsah | Velikost | Hotovo, když |
|---|---|---|---|
| **V0** | Prototyp: Městský okruh Prahy a tokijská C1, oba napojené na centrum. Změřit velikost, start, paměť, čas snímku; projet Blanku, velké křižovatky a estakády, i ve 220 km/h. | XL | čísla v plánu, autopilot objede oba okruhy v obou směrech bez vyproštění |
| **V1** | Formát: rámec, tepny, ostrůvky, validace, specifikace | L | Praha a Tokio projdou `validate` |
| **V2** | Klienti: síť po částech, prstenec u silnice, mapa v telefonu | L | rozpočet z kap. 7 |
| **V3** | Rychlá jízda: tempo podle silnice, provoz, navigace, zvuk | M | z centra na druhý konec je to okruhem rychlejší než středem; nejrychlejší auto dosáhne na rovině 220 km/h |
| **V4** | Praha a Tokio celé: v každém 3–4 ostrůvky, Zkratka, build testerům | L | **Ol1n je projede a řekne, jestli to baví** |
| **V5** | Závody `ring` a `dash`, rekordy úseků | L | autopilot projede tratě, vektory v obou klientech |
| **V6** | Srazy a projížďky ve Spolu, server | L | test s boty a dvěma klienty |
| **V7** | Zbývajících 8 Ol1nových měst po vlnách | XL | každé město `validate`, autopilot, náhled od Ol1na |
| **V8** | Zbývajících 12 měst podle výsledku pilotu | XL | stejně |

Po V0 a V4 se dá skončit bez škody: centrum se nemění a nic se nepřepíná, dokud město nemá hotové tepny.

**Rizika:** křižovatky ve více úrovních (V0), velikost sítě v paměti (V2), pusté okolí tepen (fasády a zeleň z M29), prázdné srazy při malém počtu hráčů (auta počítače), ruční práce na 22 městech (proto vlny).

**Placená města:** kdo si město koupil, dostane rozšíření zdarma. Cena se nemění. Stahování placeného města naroste odhadem o 5–15 MB, appka s Prahou a New Yorkem o 10–15 MB.

**Mimo plán:** změna centra, nová města, hlasový chat, skutečné značky, pěší chůze.

## 13. Odpovědi Ol1na (2026-12-31)

| # | Otázka | Odpověď | Kde v plánu |
|---|---|---|---|
| 1 | Vrstvy místo plného detailu všude? | **ano** | A2–A5 |
| 2 | Pilot? | **Praha a Tokio najednou** | A8, V0–V4 |
| 3 | Auto na okruhu samo 100 km/h? | **ano, boost až do 220** | A6, kap. 8 |
| 4 | Kdy tuningové srazy? | **večer herního času a navíc tlačítkem** | kap. 10 |
