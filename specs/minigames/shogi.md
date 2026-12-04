# Šógi

**version: 1** · engine `board` · P0 · vektory `vectors/shogi.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M4_TOKIO.md` bod 6 (místní hry) · parita F-111 ·
jen Tokio

## Účel

Šógi v herně v Džinbóčó, zkrácené pro feed: minišógi (gogo šógi) na desce 5 × 5 s jedním
králem, zlatým, stříbrným, střelcem, věží a pěšcem na každé straně. Sebrané kameny přecházejí
do ruky a dají se vysadit zpět na desku. Hráč začíná a sedí dole, NPC nahoře.

Zjednodušení proti turnajovým pravidlům: proměna je **povinná a automatická**, není zákaz
matu vysazeným pěšcem (uchifuzume) ani opakování pozice (sennichite); místo něj strop půltahů.

## Config

`content/tuning.yaml` → `minigames.shogi`; ve vektoru `{aiDepth, aiErrorPct, maxPlies, fastPlies}`.

| klíč | význam | default |
|---|---|---|
| `ai_depth` | hloubka negamaxu v půltazích podle úrovně 1–5 | [1, 1, 2, 2, 3] |
| `ai_error_pct` | šance náhodného tahu | [40, 25, 12, 5, 0] |
| `max_plies` | po tolika půltazích je remíza | 120 |
| `fast_plies` | výhra do tolika půltahů = 3★ | 50 |
| `time_cap_s`, `ai_think_s` | jen UI | 480, 0,6 |

## Deska a stav

Pole `i = r × 5 + c`, řádek 0 nahoře (strana AI). `board` = řetězec 25 znaků: `.` prázdné,
velká písmena hráč, malá AI:

| znak | kámen | proměněný znak | proměněný kámen |
|---|---|---|---|
| `K` | král | – | – |
| `G` | zlatý | – | – |
| `S` | stříbrný | `E` | proměněný stříbrný (táhne jako zlatý) |
| `B` | střelec | `H` | kůň (střelec + o 1 pole rovně) |
| `R` | věž | `D` | drak (věž + o 1 pole šikmo) |
| `P` | pěšec | `T` | tokin (táhne jako zlatý) |

Start `"rbsgk....p.....P....KGSBR"` (dole zleva K G S B R, pěšec před králem; AI zrcadlově).

```
{ board, hand: [int], aiHand: [int], turn, plies, over, winner, byCount, rng }
```

- `hand`, `aiHand` = počty kamenů v ruce v pořadí `[P, S, G, B, R]` (index `k` = druh vysazení).
- `turn` `"player"` | `"ai"`, start `"player"`; `plies` = odehrané půltahy;
  `winner` `""` | `"player"` | `"ai"` | `"draw"`.
- `rng = Prng(seed).state` (pravidla ho nepoužívají).

## Akce

- `{"by": strana, "from": i, "to": j}` – tah kamenem z pole `i` na pole `j`.
- `{"by": strana, "drop": k, "to": j}` – vysazení kamene druhu `k` z ruky na prázdné pole `j`.
- `{"by": "timeout"}` – kdykoli před koncem.
- `legalActions`: nejdřív tahy vzestupně podle `from`, pak `to`; potom vysazení vzestupně podle
  `drop`, pak `to`.

## Pravidla

- **Směr vpřed:** hráč `r − 1`, AI `r + 1`. Kroky o jedno pole (vpřed `f`, vzad `b`, do stran
  `s`): král všech 8; zlatý (i `E`, `T`) vpřed, šikmo vpřed, do stran, vzad (6); stříbrný vpřed
  a 4 šikmo (5); pěšec jen vpřed. Střelec klouže po úhlopříčkách, věž po řádku a sloupci (přes
  prázdná pole, zastaví se na prvním obsazeném, soupeřův kámen berou); kůň = střelec + 4 rovné
  kroky, drak = věž + 4 šikmé kroky.
- **Braní:** sebraný kámen přejde do ruky beroucího jako neproměněný (`T → P`, `E → S`,
  `H → B`, `D → R`). Krále nikdy nesebere (legální tahy ho nenechají v šachu).
