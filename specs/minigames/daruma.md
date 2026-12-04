# Daruma otoši

**version: 1** · engine `flick` · P0 · vektory `vectors/daruma.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M4_TOKIO.md` bod 6 (místní hry) · parita F-109 ·
jen Tokio

## Účel

Dřevěná hračka ze stánku v Asakuse: věžička z pěti barevných špalků, nahoře hlava Darumy.
Hráč kladívkem vyráží spodní špalek do strany tak, aby věž sjela o patro níž a nespadla.
Moc slabá rána špalek nevyrazí, moc silná rozkýve věž; každá rána věž rozhoupe a houpání
mezi ranami zčásti odezní. Tři věže za hru. Hraje se sám (jako Gorodki), AI nehraje.

Fyzika se nesimuluje (na rozdíl od Gorodek): rána je celočíselný model síly, okna a houpání,
takže stav je malý a vektory krátké.

## Config

`content/tuning.yaml` → `minigames.daruma`; ve vektoru `{level, towers, blocks, idealPower,
window, perfectW, goodW, jitter, settlePct, wobStep, weakWob, strongWob, strongStep, wobMax,
perfectPts, goodPts, okPts, clearBonus, starPct}`.

| klíč | význam | default |
|---|---|---|
| `towers` | věží za hru | 3 |
| `blocks` | vyrážecích špalků ve věži (bez hlavy) | 5 |
| `ideal_power` | ideální síla rány pro špalek lehký, střední, těžký | [30, 50, 70] |
| `window` | polovina okna síly, ve kterém špalek čistě vyletí, obtížnost 1–5 | [20, 16, 13, 10, 8] |
| `perfect_w`, `good_w` | odchylka od ideálu pro „přesně“ a „dobře“ | 3, 7 |
| `jitter` | rozptyl síly rány (ruka se chvěje), obtížnost 1–5 | [0, 1, 2, 3, 4] |
| `settle_pct` | kolik % houpání zbude do další rány | 60 |
| `wob_step` | houpání za bod odchylky čisté rány | 3 |
| `weak_wob` | houpání po slabé ráně (špalek zůstane) | 45 |
| `strong_wob`, `strong_step` | houpání po silné ráně: základ a za bod nad okno | 50, 4 |
| `wob_max` | při tolika houpání věž spadne | 100 |
| `perfect_pts`, `good_pts`, `ok_pts` | body za vyražený špalek | 100, 60, 30 |
| `clear_bonus` | body za věž dovedenou až k hlavě | 200 |
| `star_pct` | % maximálního skóre pro 3★, 2★, 1★ | [80, 55, 30] |
| `full_swipe` | délka tahu pro sílu 100 jako podíl šířky hrací plochy (‰, jen UI) | 600 |
| `time_cap_s` | jen UI | 240 |

## Stav

```
{ tower, blocks: [int], wob, strikes, knocked, perfect, good, ok, last, cleared, toppled,
  score, over, rng }
```

- `tower` = číslo věže 1…towers; `blocks` = váhy zbylých špalků odspodu (`blocks[0]` je spodní,
  na něj jde rána): 0 lehký, 1 střední, 2 těžký. Hlava v poli není.
- `wob` = houpání věže (≥ 0); `last` = výsledek poslední rány: 0 žádná, 1 přesně, 2 dobře,
  3 ujde, 4 slabá (špalek zůstal), 5 silná (vyletěl bez bodů).
- `strikes` = rány celkem, `knocked` = vyražené špalky celkem, `perfect`, `good`, `ok` = počty
  čistých ran, `cleared` = věže dovedené k hlavě, `toppled` = spadlé věže.
- **Nová věž:** `blocks[k] = rng.nextInt(3)` pro `k = 0 … blocks − 1` (v tomto pořadí), `wob = 0`.
- `init`: `rng = Prng(seed)`, `tower = 1`, nová věž, ostatní čísla 0, `over = false`.

## Akce

- `{"by": "player", "op": "strike", "power": int}` – rána do spodního špalku, `power ∈ [1, 100]`.
- `{"by": "timeout"}` – kdykoli před koncem.
- `legalActions` → `[]` (spojitá síla); legalitu ověřuje `apply`.

