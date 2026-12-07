# Souboj draků

**version: 1** · engine `arcade` · P0 · vektory `vectors/pipa.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M10_RIO.md` bod 6 (místní hry, METROPOLE_PLAN 9.4
č. 97) · parita F-124 · jen Rio

## Účel

Pouštění papírových draků („pipa“) nad střechami Ria jako hravý souboj dvou draků: kdo dokáže
svou šňůrou přejet přes soupeřovu a ve správnou chvíli zatáhnout, jeho šňůru přeřízne a soupeřův
drak odletí. Žádné skutečné řezací šňůry: hra nezobrazuje ani nezmiňuje sklem potaženou šňůru
(„cerol“, ve skutečnosti nebezpečná a zakázaná); přeříznutí je jen pravidlo hry, šňůra je obyčejná
a drak volně odplachtí. Simulace v celých tikách (60 za sekundu), soupeř je deterministický
automat uvnitř tiku (jako `hokej`).

## Obloha

Obdélník `x ∈ [0, w]`, `y ∈ [0, h]` (y nahoru od střech). Hráč stojí na střeše v `(baseP, 0)`,
soupeř v `(baseA, 0)`, `baseP < baseA`. Šňůra je úsečka od člověka k drakovi. Drak se drží
v `x ∈ [margin, w − margin]`, `y ∈ [minY, maxY]`.

## Config

`content/tuning.yaml` → `minigames.pipa`; ve vektoru
`{level, w, baseP, baseA, startY, minY, maxY, margin, speed, aiSpeed, climb, sink, stamMax, drain,
regen, lineHp, pullPower, highBonus, windTicks, windMax, crossGap, aiReact, aiJitter, aiRest,
aiPull, roundTicks, winsNeeded, maxRounds, cutPoints, starScores}`.

| klíč | význam | default |
|---|---|---|
| `w` | šířka oblohy | 1000 |
| `base_p`, `base_a` | kde stojí hráč a soupeř | 300, 700 |
| `start_y`, `min_y`, `max_y` | výška draka na startu kola, nejníž, nejvýš | 450, 250, 900 |
| `margin` | odstup draka od okrajů oblohy | 60 |
| `speed` | posun hráčova draka za tik k cíli | 6 |
| `ai_speed` | totéž u soupeře, obtížnost 1–5 | [3, 4, 5, 5, 6] |
| `climb`, `sink` | stoupání při tahu, klesání bez tahu (za tik) | 4, 2 |
| `stam_max`, `drain`, `regen` | síla ruky: strop, úbytek při tahu, návrat bez tahu (za tik) | 300, 2, 1 |
| `line_hp` | odolnost šňůry na začátku kola | 900 |
| `pull_power`, `high_bonus` | síla tahu na zkřížené šňůře, přídavek výše letícímu drakovi | 3, 1 |
| `wind_ticks`, `wind_max` | po kolika ticích se mění vítr, vítr `−windMax…windMax` za tik | 180, 1 |
| `cross_gap` | o kolik vlevo od hráčova draka soupeř míří | 100 |
| `ai_react` | po kolika ticích soupeř přehodnotí, obtížnost 1–5 | [30, 24, 18, 12, 8] |
| `ai_jitter` | nepřesnost soupeřova cíle, obtížnost 1–5 | [120, 90, 60, 40, 20] |
| `ai_rest` | soupeř táhne jen se silou ruky nad touto mezí, obtížnost 1–5 | [200, 160, 120, 80, 40] |
| `ai_pull` | % rozhodnutí, kdy soupeř zatáhne, smí-li, obtížnost 1–5 | [40, 55, 70, 80, 90] |
| `round_ticks` | délka kola v ticích | 2700 |
| `wins_needed`, `max_rounds` | vyhrává, kdo první přeřízne dvakrát; nejvýš 5 kol | 2, 5 |
| `cut_points` | body za přeříznutí (plus zbylá odolnost vlastní šňůry) | 500 |
| `star_scores` | skóre pro 3★, 2★, 1★ | [2300, 1700, 1000] |
| `tick_hz`, `time_cap_s` | jen UI | 60, 300 |

## Stav

```
{ tick, round, rt, px, py, tx, pull, stam, ax, ay, atx, apull, astam, pLine, aLine, cross, wind,
  pWins, aWins, score, last, over, rng }
```

- `round` = číslo kola od 1, `rt` = tiky v kole.
- `px, py` hráčův drak, `tx` cíl hráče (x), `pull` hráč táhne, `stam` síla hráčovy ruky;
  `ax, ay, atx, apull, astam` totéž u soupeře.
- `pLine`, `aLine` = odolnost šňůr; `cross` = šňůry jsou zkřížené (po posledním tiku).
- `wind` = vítr (posun x za tik); `pWins`, `aWins` = vyhraná kola; `score`.
- `last` = jak skončilo poslední kolo: `""` (ještě žádné), `"cut"` (hráč přeřízl), `"lost"`
  (soupeř přeřízl), `"draw"` (čas kola vypršel).

**Nové kolo:** `rt = 0`, `px = tx = baseP − 50`, `ax = atx = baseA + 50`, `py = ay = startY`,
`pull = apull = false`, `stam = astam = stamMax`, `pLine = aLine = lineHp`, `cross = false`,
`wind = 0`. `init`: `rng = Prng(seed)`, `tick = 0`, `round = 1`, nové kolo, `pWins = aWins =
score = 0`, `last = ""`, `over = false`.

## Akce

- `{"by": "player", "op": "steer", "x": int}` – nový cíl hráčova draka, `tx = clamp(x, margin,
  w − margin)`.