- **Proměna:** tah kamenem `P`, `S`, `B` nebo `R`, který začne nebo skončí v poslední řadě
  soupeře (hráč řádek 0, AI řádek 4), kámen promění (vždy, automaticky). Vysazení nepromění.
- **Vysazení** druhu `k` s počtem > 0 na prázdné pole; pěšec ne do poslední řady soupeře a ne do
  sloupce, kde už strana má neproměněného pěšce (`P` / `p`). Vysazení odebere kámen z ruky.
- Tah i vysazení jsou legální, když po nich vlastní král není napaden.
- Po akci `plies += 1`, tah přejde.
- **Konec** (kontrola po každé akci, pro stranu nově na tahu): nemá legální akci → vyhrává
  táhnoucí (mat; v šógi i bez šachu); jinak `plies ≥ maxPlies` → `"draw"`.
- `timeout`: rozhoduje materiál (deska i ruka), víc vyhrává, shoda `"draw"`; `byCount = true`.

Hodnoty kamenů: `P` 1, `S` 5, `G` 6, `B` 8, `R` 10, `T` 6, `E` 6, `H` 11, `D` 13, `K` 0; kámen
v ruce má hodnotu svého neproměněného druhu.

## AI

`depth = aiDepth[level−1]`, `err = aiErrorPct[level−1]` (úroveň oříznutá na 1–5, hloubka < 1 se
bere jako 1). Stejná stavba jako `sachy.md` (AI a Upřesnění v1):

1. `r = ai.nextInt(100)` (los vždy); `r < err` → `legal[ai.nextInt(len)]`.
2. Jinak negamax s alfa-beta nad `legalActions` v jejich pořadí; z kořene se volí první akce
   s nejvyšší hodnotou (ostré `>`), alfa kořene roste od `−∞`; hodnota syna
   `= −uzel(syn, depth − 1, α = −∞, β = −alfa kořene)`.

Uzel (strana `s` na tahu, zbývá `d`, okno `α`, `β`): nejdřív legální akce; žádná →
`−(100000 + d)`; `plies ≥ maxPlies` → 0; `d = 0` → hodnocení; jinak `best = −∞`, pro každou akci
`v = −uzel(syn, d − 1, −β, −α)`, `v > best` → `best = v`, `best > α` → `α = best`, `α ≥ β` → řez;
vrací `best`. Hodnocení z pohledu `s`: `(materiál s − materiál soupeře) × 100`, materiál = deska
i ruka. `+∞ = 2³⁰`.

## Výsledek a hvězdy

`{winner, stars, score, byCount, player, ai, plies}` (`player`, `ai` = materiál). Výhra na
`timeout` → 1★; jinak `plies ≤ fastPlies` → 3★, jinak 2★. Remíza a prohra 0★.
`score = player × 10`.

## UI

- Deska 5 × 5 přes šířku telefonu (`color.shogi.board`, čáry `line`), kameny jako pětiúhelníky
  (`piece`, okraj `pieceEdge`) s kandži (`ink`, proměněné `promoted`): král 玉 (hráč) / 王 (AI),
  金, 銀, 角, 飛, 歩, と, 全, 馬, 龍. Kameny AI otočené o 180°. Kandži jsou glyfy kamenů jako
  šachové figury, ne text UI.
- Ruka hráče pod deskou, ruka AI nad ní: kameny s počtem (`shogiHand`).
- Klepnutí na vlastní kámen nebo kámen v ruce ukáže tečky legálních cílů (`dot`), klepnutí na
  cíl táhne; jinam zruší výběr. Poslední tah zvýrazněný (`last`).
- Nahoře materiál (`shogiMaterial`), při šachu krátce `shogiCheck`. Pauza a vzdání podle
  kontraktu.

## Hraniční případy

- Vysazený pěšec smí dát mat (zjednodušení bez uchifuzume).
- Pěšec vysazený do sloupce s vlastním tokinem (`T`) je legální (tokin není pěšec).
- Vysazený kámen v poslední řadě soupeře zůstane neproměněný; promění se dalším tahem
  (začíná v poslední řadě). Stříbrný, střelec a věž tam vysadit smí, pěšec ne.
- Strana bez legální akce prohrává i bez šachu.
