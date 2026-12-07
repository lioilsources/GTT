# Čínské šachy (xiangqi)

**version: 1** · engine `board` · P0 · vektory `vectors/xiangqi.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M11_HONGKONG.md` bod 6 (místní hry), METROPOLE_PLAN
9.4 č. 93 · parita F-144 · jen Hongkong

## Účel

Xiangqi na kamenném stolku v parku: úplná pravidla (palác, řeka, generálové se nesmí vidět, dělo
bere přes jeden kámen). Hráč hraje červenými, začíná a sedí dole; NPC černými nahoře. Místo
pravidel o věčném šachu a opakování je strop půltahů. Stavba jako `shogi.md` a `sachy.md`.

## Config

`content/tuning.yaml` → `minigames.xiangqi`; ve vektoru `{aiDepth, aiErrorPct, maxPlies, fastPlies}`.

| klíč | význam | default |
|---|---|---|
| `ai_depth` | hloubka negamaxu v půltazích podle úrovně 1–5 | [1, 1, 2, 2, 3] |
| `ai_error_pct` | šance náhodného tahu | [40, 25, 12, 5, 0] |
| `max_plies` | po tolika půltazích je remíza | 200 |
| `fast_plies` | výhra do tolika půltahů = 3★ | 80 |
| `time_cap_s`, `ai_think_s` | jen UI | 600, 0,6 |

## Deska a stav

Průsečík `i = r × 9 + c`, 10 řádků × 9 sloupců, řádek 0 nahoře (strana AI). `board` = řetězec
90 znaků: `.` prázdné, velká písmena hráč (červený), malá AI (černý):

| znak | kámen | hodnota |
|---|---|---|
| `K` | generál | 0 |
| `A` | rádce | 2 |
| `E` | slon | 2 |
| `H` | kůň | 4 |
| `R` | vůz | 9 |
| `C` | dělo | 4 |
| `P` | voják | 1, za řekou 2 |

Start:

```
rheakaehr
.........
.c.....c.
p.p.p.p.p
.........
.........
P.P.P.P.P
.C.....C.
.........
RHEAKAEHR
```

(řetězec = řádky za sebou). Řeka leží mezi řádky 4 a 5: strana hráče jsou řádky 5–9, strana AI
0–4. Palác = sloupce 3–5, řádky 7–9 (hráč), 0–2 (AI).

```
{ board, turn, plies, over, winner, byCount, rng }
```

- `turn` `"player"` | `"ai"`, start `"player"`; `plies` = odehrané půltahy;
  `winner` `""` | `"player"` | `"ai"` | `"draw"`.
- `rng = Prng(seed).state` (pravidla ho nepoužívají).

## Akce

- `{"by": strana, "from": i, "to": j}` – tah kamenem z `i` na `j`.
- `{"by": "timeout"}` – kdykoli před koncem.
- `legalActions`: vzestupně podle `from`, pak `to`.

## Pravidla

Směr vpřed: hráč `r − 1`, AI `r + 1`. Cíl nesmí být vlastní kámen; soupeřův kámen na cíli se
sebere (kromě děla, viz níže).

- **Generál:** o jedno pole rovně (4 směry), jen v paláci.
- **Rádce:** o jedno pole šikmo, jen v paláci.
- **Slon:** o dvě pole šikmo; mezipole („oko“) musí být prázdné; nesmí přes řeku (zůstává na
  své straně).
- **Kůň:** o jedno pole rovně a pak o jedno šikmo dál od výchozího (8 cílů); první pole
  („noha“) musí být prázdné.
- **Vůz:** klouže po řádku a sloupci přes prázdná pole, zastaví se na prvním obsazeném (soupeřův
  bere).
- **Dělo:** bez braní klouže jako vůz jen na prázdná pole; bere přes právě jeden kámen
  („plentu“, libovolné barvy) v řádku nebo sloupci: první kámen za plentou, je-li soupeřův.
