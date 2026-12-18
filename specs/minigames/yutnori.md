# Yut nori

**version: 1** · engine `board` · P0 · vektory `vectors/yutnori.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M25_SOUL.md` bod 6 (místní hry, X8) · parita F-217 · jen Soul

## Účel

Yut nori na rohožce v hanokovém dvoře: čtyři hůlky yut se hodí a podle toho, kolik jich padne plochou stranou
nahoru, jdou figurky (mal) po čtvercové desce s dvěma úhlopříčkami. Kdo první přivede všechny figurky zpět na
start a za něj, vyhrál. Vlastní text pravidel tradiční hry; desku, hůlky a figurky kreslí klient procedurálně
z tokenů.

**Zvolená varianta:** jeden na jednoho, čtyři figurky na stranu, obvyklé hody do, gae, geol, yut, mo a zpětné
do (jedna hůlka je označená). Yut a mo i vyhození soupeře dávají hod navíc; hody se sbírají a pak se zahrají
v libovolném pořadí. Zkratky přes rohy a střed, vlastní figurky na jednom místě jdou dál spolu. Tak se hraje
o Seollalu v rodinách a hráč, který hru zná, se nemusí nic učit; týmová hra (dva páry) by na telefonu jen
prodlužovala čekání na NPC.

**Zjednodušení:** hody bez sázek (`casino_like: false`); pravděpodobnost hůlky je pevná (`flat_pct`), ne
podle hodu prstem; zpětný krok má pevnou mapu (nepamatuje si, odkud figurka přišla); figurka na startovním
rohu jde jakýmkoli hodem do cíle; partie má nejvýš `max_turns` tahů obou stran dohromady.

## Config

`content/tuning.yaml` → `minigames.yutnori`; ve vektoru camelCase stejné klíče bez klíčů UI.

| klíč | význam | default |
|---|---|---|
| `pieces` | figurek na stranu | 4 |
| `flat_pct` | šance, že hůlka padne plochou stranou nahoru, v % | 50 |
| `max_turns` | nejvýš tahů obou stran, pak rozhodne zbývající cesta | 120 |
| `ai_error_pct` | šance náhodného tahu, úroveň 1–5 | [40, 25, 12, 5, 0] |
| `ai_depth` | kolik sebraných hodů se plánuje dopředu | [1, 1, 1, 2, 3] |
| `ai_wary` | jestli AI počítá s ohrožením od soupeře (0/1) | [0, 0, 1, 1, 1] |
| `ai_weights` | váhy: krok cesty, ohrožení, zkratka (roh, střed), hod navíc | [10, 10, 6, 20] |
| `star_lead` | náskok cesty pro 3★ a 2★ | [24, 12] |
| `time_cap_s`, `ai_think_s` | jen UI | 600, 0,7 |

## Deska

29 stanic. Obvod 0–19 proti směru hodinových ručiček: **0** je start a cíl (pravý dolní roh), 1–4 pravá strana
nahoru, **5** pravý horní roh, 6–9 horní strana doleva, **10** levý horní roh, 11–14 levá strana dolů, **15** levý
dolní roh, 16–19 spodní strana doprava. Úhlopříčka A z 5 do 15: 20, 21, **22** (střed), 23, 24. Úhlopříčka B
z 10 do 0: 25, 26, 22, 27, 28. Figurka mimo desku: `HOME = −1` (ještě nevyšla, nebo vyhozená), `DONE = 29`
(v cíli).

Poloha na desce v jednotkách 0–100 (x doprava, y dolů), sdílená oběma klienty: obvod po krocích 20 (0 = (100,
100), 5 = (100, 0), 10 = (0, 0), 15 = (0, 100)), úhlopříčky po šestinách (20 = (83⅓, 16⅔), 22 = (50, 50), 25 =
(16⅔, 16⅔), 28 = (83⅓, 83⅓)).

**Trasy** (posloupnosti stanic, poslední prvek `DONE`):

```
OUTER = [1, 2, …, 19, 0, DONE]          A = [5, 20, 21, 22, 23, 24, 15, 16, 17, 18, 19, 0, DONE]
B = [10, 25, 26, 22, 27, 28, 0, DONE]   C = [22, 27, 28, 0, DONE]
```

Trasu tahu určuje stanice, **na které tah začíná**: 5, 20, 21, 23, 24 → A; 10, 25, 26, 27, 28 → B; 22 → C;
ostatní a `HOME` → OUTER (z `HOME` je první krok na 1). Cíl tahu o `v ≥ 1` je `trasa[i + v]`, kde `i` je index
výchozí stanice (`HOME` má −1), za koncem trasy `DONE`. Kdo tedy **zastaví** na rohu 5 nebo 10, jde příště po
úhlopříčce; kdo zastaví na středu, jde nejkratší cestou do cíle; kdo jen projede, pokračuje rovně.

