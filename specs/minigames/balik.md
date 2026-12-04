# Rybaření z mostu

**version: 1** · engine `arcade` · P0 · vektory `vectors/balik.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M9_ISTANBUL.md` bod 6 (místní hry, METROPOLE_PLAN 9.4
č. 87) · parita F-103 · jen Istanbul

## Účel

Rybáři s pruty na zábradlí Galatského mostu: hráč nahodí vlasec do Zlatého rohu (tahem směr
a síla), čeká na záběr, ve správnou chvíli zasekne a rybu zdolá držením napětí v pásmu (příliš
tahu vlasec přetrhne, povolený vlasec rybu pustí). Čtyři druhy ryb s různými body, dvě minuty
hry, sám na skóre. Simulace v celých tikách (60 za sekundu).

## Config

`content/tuning.yaml` → `minigames.balik`; ve vektoru
`{level, gameTicks, halfW, castMin, castMax, shoalR, waitMin, waitSpan, farWait, shoalBonus,
nibbleMax, nibbleTicks, biteTicks, fishPct, fishPoints, fishPull, fishSwim, fishDist, pullPct,
maxDist, hookTension, snapAt, reelUp, slackDown, reelSpeed, surgeEvery, slackTicks, starScores}`.

| klíč | význam | default |
|---|---|---|
| `game_ticks` | délka hry | 7200 |
| `half_w`, `cast_min`, `cast_max` | voda pod mostem: `x ∈ [−halfW, halfW]`, vzdálenost od mostu `d ∈ [castMin, castMax]` (u) | 1000, 400, 2000 |
| `shoal_r` | poloviční velikost hejna (čeřiny na hladině), obtížnost 1–5 | [400, 340, 280, 230, 190] |
| `wait_min`, `wait_span` | čekání na záběr `waitMin + rng(waitSpan)` tiků | 90, 120 |
| `far_wait` | čekání navíc mimo hejno | 150 |
| `shoal_bonus` | přičte se k hodu na druh v hejnu (vzácnější ryby) | 20 |
| `nibble_max` | nejvýš falešných ťuků před záběrem, obtížnost 1–5 | [0, 1, 2, 2, 3] |
| `nibble_ticks` | délka ťuku | 14 |
| `bite_ticks` | okno pro záseknutí, obtížnost 1–5 | [48, 38, 30, 26, 22] |
| `fish_pct` | šance druhů hamsi, istavrit, lüfer, levrek (součet 100) | [45, 30, 17, 8] |
| `fish_points` | body za druh | [10, 20, 40, 80] |
| `fish_pull` | nejvyšší škub ryby (napětí za tik) | [6, 10, 16, 22] |
| `fish_swim` | o kolik ryba odplave za tik na povoleném vlasci | [2, 3, 4, 5] |
| `fish_dist` | vzdálenost ryby po záseknutí | [300, 500, 750, 1000] |
| `pull_pct` | síla ryb v % podle obtížnosti 1–5 | [70, 85, 100, 115, 130] |
| `max_dist` | dál ryba neodplave | 1300 |
| `hook_tension`, `snap_at` | napětí po záseknutí, přetržení | 300, 1000 |
| `reel_up`, `slack_down`, `reel_speed` | napětí za tik při držení, pokles na povoleném, navíjení za tik | 12, 25, 6 |
| `surge_every` | tiků mezi novými škuby | 20 |
| `slack_ticks` | tiků s nulovým napětím, než se ryba utrhne, obtížnost 1–5 | [90, 75, 60, 50, 40] |
| `star_scores` | skóre pro 3★, 2★, 1★ | [360, 220, 100] |
| `warn_pct`, `tick_hz`, `time_cap_s` | jen UI | 80, 60, 180 |

## Stav

```
{ tick, phase, x, d, shoalX, shoalD, timer, nibbles, fish, tension, dist, slack, surge, surgeIn,
  hold, score, caught, escaped, snaps, scared, over, rng }
```

- `phase`: `"aim"` (nahazuje se), `"wait"` (splávek na vodě), `"bite"` (záběr, okno), `"fight"`
  (zdolávání).
- `x`, `d` = místo posledního nahození, `shoalX`, `shoalD` = střed hejna.
- `timer` = tiky do záběru (`wait`) nebo do konce okna (`bite`); `nibbles` = pole hodnot `timer`,
  od kterých začíná falešný ťuk (ťuk trvá, dokud `at − nibbleTicks < timer ≤ at`).
- `fish` = index druhu 0–3, `−1` bez ryby; `tension`, `dist`, `slack`, `surge`, `surgeIn`, `hold`
  patří k zdolávání.
- `caught` = pole čtyř počtů podle druhu; `escaped` = ryby, které utekly (propásnutý záběr nebo
  povolený vlasec), `snaps` = přetržené vlasce, `scared` = předčasná záseknutí.
- `init`: `rng = Prng(seed)`, nové hejno (viz níže), `phase = "aim"`, ostatní čísla 0,
  `fish = −1`, `nibbles = []`, `caught = [0, 0, 0, 0]`, `hold = false`, `over = false`.

**Nové hejno:** `R = shoalR[level − 1]`, `shoalX = rng.nextInt(2 (halfW − R) + 1) − (halfW − R)`,
pak `shoalD = castMin + R + rng.nextInt(castMax − castMin − 2R + 1)`.

**Návrat k nahazování** (`→ aim`): `phase = "aim"`, `timer = 0`, `nibbles = []`, `fish = −1`,
`tension = dist = slack = surge = surgeIn = 0`, `hold = false`.

## Akce

- `{"by": "player", "op": "cast", "aim": int, "power": int}` – jen ve fázi `aim`,
  `aim ∈ [−100, 100]` (vlevo / vpravo), `power ∈ [0, 100]`.
