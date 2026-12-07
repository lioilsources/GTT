# Futevôlei

**version: 1** · engine `sport` · P0 · vektory `vectors/futevolei.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M10_RIO.md` bod 6 (místní hry, METROPOLE_PLAN 9.4
č. 95) · parita F-122 · jen Rio

## Účel

Plážový nohejbal z Copacabany: volejbal přes síť bez rukou, jen nohama, hrudí a hlavou. Staví
na `nohejbal` (`specs/minigames/nohejbal.md` v1): souboj jeden na jednoho, hráč tahem prstem volí,
kam soupeři do pole míč posílá. Navíc proti nohejbalu:

- **Poloha v písku:** kdo míč vrátí, stojí tam, kde ho zpracoval; než přiletí další míč, vrátí se
  jen část cesty ke středu (písek zpomaluje). Míč se proto vyplatí posílat daleko od soupeře.
- **Únava ve výměně:** s každým úderem výměny se dosah obou zkracuje (`sandDrag`).
- **Podání z písku:** první úder výměny má větší rozptyl (`serveExtra`).

## Hřiště

Každá polovina je obdélník `x ∈ [−halfWidth, halfWidth]`, `y ∈ [0, depth]` (cm, y od sítě
dozadu). Střed poloviny je `(0, depth div 2)` (celočíselné dělení). Hráč i soupeř začínají každou
výměnu na středu své poloviny.

## Config

`content/tuning.yaml` → `minigames.futevolei`; ve vektoru
`{halfWidth, depth, winPoints, winBy, maxPoints, scatter, serveExtra, aiScatter, aiReach,
playerReach, reachMin, sandDrag, recover, aiRecover, aiMargin, aiSmart, starMargins}`.

| klíč | význam | default |
|---|---|---|
| `half_width`, `depth` | polovina hřiště (cm) | 450, 900 |
| `win_points`, `win_by`, `max_points` | hraje se do 12 s rozdílem 2, nejvýš do 15 | 12, 2, 15 |
| `scatter` | rozptyl hráče pro obtížnost 1–5 (cm) | [40, 55, 70, 85, 100] |
| `serve_extra` | přídavek k rozptylu při podání (oba) | 40 |
| `ai_scatter` | rozptyl soupeře pro obtížnost 1–5 | [160, 130, 100, 80, 60] |
| `ai_reach` | dosah soupeře z jeho polohy, obtížnost 1–5 | [420, 450, 480, 510, 540] |
| `player_reach` | dosah hráče z jeho polohy | 520 |
| `reach_min` | dosah nikdy neklesne pod | 260 |
| `sand_drag` | o kolik se dosah zkrátí za každý úder výměny | 20 |
| `recover` | kolik % cesty ke středu hráč urazí mezi údery | 50 |
| `ai_recover` | totéž pro soupeře, obtížnost 1–5 | [30, 40, 50, 60, 70] |
| `ai_margin` | jak daleko od čar soupeř míří | [220, 180, 140, 110, 80] |
| `ai_smart` | % úderů, kdy soupeř míří do rohu nejdál od hráče, obtížnost 1–5 | [10, 25, 40, 60, 80] |
| `star_margins` | náskok bodů pro 3★, 2★, 1★ | [6, 3, 1] |
| `flick_mm_per_px`, `time_cap_s` | jen UI (cm na pixel tahu, strop) | 2.0, 360 |

## Stav

```
{ playerPts, aiPts, turn, server, rally, px, py, ax, ay, lastShot, over, rng }
```

Jako nohejbal; navíc `px, py` = poloha hráče v jeho polovině a `ax, ay` = poloha soupeře v jeho
polovině (cm, y od sítě). `init`: body 0, `turn = server = "player"`, `rally = 0`, obě polohy na
středu poloviny, `lastShot = {by: "", x: 0, y: 0, in: false, reached: false}`, `over = false`,
`rng = Prng(seed)`.

## Akce

`{"by": "player" | "ai", "x": int, "y": int, "level": int}` – míření do soupeřovy poloviny (cm)
a obtížnost (`level` ∈ 1…5; i u hráče vybírá dosah a zotavení soupeře); `{"by": "timeout"}`.

## Pravidla

`legalActions` vrací prázdné pole; `apply` odmítne akci strany mimo tah, necelá čísla, `level`
mimo 1…délka `scatter` / `aiScatter` / `aiReach` a akci po konci.

