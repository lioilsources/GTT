# Kendama

**version: 1** · engine `rhythm` · P0 · vektory `vectors/kendama.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M4_TOKIO.md` bod 6 (místní hry) · parita F-110 ·
jen Tokio

## Účel

Kendama v parku Ueno: dřevěná rukojeť s miskami a hrotem, na provázku kulička. Kulička vyletí
a hráč ji v pravou chvíli chytí: klepnutím do misky, nebo u triku tahem nahoru napíchne na hrot.
Druhá hra enginu `rhythm` (po Double Dutch, `doubledutch.md`): údery jsou chycení, rozestup
závisí na triku (hrot letí výš), tempo se zrychluje. Tři upuštění končí hru.

## Config

`content/tuning.yaml` → `minigames.kendama`; ve vektoru
`{level, catches, introCatches, startGapMs, minGapMs, speedupEvery, speedupMs, spikeExtraMs,
spikePct, perfectMs, goodMs, okMs, maxDrops, perfectPts, goodPts, okPts, spikeMult, comboStep,
maxMult, starPct}`.

| klíč | význam | default |
|---|---|---|
| `catches` | počet chycení | 40 |
| `intro_catches` | prvních N chycení vždy do misky | 3 |
| `start_gap_ms`, `min_gap_ms` | rozestup chycení na začátku / nejmenší, obtížnost 1–5 | [900, 840, 780, 720, 660], [700, 640, 580, 520, 470] |
| `speedup_every`, `speedup_ms` | po kolika chyceních se rozestup zkrátí a o kolik | 6, 25 |
| `spike_extra_ms` | hrot: kulička letí výš, rozestup před ním je delší o | 250 |
| `spike_pct` | % chycení na hrot podle obtížnosti | [0, 15, 20, 25, 30] |
| `perfect_ms`, `good_ms`, `ok_ms` | okna přesnosti (\|err\|) | 50, 100, 150 |
| `max_drops` | upuštění do konce | 3 |
| `perfect_pts`, `good_pts`, `ok_pts` | body za chycení | 100, 60, 30 |
| `spike_mult` | násobek bodů za hrot | 3 |
| `combo_step`, `max_mult` | +1 k násobiči každých N chycení v kombu, strop | 8, 4 |
| `star_pct` | % maximálního skóre pro 3★, 2★, 1★ | [80, 60, 35] |
| `lead_in_ms` | čas do prvního chycení (jen UI) | 1500 |
| `time_cap_s` | jen UI | 180 |

## Stav

```
{ kinds: [int], next, score, combo, bestCombo, drops, perfect, good, ok, misses, over, rng }
```

- `kinds` = druh každého chycení: 0 miska (klepnutí), 1 hrot (tah nahoru).
- `next` = index chycení, které se právě hodnotí.
- `init`: `rng = Prng(seed)`; pro `i = 0 … catches − 1`: při `i < introCatches` je `kinds[i] = 0`,
  jinak `kinds[i] = (rng.nextInt(100) < spikePct[level − 1]) ? 1 : 0` (losuje se u každého
  `i ≥ introCatches`, i při `spikePct = 0`). Uloží se konečný stav `rng`, ostatní 0,
  `over = false`.

## Rozestupy

Pro UI: chycení 0 je `lead_in_ms` po startu, chycení `i ≥ 1` je
`gap(i) = max(minGapMs[L], startGapMs[L] − (i ÷ speedupEvery) × speedupMs) + (kinds[i] = 1 ?
spikeExtraMs : 0)` ms po chycení `i − 1` (`L = level − 1`). Kulička vyletí hned po předchozím
chycení a vrchol letu má v půli rozestupu.

## Akce

- `{"by": "player", "op": "hit", "input": 0 | 1, "errMs": int}` – vstup k chycení `next`
  (0 klepnutí, 1 tah nahoru), `errMs` = čas vstupu − čas chycení.
- `{"by": "player", "op": "miss"}` – chycení `next` prošlo bez vstupu.
- `{"by": "timeout"}`.

## Pravidla

- **hit:** `e = |errMs|`. Je-li `input ≠ kinds[next]` nebo `e > okMs`, je to **upuštění**. Jinak
  `combo += 1`, `bestCombo = max(bestCombo, combo)`,
  `mult = 1 + min(combo ÷ comboStep, maxMult − 1)`, základ = `perfectPts` při `e ≤ perfectMs`
  (`perfect += 1`), `goodPts` při `e ≤ goodMs` (`good += 1`), jinak `okPts` (`ok += 1`);
  `score += základ × (kinds[next] = 1 ? spikeMult : 1) × mult`.
- **miss** a upuštění: `misses += 1`, `drops += 1`, `combo = 0`.
- Po každém `hit` i `miss`: `next += 1`; `over = true`, když `next = catches` nebo
  `drops = maxDrops`.
- **timeout:** `over = true`.
- `legalActions`: před koncem `[{hit, input: kinds[next], errMs: 0}, {miss}]`, po konci `[]`.
- `aiAction`: hra nemá soupeře (volání je chyba).
- Po konci nelegální vše; `input` jiné než 0/1 nebo neceločíselné `errMs` → `IllegalAction`.

## Výsledek a hvězdy

`maxScore = Σ_{i=0}^{catches−1} perfectPts × (kinds[i] = 1 ? spikeMult : 1) ×
(1 + min((i + 1) ÷ comboStep, maxMult − 1))`; `pct = floor(score × 100 ÷ maxScore)`
(`maxScore > 0`, jinak 0).
`{winner, stars, score, pct, bestCombo, misses}`: `stars` = 3 při `pct ≥ starPct[0]`, 2 při
`≥ starPct[1]`, 1 při `≥ starPct[2]`, jinak 0; `winner = "player"` při ≥ 1★, jinak `"ai"`.

## UI

- Na výšku: dole ruka s kendamou (`color.kendama.ken`, misky, hrot nahoře), kulička
  (`color.kendama.ball`) na provázku (`string`) letí po parabole s vrcholem v půli rozestupu a
  dopadá v čase chycení. Před chycením na hrot svítí šipka nahoru (`color.kendama.spike`),
  kolem místa dopadu se stahuje kroužek (`ring`).
- Vstup jako Double Dutch (Upřesnění v1 tam): klepnutí = `input 0`, tah nahoru (svisle ≥ 40 px
  do 300 ms) = `input 1`; vstup patří k `next` od `ok_ms` před časem chycení; bez vstupu do
  `ok_ms` po něm UI pošle `miss`. `errMs = floor(čas vstupu − čas chycení)`.
- Nápisy `kendamaPerfect`, `kendamaGood`, `kendamaOk`, `kendamaDrop`; kombo `kendamaCombo`,
  upuštění `kendamaDrops`, skóre nahoře. Upuštěná kulička se zhoupne na provázku a další let
  začne v rytmu dalšího chycení (časy se neposouvají).
- Pauza zastaví čas chycení; po pokračování běží dál od místa pauzy.

## Hraniční případy

- Klepnutí na hrotové chycení (nebo tah na miskové) = upuštění.
- Kombo nuluje jen upuštění; skóre zůstává.
- Obtížnost 1 nemá hrot (`spikePct = 0`), ale `rng` se losuje stejně.