**Zpět** (zpětné do) o jednu stanici podle pevné mapy: obvod `n → n − 1` (1 → 0), 0 → 19, 20 → 5, 21 → 20,
22 → 21, 23 → 22, 24 → 23, 25 → 10, 26 → 25, 27 → 22, 28 → 27.

**Zbývající cesta** `REM` (nejkratší počet kroků do cíle, když se smí zastavit na rozích a středu):

| stanice | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| REM | 1 | 11 | 10 | 9 | 8 | 7 | 11 | 10 | 9 | 8 | 7 | 10 | 9 | 8 | 7 |

| stanice | 15 | 16 | 17 | 18 | 19 | 20 | 21 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | HOME | DONE |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| REM | 6 | 5 | 4 | 3 | 2 | 6 | 5 | 4 | 8 | 7 | 6 | 5 | 3 | 2 | 12 | 0 |

`left` strany = součet `REM` jejích figurek.

## Hůlky

Hod: čtyři čísla `r.nextInt(100) < flat_pct` (1 = plochou nahoru), hůlky 0–3 v tomto pořadí, z `rng`. Počet
plochých `n`: 1 → **do** (1), ale je-li plochá právě hůlka 0 (označená), **zpětné do** (−1); 2 → **gae** (2); 3 →
**geol** (3); 4 → **yut** (4); 0 → **mo** (5).

Pravděpodobnost v jednotkách `100⁴` (pro AI), `f = flat_pct`, `g = 100 − f`: mo `g⁴`, yut `f⁴`, geol `4f³g`,
gae `6f²g²`, do `3fg³`, zpětné do `fg³`.

## Stav

```
{ pieces, turn, phase, throws, sticks, lost, captured, turns, winner, byRace, over, rng }
```

- Strany 0 hráč, 1 soupeř. `pieces`: dvě pole po `pieces` polohách (`HOME`, stanice, `DONE`).
- `phase`: `"throw"` (strana na tahu hází) nebo `"move"` (zahrává sebrané hody). `throws`: sebrané a ještě
  nezahrané hody v pořadí hodů (−1, 1–5). `sticks`: poslední hod `[0/1 × 4]`, na začátku nuly.
- `lost`: kolik hodů propadlo poslední akcí (nešly zahrát), jinak 0. `captured`: kolik soupeřových figurek
  poslední akce vyhodila.
- `turns`: kolikátý tah (od 1, každá strana na tahu je jeden tah). `winner`: `""`, `"player"`, `"ai"`, `"draw"`;
  `byRace`: rozhodla zbývající cesta.

## Akce

`{"by", "op": "throw"}`, `{"by", "op": "move", "from": f, "steps": v}` (`f` je `HOME` nebo stanice, `v` hodnota
jednoho sebraného hodu), `{"by": "timeout"}`.

## Pravidla

- **init:** `r = Prng(seed)`; `turn = r.nextInt(2)`; všechny figurky `HOME`, `phase = "throw"`, `turns = 1`.
- **`legalActions`:** ve fázi `throw` jen `throw`. Ve fázi `move` pro každou různou hodnotu z `throws` sestupně
  (5, 4, 3, 2, 1, −1) zdroje: `HOME` (má-li strana figurku doma a `v ≥ 1`), pak stanice 0–28 vzestupně, na
  kterých má strana figurku. Pohyb vpřed jde vždy (přestřelení cíle je v pořádku), zpět jen ze stanice.
- **throw:** hod podle „Hůlky“, hodnota na konec `throws`, `sticks` se uloží. Yut a mo: fáze zůstává `throw`.
  Jinak `phase = "move"` a **dořešení** (níže).
- **move:** první výskyt `v` zmizí z `throws`. Z `HOME` jde jedna figurka (první s `HOME` v poli), ze stanice
  všechny vlastní figurky na ní (jdou spolu). Na cílové stanici jdou všechny soupeřovy figurky `HOME`
  (`captured` = jejich počet). Mají-li všechny vlastní figurky `DONE`, partie končí, vyhrává strana na tahu.
  Vyhodila-li figurka soupeře, `phase = "throw"` (hod navíc, zbylé hody zůstávají). Jinak dořešení.
- **Dořešení:** zbývají-li hody, ale žádný nejde zahrát (jen zpětné do bez figurky na desce), propadnou
  (`lost` = jejich počet). Prázdné `throws` → tah soupeře.
