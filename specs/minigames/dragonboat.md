# Dračí lodě

**version: 1** · engine `rhythm` · P0 · vektory `vectors/dragonboat.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M11_HONGKONG.md` bod 6 (místní hry, METROPOLE_PLAN 9.4
č. 94) · parita F-145 · jen Hongkong

## Účel

Závod dračích lodí v přístavu: hráčova posádka proti třem lodím soupeřů. Bubeník na přídi udává
rytmus a postupně zrychluje; hráč klepne v okamžiku úderu bubnu a posádka zabere pádly. Čím
přesnější záběr, tím víc loď ujede, a souhra (kombo) přidává. Tah nahoru je silový záběr: ujede
víc, ale stojí sílu posádky (výdrž), která se obyčejnými záběry pomalu vrací. Závod končí, když
první loď projede cílem; hvězdy podle pořadí. Třetí hra enginu `rhythm` (po Double Dutch a
kendamě): údery se hodnotí podle časové odchylky, kterou měří UI; na rozdíl od nich hráč volí druh
záběru sám a soupeři postupují podle `rng` ve stavu.

## Config

`content/tuning.yaml` → `minigames.dragonboat`; ve vektoru
`{level, course, maxStrokes, startGapMs, minGapMs, speedupEvery, speedupMs, perfectMs, goodMs,
okMs, perfectGain, goodGain, okGain, missGain, comboStep, maxBonus, maxStamina, powerCost, regen,
powerPct, npcBase, npcSkill, npcJitter, perfectPts, goodPts, okPts, powerMult}`.

| klíč | význam | default |
|---|---|---|
| `course` | délka trati (jednotky trati) | 480 |
| `max_strokes` | nejvýš úderů, pak konec (pojistka) | 90 |
| `start_gap_ms`, `min_gap_ms` | rozestup úderů bubnu na začátku / nejmenší, obtížnost 1–5 | [760, 700, 640, 590, 540], [560, 520, 480, 440, 400] |
| `speedup_every`, `speedup_ms` | po kolika úderech se rozestup zkrátí a o kolik | 6, 20 |
| `perfect_ms`, `good_ms`, `ok_ms` | okna přesnosti (\|err\|) | 50, 100, 150 |
| `perfect_gain`, `good_gain`, `ok_gain` | o kolik loď ujede za záběr | 10, 9, 7 |
| `miss_gain` | o kolik loď ujede bez záběru (setrvačnost) | 2 |
| `combo_step`, `max_bonus` | +1 k ujeté vzdálenosti každých N záběrů v kombu, strop | 8, 3 |
| `max_stamina` | výdrž posádky na startu a strop | 100 |
| `power_cost` | výdrž za silový záběr | 25 |
| `regen` | výdrž zpět za obyčejný záběr | 5 |
| `power_pct` | silový záběr ujede `%` obyčejného | 150 |
| `npc_base` | základní postup soupeře za úder, obtížnost 1–5 | [5, 6, 7, 8, 9] |
| `npc_skill` | přídavek pro každou loď soupeře (jejich počet) | [-1, 0, 1] |
| `npc_jitter` | náhodný přídavek soupeře `rng(npcJitter + 1)` | 2 |
| `perfect_pts`, `good_pts`, `ok_pts` | body za záběr | 100, 60, 30 |
| `power_mult` | násobek bodů silového záběru | 2 |
| `lead_in_ms` | čas do prvního úderu (jen UI) | 2000 |
| `time_cap_s` | jen UI | 180 |

## Stav

```
{ next, dist, npc: [int], stamina, combo, bestCombo, score, perfect, good, ok, misses, powers, over, rng }
```

- `next` = index úderu bubnu, který se právě hodnotí; `dist` = ujetá vzdálenost hráčovy lodi.
- `npc` = ujetá vzdálenost každé lodi soupeře (délka = počet prvků `npcSkill`).
- `stamina` = výdrž posádky 0…`maxStamina`; `powers` = počet silových záběrů.
- `init`: `rng = Prng(seed)` (při `init` se nelosuje), `npc` = nuly, `stamina = maxStamina`,
  ostatní čísla 0, `over = false`; ve stavu je uint32 stav generátoru.

## Rozestupy úderů

Pro UI: úder 0 je `lead_in_ms` po startu, úder `i ≥ 1` je
`gap(i) = max(minGapMs[L], startGapMs[L] − (i ÷ speedupEvery) × speedupMs)` ms po úderu `i − 1`
(`L = level − 1`).

## Akce

- `{"by": "player", "op": "hit", "input": 0 | 1, "errMs": int}` – záběr k úderu `next`
  (0 klepnutí = obyčejný, 1 tah nahoru = silový), `errMs` = čas vstupu − čas úderu.
- `{"by": "player", "op": "miss"}` – úder `next` prošel bez záběru.
- `{"by": "timeout"}`.

## Pravidla