## Pravidla

### Rána

`L = level − 1` (úroveň oříznutá na 1–5).

1. `j = jitter[L]`; `p = power + rng.nextInt(2j + 1) − j` (los vždy, i při `j = 0`).
2. `d = p − idealPower[blocks[0]]`, `w = window[L]`.
3. Odeznění: `wob = wob × settlePct ÷ 100` (celočíselně dolů).
4. Podle `d`:
   - `d < −w` – **slabá**: `wob += weakWob`, špalek zůstane, `last = 4`.
   - `d > w` – **silná**: `wob += strongWob + (d − w) × strongStep`, špalek vyletí bez bodů,
     `last = 5`.
   - jinak **čistá**: `e = |d|`, `wob += e × wobStep`, špalek vyletí; `e ≤ perfectW` →
     `perfectPts`, `perfect += 1`, `last = 1`; `e ≤ goodW` → `goodPts`, `good += 1`, `last = 2`;
     jinak `okPts`, `ok += 1`, `last = 3`. Body se přičtou ke `score`.
   - Vyletěl-li špalek: odebere se `blocks[0]` (ostatní sjedou o patro), `knocked += 1`.
5. `strikes += 1`.
6. Konec věže: `wob ≥ wobMax` → věž spadla, `toppled += 1`; jinak `blocks` prázdné →
   `cleared += 1`, `score += clearBonus`. V obou případech `tower += 1`; `tower > towers` →
   `over = true` (`tower` zůstane `towers + 1`), jinak nová věž.

### timeout

`over = true`, nic jiného se nemění.

### Ostatní

- Rána po konci, jiné `by` nebo `op`, neceločíselná `power` nebo mimo `[1, 100]` →
  `IllegalAction`.
- `aiAction` vrací `{by: "player", op: "strike", power: idealPower[blocks[0]]}` (jen pro testy,
  AI nehraje; po konci `IllegalAction`).

## Výsledek a hvězdy

`maxScore = towers × (blocks × perfectPts + clearBonus)`, `pct = floor(score × 100 ÷ maxScore)`
(`maxScore > 0`, jinak 0).
`{winner, stars, score, pct, cleared, toppled, knocked}`: `stars` = 3 při `pct ≥ starPct[0]`,
2 při `≥ starPct[1]`, 1 při `≥ starPct[2]`, jinak 0; `winner = "player"` při ≥ 1★, jinak `"ai"`.

## UI

- Na výšku: stůl stánku dole, uprostřed věž špalků (barvy `color.daruma.light`, `medium`,
  `heavy`; těžší špalek je i o kus vyšší), nahoře hlava Darumy (`color.daruma.head`, obličej
  `face`) kreslená tvary, bez obrázku. Vlevo kladívko (`mallet`).
- Vstup: tah prstem vodorovně přes spodní špalek (oběma směry). Síla
  `power = clamp(round(|dx| × 100 × 1000 ÷ (fullSwipe × šířka plochy)), 1, 100)`, tedy délka
  tahu ku `full_swipe` ‰ šířky. Během tahu je pod věží měřák síly
  se značkou ideálu pro spodní špalek; po puštění prstu se pošle `strike`.
- Věž se kýve s výchylkou úměrnou `wob ÷ wobMax`; vyražený špalek odletí do strany, zbytek
  sjede; spadlá věž se překotí. Nápis rány `darumaPerfect`, `darumaGood`, `darumaOk`,
  `darumaWeak`, `darumaStrong`; věž `darumaTower`, spadlá `darumaToppled`, dokončená
  `darumaCleared`.
- Pauza a vzdání podle kontraktu.

## Hraniční případy

- Slabá rána nic nevyrazí, ale věž rozhoupe: pět slabých ran za sebou věž shodí.
- Silná rána, která věž neshodí, špalek vyrazí (bez bodů) a věž stojí dál.
- Poslední špalek vyražený ranou, po které `wob ≥ wobMax`, se počítá do `knocked`, ale věž
  spadla (bez `clearBonus`).
- Výsledná síla `p` po rozptylu může být mimo 1–100; počítá se s ní, jak je.