- `{"by": "player", "op": "strike"}` – záseknutí, jen ve fázi `wait` nebo `bite`.
- `{"by": "player", "op": "hold", "on": bool}` – drží / povolí naviják, jen ve fázi `fight`.
- `{"by": "player", "op": "tick", "n": int ≥ 1}` v každé fázi; `{"by": "timeout"}`.
- Po konci je každá akce nelegální, stejně jako akce mimo svou fázi, jiné `by` nebo pole mimo
  rozsah (`IllegalAction`). `legalActions` → `[]`.

## Pravidla

### Nahození

1. `x = trunc(aim × halfW / 100)` (k nule), `d = castMin + (castMax − castMin) × power div 100`.
2. V hejnu: `|x − shoalX| ≤ R` a `|d − shoalD| ≤ R` (`R = shoalR[level − 1]`).
3. `timer = waitMin + rng.nextInt(waitSpan)`, mimo hejno ještě `+ farWait`.
4. `n = rng.nextInt(nibbleMax[level − 1] + 1)`; `n`krát `nibbles` přidá
   `nibbleTicks + rng.nextInt(timer − nibbleTicks)` (v pořadí losování).
5. `roll = rng.nextInt(100)`, v hejnu `+ shoalBonus`, nejvýš 99; `fish` = první druh, u kterého
   průběžný součet `fishPct` přesáhne `roll`.
6. `phase = "wait"`.

### Záseknutí

- Ve fázi `wait`: ryba se lekne, `scared += 1`, `→ aim`.
- Ve fázi `bite`: `phase = "fight"`, `tension = hookTension`, `dist = fishDist[fish]`, `slack = 0`,
  `surge = 0`, `surgeIn = 0`, `hold = true` (zaseknutí je první zatažení).

### Tik (v tomto pořadí)

`tick += 1`, pak podle fáze:

- `wait`: `timer −= 1`; při 0 `phase = "bite"`, `timer = biteTicks[level − 1]`.
- `bite`: `timer −= 1`; při 0 ryba odplave: `escaped += 1`, `→ aim`.
- `fight`:
  1. Škub: když `surgeIn = 0`: `surge = rng.nextInt(fishPull[fish] × pullPct[level − 1] div 100 + 1)`,
     `surgeIn = surgeEvery`; potom `surgeIn −= 1`.
  2. Drží (`hold`): `tension += reelUp + surge`, `dist = max(0, dist − reelSpeed)`.
     Povoleno: `tension = max(0, tension − slackDown)`, `dist = min(maxDist, dist + fishSwim[fish])`.
  3. `tension ≥ snapAt` → přetržení: `snaps += 1`, `→ aim`.
     Jinak `dist = 0` → ulovená: `caught[fish] += 1`, `score += fishPoints[fish]`, nové hejno, `→ aim`.
     Jinak `tension = 0` → `slack += 1`, při `slack ≥ slackTicks[level − 1]`: `escaped += 1`, `→ aim`;
     jinak `slack = 0`.
- `aim`: nic.

Nakonec `tick ≥ gameTicks` → `over = true` (zbylé tiky akce se zahodí).

### timeout

`over = true`, nic jiného se nemění.

## AI

Bez soupeře; `aiAction` vrací `{by: "player", op: "tick", n: 1}`; `ai` nepoužívá.

## Výsledek a hvězdy

`{winner, stars, score, caught, escaped, snaps, scared}`, kde `caught` = součet pole `caught`;
hvězdy podle `starScores`, `winner = "player"` při ≥ 1★, jinak `"ai"`.

## UI

- Na výšku: nahoře hladina Zlatého rohu (dál od mostu = výš), dole zábradlí mostu s prutem.
- Nahození: tah palcem dolů a puštění (prak): vodorovná složka = `aim`, délka = `power`;
  přerušovaná čára ukáže, kam splávek dopadne. Hejno = čeřiny na hladině.
- Splávek houpe; ťuk = malé ponoření, záběr = splávek pod vodou a kruhy. Klepnutí = `strike`.
- Zdolávání: držet prst = `hold on`, pustit = `hold off`. Svislý ukazatel napětí s pásmem
  (nad `warnPct` % `snapAt` varovná barva), čára k rybě podle `dist`.
- Nahoře zbývající čas a skóre, po úlovku toast s druhem (`balikFish_<i>`), po přetržení
  `balikSnap`, po útěku `balikEscaped`, po leknutí `balikScared`.

## Hraniční případy

- Nahození na okraj (`aim = ±100`, `power` 0 nebo 100) je legální.
- Záseknutí v ťuku je předčasné stejně jako v klidu.
- Napětí přesně `snapAt` vlasec přetrhne; přetržení má přednost před ulovením ve stejném tiku.
- Konec hry uprostřed zdolávání rybu nezapočítá.

## Upřesnění v1

- Záseknutí ve fázi `bite` nastaví i `timer = 0`; ostatní pole zdolávání podle „Záseknutí“.
- `nibbles` se losují v pořadí a mohou se opakovat nebo překrývat; ťuk je čistě vizuální.
- Hod na druh: při součtu `fishPct` menším než 100 (zmenšené konfigurace ve vektorech) a `roll`
  mimo součet připadne poslední druh.
- Pořadí ve tiku zdolávání: škub (`rng`), pohyb, pak přetržení / úlovek / povolení. Nové hejno po
  úlovku losuje `rng` až po škubu téhož tiku.
- `hold` se stejnou hodnotou je legální a nic nemění; mimo zdolávání je `hold` vždy `false`.
- `timeout` nechá fázi, rybu i napětí, jak jsou; výsledek je jen ze skóre.
- Zbylé tiky akce po `tick ≥ gameTicks` se zahodí (stejně jako u Krtka).