- **Tah soupeře:** byl-li to tah číslo `max_turns`, konec podle cesty. Jinak `turn` se otočí, `phase =
  "throw"`, `throws = []`, `turns += 1`.
- **Konec podle cesty** (i `timeout`): vyhrává, komu zbývá menší `left`, shoda `"draw"`, `byRace = true`.
- `lost` a `captured` nastaví každá akce (jinak 0).

## AI

`l = level − 1`, váhy `w` podle pořadí v tabulce, `WIN = 100000`.

1. Fáze `throw` → `throw` (bez losování z `ai`).
2. `err = ai.nextInt(100) < aiErrorPct[l]` (losuje se vždy). Jediný legální tah → ten. `err` →
   `legal[ai.nextInt(len)]`.
3. Jinak pro každý legální tah `a`: `s' = apply(s, a)` a hodnota `plan(s', aiDepth[l] − 1)`. Vyhrává nejvyšší,
   shoda → dřívější v `legalActions`.

`plan(s, d)`: je-li `d > 0`, partie neskončila, na tahu je pořád stejná strana a fáze je `move`, tak nejvyšší
`plan(apply(s, a), d − 1)` přes legální tahy; jinak `evaluate(s)`.

**Hodnocení** `evaluate(s)` pro stranu `me`, která právě táhla (`foe` je druhá): vyhrála → `WIN`. Jinak

```
(left(foe) − left(me)) · w[0]
− (aiWary[l] ? Σ přes stanice t s mými figurkami: floor(ohrožení(t) · počet(t) · (12 − REM[t]) · w[1] / 100⁴) : 0)
+ (moje figurky na 5, 10 a 22) · w[2]
+ (na tahu jsem já a fáze je throw ? w[3] : 0)
```

**Ohrožení** stanice `t`: součet pravděpodobností hodů `v` (−1, 1–5, tabulka hůlek) přes různé zdroje
soupeře (`HOME`, má-li tam figurku, a jeho stanice), pro které tah ze zdroje o `v` končí na `t`; nejvýš `100⁴`.
Hody navíc se nepočítají.

Naměřeno (1500 partií na dvojici, strana vlevo, `pieces` 4, `flat_pct` 50): úroveň 3 proti 1 66 %, 4 proti 3
53 %, 5 proti 4 51 %, 5 proti 3 55 %; po 300 partiích 2 proti 1 55 %, 3 proti 2 64 %, 5 proti 1 72 %, náhodný hráč
proti úrovni 1 23 %. Hra stojí hodně na hůlkách, takže vyšší úrovně se liší málo; váhy a hloubka plánu výsledky
skoro nemění. Medián 34 tahů obou stran dohromady, nejdelší kolem 85; vítězný náskok cesty medián 17–24.

## Výsledek a hvězdy

`{winner, stars, score, byRace, turns}`. `lead = left(soupeř) − left(hráč)`. Výhra: `byRace` 1★; jinak `lead ≥
starLead[0]` 3★, `lead ≥ starLead[1]` 2★, jinak 1★; `score = lead`. Jinak 0★ a `score` 0.

## UI

- **Deska** čtvercová na rohožce: stanice jako kroužky, rohy a střed větší, start a cíl (0) s nápisem
  šipkou. Pod deskou hůlky posledního hodu (plochá strana světlá, oblá tmavá, označená hůlka s křížkem) a řada
  sebraných hodů jako štítky se jménem (`yutnoriDo` …). Nad deskou soupeřovy figurky doma a v cíli, pod ní
  hráčovy.
- Hráč na tahu ve fázi `throw` hodí tlačítkem `yutnoriThrow`. Ve fázi `move` mají figurky (a tácek domova),
  které mohou táhnout, žlutý kroužek; po klepnutí se u cílů ukážou značky se jménem hodu. Do cíle vede značka
  vedle startu; jde-li tam víc hodů, použije se nejmenší. Jediný možný zdroj se vybere sám.
- Víc figurek na stanici ukáže číslo. Yut, mo a vyhození ohlásí řádek (`yutnoriAgain`, `yutnoriCaught`),
  propadlé hody `yutnoriLost`. Soupeř hází a táhne po jednom kroku, poslední tah je vidět.
- Nad hůlkami zbývající cesta obou stran (`yutnoriLeft`). Konec na cestu vysvětlí řádek pod výsledkem.

## Hraniční případy

- Zpětné do figurky na 1 ji vrátí na start 0, odkud jde příštím hodem do cíle.
- Zpětné do bez figurky na desce propadne; ostatní hody té série se zahrají.
- Vlastní figurky na jedné stanici se nedají rozdělit; vyhozené jdou domů všechny.