- **hit:** `e = |errMs|`. Je-li `e > okMs`, je to **minutí** (jako `miss`). Jinak
  `combo += 1`, `bestCombo = max(bestCombo, combo)`; kvalita: `e ≤ perfectMs` → `perfectGain`,
  `perfectPts` (`perfect += 1`), `e ≤ goodMs` → `goodGain`, `goodPts` (`good += 1`), jinak
  `okGain`, `okPts` (`ok += 1`). `gain = kvalita + min(combo ÷ comboStep, maxBonus)`.
  - Silový záběr: `input = 1` a `stamina ≥ powerCost` → `stamina −= powerCost`, `powers += 1`,
    `gain = gain × powerPct ÷ 100`, `score += body × powerMult`.
  - Jinak (klepnutí, nebo tah bez dost výdrže) obyčejný záběr:
    `stamina = min(maxStamina, stamina + regen)`, `score += body`.
  - `dist += gain`.
- **miss** a minutí: `misses += 1`, `combo = 0`, `dist += missGain`; výdrž beze změny.
- Po každém `hit` i `miss` (v tomto pořadí): soupeři – pro `k = 0 … počet − 1`
  `npc[k] += npcBase[L] + npcSkill[k] + rng.nextInt(npcJitter + 1)`; `next += 1`;
  `over = true`, když `dist ≥ course`, některé `npc[k] ≥ course`, nebo `next = maxStrokes`.
- **timeout:** `over = true` (soupeři se nehýbou).
- `legalActions`: před koncem `[{hit, input: 0, errMs: 0}, {hit, input: 1, errMs: 0}, {miss}]`,
  po konci `[]`.
- `aiAction`: hra nemá soupeře na tahu (volání je chyba); lodě soupeřů řídí `rng` ve stavu.
- Po konci nelegální vše; jiné `by` nebo `op`, `input` jiné než 0/1 nebo neceločíselné `errMs` →
  `IllegalAction`.

## Výsledek a hvězdy

`place = 1 + počet k, pro která npc[k] > dist` (shoda = hráč před soupeřem).
`{winner, stars, score, place, dist, bestCombo, misses}`: `stars` = 3 při `place = 1`, 2 při
`place = 2`, 1 při `place = 3`, jinak 0; `winner = "player"` jen při `place = 1`, jinak `"ai"`.

## UI

- Na výšku: přístavní voda (`color.dragonboat.water`, vlnky `wave`), čtyři dráhy, lodě plují
  zdola nahoru, cílová čára nahoře (`finish`, bez textu a vlajek). Hráčova loď ve druhé dráze
  zleva (`hull`), soupeři `npcA`, `npcB`, `npcC`. Dlouhý úzký trup, na přídi dračí hlava
  (`dragon`, jednoduchý tvar s okem a hřívou), na zádi ocas; posádka jako řada teček s pádly
  (`paddle`), na přídi bubeník s bubnem (`drum`), který při úderu blikne.
- Pohled sleduje hráčovu loď; poloha lodí na trati = `dist` a `npc[k]` (plynule dojíždí mezi
  údery). Pádla hráčovy lodi zaberou při záběru, silový záběr hlouběji a s barvou `power`.
- Dole buben a kroužek (`ring`) blížícího se úderu, který se stahuje na buben. Ukazatel výdrže
  (`stamina`) vedle bubnu; když je výdrž pod `power_cost`, ukazatel zešedne (`miss`).
- Vstup jako Double Dutch (Upřesnění v1 tam): klepnutí = `input 0`, tah nahoru (svisle ≥ 40 px do
  300 ms) = `input 1`; vstup patří k `next` od `ok_ms` před časem úderu; dřívější vstup se
  ignoruje; bez vstupu do `ok_ms` po čase úderu UI pošle `miss`. `errMs = floor(čas vstupu − čas
  úderu)`. Klávesnice (W): mezerník = 0, šipka nahoru = 1.
- Nápisy `dragonboatPerfect`, `dragonboatGood`, `dragonboatOk`, `dragonboatMiss`,
  `dragonboatPower` (silový záběr), kombo `dragonboatCombo`; nahoře skóre a pořadí
  `dragonboatPlace`.
- Pauza zastaví buben i lodě; po pokračování běží čas úderů dál od místa pauzy.

## Hraniční případy

- Tah nahoru bez dost výdrže je obyčejný záběr (včetně `regen`), `powers` se nemění.
- Minutí ani `miss` výdrž nevrací; kombo nuluje, ujetá vzdálenost roste jen o `missGain`.
- Hráč i soupeř projedou cílem ve stejném úderu: rozhoduje větší vzdálenost, shoda pro hráče.
- `timeout` před cílem: pořadí podle dosavadních vzdáleností.
- `rng` se volá přesně `počet soupeřů` krát za každý `hit` i `miss`, i když hráč tím úderem dojel.

## Upřesnění v1

- Vektory `vectors/dragonboat.json` (7 případů, nahrané webem): stav po každém kroku včetně `npc` a
  `rng`; po konci závodu už žádné akce. Pokrývají okraje oken (±50, ±100, ±150, ±151), silový záběr
  bez výdrže, závod bez záběru (4. místo), `timeout` uprostřed závodu a `seed = 0`.
- Silový záběr: `gain` se násobí `powerPct` až po přičtení bonusu komba (`floor`).
- UI počítá časy všech `max_strokes` úderů předem; obě implementace kreslí hráčovu loď ve druhé
  dráze zleva a pohled drží její příď ve 42 % výšky hrací plochy.
