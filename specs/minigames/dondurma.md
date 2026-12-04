# Chyť zmrzlinu

**version: 1** · engine `arcade` · P0 · vektory `vectors/dondurma.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M9_ISTANBUL.md` bod 6 (místní hry, METROPOLE_PLAN 9.4
č. 88) · parita F-104 · jen Istanbul

## Účel

Pouliční zmrzlinář (fiktivní dospělý, stánek bez značky) podává na dlouhé tyči kornout s tuhou
zmrzlinou a na poslední chvíli ucukne nebo kornout otočí. Hráč ťukne, když je kornout opravdu
u ruky a stojí rovně. Osm kol; chybné ťuknutí stojí body a ruka se na chvíli stáhne. Obtížnost
1–5 = rychlost a počet fint. Simulace v celých tikách (60 za sekundu).

## Config

`content/tuning.yaml` → `minigames.dondurma`; ve vektoru
`{level, rounds, catchAt, nearTop, flipAt, moveTicks, windowTicks, pauseTicks, jitter, feintMin,
feintSpan, lockTicks, catchPoints, perfectBonus, missPenalty, starScores}`.

| klíč | význam | default |
|---|---|---|
| `rounds` | kol | 8 |
| `catch_at` | kornout je u ruky od polohy (0 = u zmrzlináře, 100 = v ruce) | 85 |
| `near_top` | kam dojede finta „ucuknutí“, obtížnost 1–5 | [55, 65, 72, 78, 82] |
| `flip_at` | od polohy se kornout při fintě „otočka“ otočí, obtížnost 1–5 | [50, 62, 70, 76, 80] |
| `move_ticks` | tiků na přiblížení a oddálení, obtížnost 1–5 | [40, 34, 28, 22, 18] |
| `window_ticks` | jak dlouho kornout opravdu drží u ruky, obtížnost 1–5 | [36, 28, 22, 16, 12] |
| `pause_ticks` | přestávka mezi pohyby, obtížnost 1–5 | [30, 26, 22, 18, 14] |
| `jitter` | náhodné prodloužení přestávky a přiblížení `rng(jitter + 1)` | 12 |
| `feint_min`, `feint_span` | fint v kole `feintMin + rng(feintSpan + 1)`, obtížnost 1–5 | [0, 1, 1, 2, 2], [1, 1, 2, 2, 3] |
| `lock_ticks` | po chybném ťuknutí je ruka stažená | 30 |
| `catch_points`, `perfect_bonus` | body za chycený kornout, bonus za kolo bez chyby | 100, 50 |
| `miss_penalty` | ztráta za chybné ťuknutí (skóre ne pod 0) | 30 |
| `star_scores` | skóre pro 3★, 2★, 1★ | [1000, 700, 400] |
| `tick_hz`, `time_cap_s` | jen UI | 60, 240 |

## Stav

```
{ tick, round, segs, seg, t, p, flip, lock, roundMiss, score, caught, misses, lost, over, rng }
```

- `round` = číslo kola 1…rounds; `segs` = scénář kola, pole `{from, to, ticks, flip, real}`;
  `seg` = index právě běžícího úseku, `t` = tiky v něm uběhlé.
- `p` = poloha kornoutu 0–100, `flip` = kornout je otočený.
- `lock` = tiky, než ruka smí znovu ťuknout; `roundMiss` = chybná ťuknutí v kole.
- `caught` = chycené kornouty, `misses` = chybná ťuknutí, `lost` = kola, kdy zmrzlinář kornout
  odnesl.
- `init`: `rng = Prng(seed)`, `round = 1`, scénář kola (viz níže), ostatní čísla 0,
  `flip = false`, `over = false`.

**Scénář kola** (`L = level − 1`; volání `rng` v tomto pořadí):

1. `feints = feintMin[L] + rng.nextInt(feintSpan[L] + 1)`.
2. Přestávka: `{from: 0, to: 0, ticks: pauseTicks[L] + rng.nextInt(jitter + 1), flip: false, real: false}`.
3. Pro každou fintu: `kind = rng.nextInt(2)`, `m = moveTicks[L] + rng.nextInt(jitter + 1)`;
   `kind = 0` (ucuknutí): `top = nearTop[L]`, `flip = false`; `kind = 1` (otočka): `top = 100`,
   `flip = true`. Úseky přiblížení `{0, top, m, flip, false}`, oddálení
   `{top, 0, moveTicks[L], flip, false}` a přestávka `{0, 0, pauseTicks[L] + rng.nextInt(jitter + 1), false, false}`.