- `{"by": "player", "op": "pull", "on": bool}` – hráč táhne / povolí.
- `{"by": "player", "op": "tick", "n": int ≥ 1}`; `{"by": "timeout"}`.
- Po konci nelegální; jiné `by`, `op` nebo pole mimo typ → `IllegalAction`. `legalActions` → `[]`.

## Pravidla

`L = level − 1`, `clamp(v, a, b)`, `toward(v, t, k)` = `t`, když `|t − v| ≤ k`, jinak
`v + k × sign(t − v)`.

### Tik (v tomto pořadí)

1. `tick += 1`, `rt += 1`.
2. **Vítr:** `(rt − 1) mod windTicks = 0` → `wind = rng.nextInt(2 × windMax + 1) − windMax`.
3. **Soupeř** (`(rt − 1) mod aiReact[L] = 0`): `j = rng.nextInt(2 × aiJitter[L] + 1) − aiJitter[L]`,
   `atx = clamp(px − crossGap + j, margin, w − margin)`; pak `roll = rng.nextInt(100)` (táhne se
   vždy) a `apull = astam > aiRest[L]` a (`cross` nebo `ay ≤ py`) a `roll < aiPull[L]`. Rozhoduje
   podle stavu před tímto tikem.
4. **Draci** (hráč, pak soupeř; u soupeře `aiSpeed[L]`): `x = clamp(toward(x, tx, speed) + wind,
   margin, w − margin)`. Táhne-li a síla ruky je `> 0` (účinný tah): `y = min(maxY, y + climb)`,
   síla `= max(0, síla − drain)`; jinak `y = max(minY, y − sink)`, síla `= min(stamMax,
   síla + regen)`.
5. **Zkřížení:** `cross` = úsečky `(baseP, 0)–(px, py)` a `(baseA, 0)–(ax, ay)` se protínají
   ostře: `o(a, b, c) = (b.x − a.x)(c.y − a.y) − (b.y − a.y)(c.x − a.x)`, `cross =
   o(P0, P1, A0) × o(P0, P1, A1) < 0 a o(A0, A1, P0) × o(A0, A1, P1) < 0` (dotyk se nepočítá).
6. **Řezání** (jen při `cross`): síla hráče `fp = (účinný tah ? pullPower : 0) + (py > ay ?
   highBonus : 0)`, soupeře `fa` obdobně (`ay > py`). `fp > fa` → `aLine = max(0, aLine −
   (fp − fa))`; `fa > fp` → `pLine = max(0, pLine − (fa − fp))`.
7. **Konec kola:** `aLine = 0` → `pWins += 1`, `score += cutPoints + pLine`, `last = "cut"`;
   jinak `pLine = 0` → `aWins += 1`, `last = "lost"`; jinak `rt = roundTicks` → `last = "draw"`.
   Kolo skončilo → konec hry, když `pWins = winsNeeded`, `aWins = winsNeeded` nebo `round =
   maxRounds` (`over = true`, poloha draků zůstane); jinak `round += 1` a nové kolo.

### timeout

`over = true`, nic jiného se nemění.

## AI

Soupeř žije uvnitř tiku (krok 3), náhodu bere z `rng` stavu. `aiAction` vrací
`{by: "player", op: "tick", n: 1}`; `ai` nepoužívá.

## Výsledek a hvězdy

`{winner, stars, score, pWins, aWins}`; `winner` podle vyhraných kol (`"draw"` při shodě).
Hvězdy podle `starScores`, jen když `winner = "player"` (aspoň 1★, i pod `starScores[2]`), jinak 0.

## UI

- Na výšku: dole střechy (pastelové fasády, bez nápisů), na nich dvě postavičky, nad nimi obloha
  s dvěma papírovými draky (hráčův a soupeřův v různých barvách z `design/tokens.json`) a jejich
  šňůry. Zkřížené šňůry se zvýrazní; pruhy odolnosti obou šňůr a síly ruky hráče.
- Prst na obrazovce = `pull on` a `steer` na x prstu; pohyb prstu posílá `steer`; puštění =
  `pull off`. Vítr ukazuje praporek.
- Nahoře kolo (`pipaRound`) a stav kol (`pipaScore`), toasty `pipaCut`, `pipaLost`, `pipaDraw`.
- Přeříznutý drak odplachtí s větrem pryč (jen animace).

## Hraniční případy

- Tah bez síly ruky není účinný: drak klesá a ruka se vrací, i když hráč drží prst.
- Při `cross` a stejné síle obou se nic neřeže.
- Rozhodnutí soupeře v kroku 3 vidí `cross` a polohy z konce předchozího tiku.
- Vítr se losuje i v prvním tiku kola (`rt = 1`); `wind = 0` platí jen před ním.

## Časový strop

5 min (`minigames.pipa.time_cap_s`).

## Upřesnění v1

- Pořadí náhody v tiku: nejdřív vítr (krok 2), pak `j` a `roll` soupeře (krok 3), obojí jen ve
  svém tiku; v ostatních ticích se `rng` nemění.
- Účinnost tahu se určí na začátku kroku 4 ze `stam` před pohybem; řezání v kroku 6 používá tuto
  účinnost, ne stav po úbytku síly.
- Konec kola testuje `aLine = 0` dřív než `pLine = 0`; v jednom tiku se ale řeže jen jedna šňůra,
  takže obě nikdy neklesnou na 0 zároveň.
- Po posledním kole se nové kolo nezakládá: poloha draků, šňůry a `last` zůstanou z konce kola.
- `{op: tick, n}` po konci hry uvnitř dávky přestane tikat; zbylé tiky se zahodí.
