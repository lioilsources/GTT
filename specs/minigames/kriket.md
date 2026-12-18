# Kriket na dvorku

**version: 1** · engine `sport` · P0 · vektory `vectors/kriket.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M24_SYDNEY.md` bod 6 (místní hry, X8) · parita F-220 ·
jen Sydney

## Účel

Kriket na zadním dvorku nebo v parku, jak se v Austrálii hraje o Vánocích a v létě: tenisák, pálka,
branka je popelnice a pole hlídá rodina. Soupeř nadhazuje, hráč odpaluje: klepne do levé, prostřední
nebo pravé třetiny dvorku ve chvíli, kdy míček po jednom odskoku doletí. Kdo trefí načasování i směr,
pošle míček do plotu za čtyři; kdo mine míček mířený na popelnici, je venku. Skóre = doběhy. Žádné
skutečné týmy, hráči ani loga (R10); dvorek, plot a popelnici kreslí klient procedurálně z tokenů.

**Proč takhle:** na telefonu na výšku funguje jedno klepnutí s načasováním a směrem (jako Stickball,
`specs/minigames/stickball.md`), ne simulace pole ani výběr úderů. Pravidla dvorkového kriketu dávají
tři lidová pravidla, která hru dělají zábavnou a čitelnou:

- **popelnice jako branka** – míček na popelnici je jediné nebezpečí, ostatní stačí nechat projít;
- **jedna ruka, jeden odskok** – chytit jde i po odskoku, jednou rukou; slabší odpal se proto může
  chytit (`catch_pct`);
- **tip and run** (volitelné, `tip_run`) – kdo míček jen škrtne, musí běžet; přinese doběh, nebo
  vyběhnutí (`runout_pct`);
- **první míček se nepočítá** (volitelné, `first_ball_safe`) – na první míček nového pálkaře se nedá
  vypadnout.

Přes plot se nehraje „šest a ven“: nejlepší úder je vždy čtyřka po zemi do plotu, aby perfektní
načasování netrestalo.

**Varianta do budoucna:** gully kriket z katalogu METROPOLE_PLAN 9.4 č. 99 (Bombaj, kriket v uličce)
by šel jako druhý blok tuningu se stejnými pravidly (jiná čísla, `tip_run` zapnuté, jiná kulisa).
Pravidla nejsou na Sydney vázaná ničím kromě textů a tokenů.

## Config

`content/tuning.yaml` → `minigames.kriket`; ve vektoru camelCase stejné klíče bez klíčů UI
`{level, maxBalls, maxWickets, binPct, flightMin, flightVar, perfectMs, goodMs, okMs, edgeMs,
catchPct, tipRun, runoutPct, firstBallSafe, starRuns}`.

| klíč | význam | default |
|---|---|---|
| `max_balls` | míčků na hru (tři overy) | 18 |
| `max_wickets` | vypadnutí do konce hry | 3 |
| `bin_pct` | % nadhozů na popelnici podle obtížnosti 1–5 | [50, 55, 60, 65, 70] |
| `flight_min`, `flight_var` | let míčku `min + 0…var` ms podle obtížnosti | [950, 850, 750, 650, 560], [200, 250, 300, 350, 400] |
| `perfect_ms`, `good_ms`, `ok_ms`, `edge_ms` | okna načasování úderu (\|err\|) | 40, 80, 130, 200 |
| `catch_pct` | % chycených slabých odpalů podle obtížnosti | [10, 15, 20, 25, 30] |
| `tip_run` | škrtnutý míček = povinný běh | true |
| `runout_pct` | % vyběhnutí při tip and run podle obtížnosti | [15, 20, 25, 30, 35] |
| `first_ball_safe` | na první míček pálkaře se nevypadává | true |
| `star_runs` | doběhy pro 3★, 2★, 1★ | [30, 18, 8] |
| `time_cap_s` | jen UI | 300 |

## Stav

```
{ phase: "bowl" | "bat" | "over", balls, wickets, runs, fours, fresh,
  ball: {line, flightMs}, last, rng }
```

- `balls` = odehrané míčky, `wickets` = vypadnutí, `runs` = doběhy, `fours` = čtyřky.
- `fresh` = nový pálkař (ještě nehrál míček); po `init` `true`.
- `ball` = poslední nadhoz: `line` 0 vlevo / 1 na popelnici / 2 vpravo (z pohledu pálkaře),
  `flightMs`; po `init` `{line: 0, flightMs: 0}`.
- `last` = výsledek posledního míčku: `""`, `four`, `two`, `one`, `tip`, `edge`, `miss`, `leave`,
  `caught`, `runout`, `bowled`, `reprieve`.
- `init`: `rng = Prng(seed).state`, `phase = "bowl"`, čísla 0, `fresh = true`, `last = ""`.

## Akce

- `{"by": "ai", "op": "bowl", "line": 0–2, "flightMs": int ≥ 1}` – jen v `bowl`, pak
  `phase = "bat"`, `ball` = akce, `last = ""`.
- `{"by": "player", "op": "shot", "dir": 0–2, "errMs": int}` – jen v `bat`; `dir` = směr úderu
  (0 vlevo, 1 rovně, 2 vpravo), `errMs` = čas úderu − čas doletu (může být záporné).
- `{"by": "player", "op": "leave"}` – jen v `bat`, hráč nechá míček projít.
- `{"by": "timeout"}` – kdykoli před koncem.

## Pravidla

### Úder (`shot`)

`e = |errMs|`; stupeň `g` = 3 při `e ≤ perfectMs`, 2 při `≤ goodMs`, 1 při `≤ okMs`, 0 při
`≤ edgeMs`, jinak −1. Při `g ≥ 0`: `g = g − |dir − ball.line|`. Pak:

- `g = 3` → **čtyřka** (`runs += 4`, `fours += 1`, `last = "four"`).
- `g = 2` → **dva doběhy** (`runs += 2`, `last = "two"`).
- `g = 1` → `r = rng.nextInt(100)`; `r < catchPct[level − 1]` → **chyceno** jednou rukou po odskoku
  (vypadnutí `caught`), jinak **doběh** (`runs += 1`, `last = "one"`).
- `g = 0` → škrtnutí: při `tipRun` `r = rng.nextInt(100)`; `r < runoutPct[level − 1]` →
  **vyběhnutí** (vypadnutí `runout`), jinak **doběh** (`runs += 1`, `last = "tip"`). Bez `tipRun`
  `last = "edge"`, nic se neděje.
- `g < 0` → **minutí**: při `ball.line = 1` **popelnice** (vypadnutí `bowled`), jinak `last = "miss"`.

### Nechaný míček (`leave`)

`ball.line = 1` → **popelnice** (vypadnutí `bowled`), jinak `last = "leave"`.

### Vypadnutí

Při `firstBallSafe` a `fresh` se nevypadává: `last = "reprieve"`, doběhy žádné. Jinak
`wickets += 1` a `last` = `caught` / `runout` / `bowled`.

### Konec míčku

Po každém úderu i nechaném míčku: `balls += 1`; `fresh = true`, právě když tento míček skončil
vypadnutím (nastupuje nový pálkař), jinak `false`. Při `balls = maxBalls` nebo
`wickets = maxWickets` `phase = "over"`, jinak `phase = "bowl"`.

### timeout

`phase = "over"`.

### Ostatní

- `legalActions`: `bowl` → `[]` (nadhazuje AI); `bat` → `[{leave}, {shot, dir: 0, errMs: 0},
  {shot, dir: 1, errMs: 0}, {shot, dir: 2, errMs: 0}]`; `over` → `[]`.
- Akce mimo fázi, jiné `by`, chybná pole → `IllegalAction`.

## AI (nadhazovač)

`aiAction(state, level, ai)` jen v `bowl`; volá jen `ai`, vždy tři čísla v tomto pořadí:
`onBin = ai.nextInt(100) < binPct[level − 1]`, `side = ai.nextInt(2)`,
`flightMs = flightMin[level − 1] + ai.nextInt(flightVar[level − 1] + 1)`;
`line = 1` při `onBin`, jinak `2 × side`. Vrací `{by: "ai", op: "bowl", line, flightMs}`.

## Výsledek a hvězdy

`{winner, stars, score, fours, wickets}`: `score = runs`; `stars` = 3 při `runs ≥ starRuns[0]`,
2 při `≥ starRuns[1]`, 1 při `≥ starRuns[2]`, jinak 0; `winner = "player"` při ≥ 1★, jinak `"ai"`.

## UI

- Na výšku, pohled zpoza pálkaře: tráva s pruhy po sekačce, nadhazovač nahoře u zadního plotu, dole
  uprostřed popelnice a vedle ní pálkař. Dvorek je dělený na tři svislé třetiny
  (`color.kriket.lane*`), třetina míčku se při nadhozu krátce zvýrazní.
- Míček letí `flightMs` od nadhozu k doletu u pálkaře ve vodorovné poloze třetiny `line`
  (0 vlevo, 1 na popelnici, 2 vpravo); v 60 % letu jednou odskočí (stín a oblouk, jen vzhled).
- Klepnutí do třetiny = `shot` s `dir` podle třetiny a `errMs` = čas klepnutí − čas doletu (celé ms,
  `floor`). Klepnutí dřív než `edge_ms × 2` před doletem se ignoruje. Bez klepnutí do doletu
  + `edge_ms` → `leave`.
- Nahoře stav: doběhy (`kriketRuns`), míček a vypadnutí (`kriketCount`). Po míčku krátký nápis
  `last` (`kriketLast_<last>`).
- Pauza a vzdání podle kontraktu.

## Hraniční případy

- Perfektní načasování o třetinu vedle = dva doběhy (3 − 1); o dvě třetiny vedle = slabý odpal (1).
- Minutí míčku mimo popelnici nic nestojí; nechaný míček na popelnici je vypadnutí.
- Vypadnutí na první míček pálkaře (při `first_ball_safe`) je `reprieve`: míček se počítá, doběhy ne,
  pálkař zůstává a další míček už `fresh` není.
- Poslední míček hry ukončí hru, i když předtím nepadla žádná branka.
- Tři vypadnutí ukončí hru i před `max_balls`.

## Upřesnění v1

- Stupeň `−1` (mimo `edgeMs`) je vždy minutí, bez úpravy směrem. Po úpravě směrem může `g` klesnout
  pod 0 → minutí. Los `rng.nextInt(100)` jen při `g = 1` a při `g = 0` s `tipRun`, **po** úpravě.
- Los při `g = 1` a `g = 0` proběhne i při `fresh` (pak výsledek vypadnutí přejde na `reprieve`).
- `bowl` nastaví `last = ""` a nemění `fresh`. `timeout` je legální i ve fázi `bowl` a mění jen `phase`.
- `aiAction` mimo `bowl` je chyba.
- UI (W): čas klepnutí = čas události na hodinách hry (pauza se nepočítá), `errMs = floor(…)`.
  Klepnutí dřív než `dolet − 2 × edge_ms` se ignoruje; bez klepnutí `leave`, jakmile hodiny
  přejdou `dolet + edge_ms`. Třetina podle vodorovné polohy klepnutí (`floor(3x / šířka)`,
  omezeno na 0–2).