4. Opravdová nabídka: `m = moveTicks[L] + rng.nextInt(jitter + 1)`; úseky `{0, 100, m, false, false}`,
   `{100, 100, windowTicks[L], false, true}`, `{100, 0, moveTicks[L], false, false}`.

Nový scénář: `segs` podle výše, `seg = 0`, `t = 0`, `p = 0`, `flip = false`, `roundMiss = 0`.

## Akce

- `{"by": "player", "op": "tap"}` – ťuknutí.
- `{"by": "player", "op": "tick", "n": int ≥ 1}`; `{"by": "timeout"}`.
- Po konci nelegální; jiné `by` nebo pole mimo rozsah → `IllegalAction`. `legalActions` → `[]`.

## Pravidla

### Tik (v tomto pořadí)

1. `tick += 1`; `lock > 0` → `lock −= 1`.
2. `t += 1`; úsek `u = segs[seg]`: `p = u.from + trunc((u.to − u.from) × t / u.ticks)` (k nule),
   `flip = u.flip a p ≥ flipAt[level − 1]`.
3. `t = u.ticks` → `seg += 1`, `t = 0`; po posledním úseku zmrzlinář kornout odnesl:
   `lost += 1` a další kolo.

### Ťuknutí

- `lock > 0` → nic se nemění (legální).
- `flip = false` a `p ≥ catchAt` → chyceno: `caught += 1`,
  `score += catchPoints + (roundMiss = 0 ? perfectBonus : 0)`, další kolo.
- Jinak chyba: `misses += 1`, `roundMiss += 1`, `score = max(0, score − missPenalty)`,
  `lock = lockTicks`.

### Další kolo

`round = rounds` → `over = true` (scénář se už nelosuje); jinak `round += 1` a nový scénář.

### timeout

`over = true`, nic jiného se nemění.

## AI

Bez soupeře; `aiAction` vrací `{by: "player", op: "tick", n: 1}`; `ai` nepoužívá.

## Výsledek a hvězdy

`{winner, stars, score, caught, misses, lost}`; hvězdy podle `starScores`, `winner = "player"` při
≥ 1★, jinak `"ai"`.

## UI

- Na výšku: nahoře stánek a zmrzlinář s dlouhou tyčí, dole ruka hráče. Kornout jede po tyči
  od zmrzlináře (`p = 0`) k ruce (`p = 100`); otočený kornout je dnem vzhůru.
- Ťuknutí kamkoli = `tap`; stažená ruka (`lock`) je zašedlá.
- Nahoře kolo (`dondurmaRound`) a chycené (`dondurmaCaught`), skóre ve stavovém řádku; toasty
  `dondurmaGot`, `dondurmaMiss`, `dondurmaGone`.

## Hraniční případy

- Opravdová nabídka je chytitelná už v přiblížení od `p ≥ catchAt` a ještě v oddálení, dokud
  `p ≥ catchAt`.
- Finta „ucuknutí“ nikdy nedojede do `catchAt`; otočený kornout chytit nejde ani v ruce.
- Ťuknutí ve stažené ruce nic nestojí ani nedá.

## Upřesnění v1

- Chycení v posledním kole i vypršení scénáře posledního kola ukončí hru hned; scénář se už
  nelosuje, `segs`, `seg`, `t`, `p` a `flip` zůstanou z posledního kola.
- Ťuknutí se posuzuje podle `p` a `flip` ve stavu (po posledním tiku), ne podle mezipoloh.
- `lock` se odečítá na začátku tiku: po `lockTicks` ticích je ruka znovu volná.
- Oddálení (`to < from`) zaokrouhluje `trunc` k nule, takže kornout je na `p = to` až v posledním
  tiku úseku.
- Po chycení začíná nové kolo hned v tomtéž stavu (`t = 0`, `p = 0`); první tik nového kola
  posune první přestávku.