Úder strany `by` (přijímající strana = druhá, `L = level − 1`):

1. Rozptyl `s = (by = player ? scatter : aiScatter)[L]`, při podání (`rally = 0`) `s += serveExtra`.
   Dopad `x' = x + rng.nextInt(2s + 1) − s`, pak `y' = y + rng.nextInt(2s + 1) − s`
   (stejné jako `scatterShot` nohejbalu). `in = |x'| ≤ halfWidth a 0 ≤ y' ≤ depth`.
2. Přijímající se vrátí ke středu: `q = by = player ? aiRecover[L] : recover`,
   `rx += trunc((0 − rx) × q / 100)`, `ry += trunc((depth div 2 − ry) × q / 100)` (k nule).
   Tento krok platí vždy, i u míče mimo.
3. Dosah přijímajícího `R = max(reachMin, base − sandDrag × rally)`, `base = aiReach[L]` (míč
   od hráče) nebo `playerReach` (míč od soupeře). `reached = in a (x' − rx)² + (y' − ry)² ≤ R²`.
4. `reached` → přijímající stojí na dopadu (`rx = x'`, `ry = y'`), `turn` = přijímající,
   `rally += 1`.
5. Jinak bod: míč mimo (`!in`) je bod přijímajícího, míč v poli mimo dosah bod útočníka. Po bodu
   podává vítěz (`server = turn = vítěz`), `rally = 0` a obě polohy zpět na střed.
6. Konec: strana s `≥ winPoints` a náskokem `≥ winBy`, nebo kdo první dosáhne `maxPoints` →
   `over = true`. `timeout`: `over = true`, nic jiného se nemění.

`lastShot = {by, x: x', y: y', in, reached}` po každém úderu.

## AI

`aiAction(s, level, ai)`, `m = aiMargin[L]`. Rohy hráčovy poloviny `k = 0…3`:
`cx(k) = (k mod 2 = 0 ? −1 : 1) × (halfWidth − m)`, `cy(k) = k < 2 ? m : depth − m` (jako nohejbal).

1. `k = ai.nextInt(4)`, pak `smart = ai.nextInt(100) < aiSmart[L]` (obě čísla se táhnou vždy).
2. `smart` → `k` = roh s největším `(cx − px)² + (cy − py)²` (při shodě nižší `k`).
3. Akce `{by: "ai", x: cx(k), y: cy(k), level}`.

## Výsledek a hvězdy

`{winner, stars, score, playerPts, aiPts}`, `score = playerPts`; vítěz podle bodů (`"draw"` jen
po `timeout` při shodě), hvězdy podle `starMargins` jako u Kuliček a nohejbalu.

## UI

- Na výšku, pohled shora na plážové hřiště (písek, síť napříč), soupeř nahoře, hráč dole.
  Bez rukou: postavičky kreslí jen tělo a nohy, žádné odbití rukou.
- Tah prstem nahoru od hráče = míření (jako nohejbal, `flick_mm_per_px`). Kruh dosahu kolem obou
  postav ukazuje aktuální `R` z polohy po návratu (zmenšuje se s výměnou).
- Přijímající doběhne na dopad míče, při bodu se oba vrátí na střed.
- Stavový řádek `futevoleiScore`; tah `yourTurn` / `opponentTurn`, po bodu `roundWon` /
  `roundLost`; při podání `futevoleiServe`.

## Hraniční případy

- Míč mimo dosah, ale mimo pole, je bod přijímajícího (jako nohejbal).
- Únava se počítá z `rally` před úderem: podání se přijímá plným dosahem.
- Návrat ke středu probíhá i u podání, ale obě polohy jsou tehdy na středu, takže se nemění.

## Časový strop

6 min (`minigames.futevolei.time_cap_s`).

## Upřesnění v1

- Návrat ke středu (krok 2) počítá z polohy ve stavu před úderem a do stavu se zapíše jen při
  `reached` (jako poloha na dopadu); po bodu jsou obě polohy na středu, takže se mezikrok neukládá.
- Dosah při podání používá `rally = 0`, tedy plný dosah; únava začíná druhým úderem výměny.
- `aiAction` počítá vzdálenost rohů od hráčovy polohy ve stavu (`px, py`), ne od polohy po návratu.
- Při shodě vzdáleností vyhrává nižší `k` (porovnání `>`), v praxi jen při hráči přesně na ose.