- **Voják:** o jedno pole vpřed; po překročení řeky (hráč řádek ≤ 4, AI řádek ≥ 5) i o jedno
  do strany. Nikdy zpět, neproměňuje se.
- **Generálové se nevidí:** stojí-li oba generálové v jednom sloupci bez kamene mezi nimi, je
  strana, která tak táhla, v šachu (tah je nelegální).
- **Šach:** generál strany je napaden soupeřovým kamenem, nebo generálové se vidí. Tah je
  legální, když po něm vlastní generál není v šachu.
- Po tahu `plies += 1`, tah přejde.
- **Konec** (kontrola po každém tahu, pro stranu nově na tahu): nemá legální tah → vyhrává
  táhnoucí (mat i pat prohrává); jinak `plies ≥ maxPlies` → `"draw"`.
- `timeout`: rozhoduje materiál na desce, víc vyhrává, shoda `"draw"`; `byCount = true`.

## AI

`depth = aiDepth[level−1]`, `err = aiErrorPct[level−1]` (úroveň oříznutá na 1–5, hloubka < 1 se
bere jako 1). Stejně jako `shogi.md`:

1. `r = ai.nextInt(100)` (los vždy); `r < err` → `legal[ai.nextInt(len)]`.
2. Jinak negamax s alfa-beta nad `legalActions` v jejich pořadí; z kořene se volí první akce
   s nejvyšší hodnotou (ostré `>`), alfa kořene roste od `−∞`; hodnota syna
   `= −uzel(syn, depth − 1, α = −∞, β = −alfa kořene)`.

Uzel (strana `s` na tahu, zbývá `d`, okno `α`, `β`): nejdřív legální tahy; žádný →
`−(100000 + d)`; `plies ≥ maxPlies` → 0; `d = 0` → hodnocení; jinak `best = −∞`, pro každý tah
`v = −uzel(syn, d − 1, −β, −α)`, `v > best` → `best = v`, `best > α` → `α = best`, `α ≥ β` → řez;
vrací `best`. Hodnocení z pohledu `s`: `(materiál s − materiál soupeře) × 100`. `+∞ = 2³⁰`.
Rozpočet AI je hloubka (počet půltahů), ne čas.

## Výsledek a hvězdy

`{winner, stars, score, byCount, player, ai, plies}` (`player`, `ai` = materiál). Výhra na
`timeout` → 1★; jinak `plies ≤ fastPlies` → 3★, jinak 2★. Remíza a prohra 0★.
`score = player × 10`.

## UI

- Deska na výšku: 9 × 10 průsečíků přes šířku telefonu (`color.xiangqi.board`, čáry `line`),
  řeka jako pruh bez nápisu (`river`), úhlopříčky v obou palácích.
- Kameny jako kotouče (`piece`, okraj `pieceEdge`) se znakem v barvě strany (`red` hráč, `black`
  AI): generál 帥 / 將, rádce 仕 / 士, slon 相 / 象, kůň 傌 / 馬, vůz 俥 / 車, dělo 炮 / 砲, voják
  兵 / 卒. Znaky jsou obrázky kamenů jako kandži šógi, kreslí je systémové písmo s CJK, ne text
  UI. Kameny AI se neotáčí (stejně jako v parku čte stůl jeden hráč).
- Klepnutí na vlastní kámen ukáže tečky legálních cílů (`dot`), klepnutí na cíl táhne; jinam
  zruší výběr. Poslední tah zvýrazněný (`last`), vybraný kámen `highlight`.
- Nahoře materiál (`xiangqiMaterial`), při šachu krátce `xiangqiCheck`. Pauza a vzdání podle
  kontraktu.

## Upřesnění (oproti turnajovým pravidlům)

- Bez pravidel o věčném šachu, věčném honění a opakování pozice; místo nich strop `maxPlies`.
- Pat prohrává strana bez tahu (jako v xiangqi obvykle).
- Materiál pro `timeout` a hodnocení AI: voják za řekou má 2 (na své straně 1).
