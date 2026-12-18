# Mak ruk (thajské šachy)

**version: 1** · engine `board` · P0 · vektory `vectors/makruk.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M27_BANGKOK.md` bod 6 (místní hry, X8, rozhodnutí Ol1na
2026-12-18) · parita F-220 · jen Bangkok

## Účel

Mak ruk na stolku u pouličního stánku v soi: thajské šachy na desce 8 × 8, jak se hrají u kávy
a u stánků s nudlemi. Hráč hraje světlými kameny zespodu a začíná, NPC tmavými nahoře. Pravidla
tahů jsou úplná (khun, met, khon, ma, rua, bia s proměnou na třetí řadě soupeře); počítací
pravidla jsou zjednodušená (níže), aby se partie vešla do feedu. Stavba jako `xiangqi.md`
a `sachy.md` (stav jako řetězec desky, negamax s alfa-beta, rozpočet AI v půltazích).

**Kameny kreslí klient kódem** jako abstraktní soustružené figurky (tvary níže), bez písma, portrétů
a symbolů. Khun je obyčejná herní figurka (X7: žádné královské symboly, koruny ani portréty).

## Config

`content/tuning.yaml` → `minigames.makruk`; ve vektoru
`{aiDepth, aiErrorPct, quietLimit, barePlies, maxPlies, fastPlies}`.

| klíč | význam | default |
|---|---|---|
| `ai_depth` | hloubka negamaxu v půltazích podle úrovně 1–5 | [1, 1, 2, 2, 3] |
| `ai_error_pct` | šance náhodného tahu | [40, 25, 12, 5, 0] |
| `quiet_limit` | tolik půltahů bez braní a bez tahu bií = remíza | 64 |
| `bare_plies` | strana se samotným khunem přežije tolik půltahů = remíza | 32 |
| `max_plies` | po tolika půltazích je remíza | 200 |
| `fast_plies` | výhra do tolika půltahů = 3★ | 70 |
| `time_cap_s`, `ai_think_s` | jen UI | 600, 0,6 |

## Deska a stav

Pole `i = r × 8 + c`, řádek 0 nahoře (strana AI). `board` = řetězec 64 znaků: `.` prázdné, velká
písmena hráč (světlý), malá AI (tmavý):

| znak | kámen | tah | materiál |
|---|---|---|---|
| `K` | khun | o jedno pole v 8 směrech | 0 |
| `M` | met | o jedno pole šikmo (4 směry) | 2 |
| `S` | khon | o jedno pole šikmo nebo o jedno rovně vpřed (5 směrů) | 3 |
| `N` | ma | skokem jako šachový jezdec (±1, ±2), (±2, ±1) | 3 |
| `R` | rua | klouže po řádku a sloupci jako věž | 5 |
| `P` | bia | o jedno pole vpřed na prázdné, šikmo vpřed o jedno jen braním | 1 |

Start (khun hráče na sloupci 4, khun AI na sloupci 3, rozestavení je středově souměrné):

```
rnskmsnr
........
pppppppp
........
........
PPPPPPPP
........
RNSMKSNR
```

(řetězec = řádky za sebou).

```
{ board, turn, plies, quiet, bare, over, winner, byCount, rng }
```

- `turn` `"player"` | `"ai"`, start `"player"`; `plies` = odehrané půltahy; `quiet` = půltahy od
  posledního braní nebo tahu bií; `bare` = počítání samotného khuna (viz níže), start 0;
  `winner` `""` | `"player"` | `"ai"` | `"draw"`.
- `rng = Prng(seed).state` (pravidla ho nepoužívají).

## Akce

- `{"by": strana, "from": i, "to": j}` – tah kamenem z `i` na `j`.
- `{"by": "timeout"}` – kdykoli před koncem.
- `legalActions`: kameny vzestupně podle `from`, cíle jednoho kamene vzestupně podle `to`.

## Pravidla

Směr vpřed: hráč `r − 1`, AI `r + 1`. Cíl nesmí být vlastní kámen; soupeřův kámen na cíli se
sebere. Rua se zastaví na prvním obsazeném poli (soupeřův kámen bere), ostatní kameny nekloužou.

- **Proměna:** bia, která dojde na třetí řadu od soupeře (hráč řádek 2, AI řádek 5), se hned
  promění v met (`P` → `M`, `p` → `m`), i braním. Jiná proměna není.
- **Šach:** khun strany je napaden soupeřovým kamenem. Tah je legální, když po něm vlastní khun
  není v šachu. Chybějící khun se bere jako khun v šachu (ve hře nenastane).
- Po tahu `plies += 1`; `quiet = 0` při braní nebo tahu bií (i proměně), jinak `quiet + 1`.
- **Počítání samotného khuna:** má-li po tahu právě jedna strana na desce jen khuna,
  `bare = bare + 1`, jinak `bare = 0`.
- Tah přejde. **Konec** (kontrola po každém tahu, pro stranu nově na tahu, v tomto pořadí):
  1. nemá legální tah → při šachu vyhrává táhnoucí (mat), jinak `"draw"` (pat je v mak ruku remíza);
  2. na desce zbyli jen dva khunové → `"draw"`;
  3. `bare ≥ barePlies` → `"draw"`;
  4. `quiet ≥ quietLimit` → `"draw"`;
  5. `plies ≥ maxPlies` → `"draw"`.
- `timeout`: rozhoduje materiál na desce, víc vyhrává, shoda `"draw"`; `byCount = true`. Mění jen
  `over`, `byCount` a `winner`.

## AI

`depth = aiDepth[level−1]`, `err = aiErrorPct[level−1]` (úroveň oříznutá na 1–5, hloubka < 1 se
bere jako 1). Stejně jako `xiangqi.md`:

1. `r = ai.nextInt(100)` (los vždy); `r < err` → `legal[ai.nextInt(len)]`.
2. Jinak negamax s alfa-beta nad `legalActions` v jejich pořadí; z kořene se volí první akce
   s nejvyšší hodnotou (ostré `>`), alfa kořene roste od `−∞`; hodnota syna
   `= −uzel(syn, depth − 1, α = −∞, β = −alfa kořene)`.

Uzel (strana `s` na tahu, zbývá `d`, okno `α`, `β`; syn nese `plies`, `quiet` a `bare` spočtené
jako v `apply`): nejdřív legální tahy; žádný → v šachu `−(100000 + d)`, jinak 0; dva khunové,
`bare ≥ barePlies`, `quiet ≥ quietLimit` nebo `plies ≥ maxPlies` → 0; `d = 0` → hodnocení; jinak
`best = −∞`, pro každý tah `v = −uzel(syn, d − 1, −β, −α)`, `v > best` → `best = v`,
`best > α` → `α = best`, `α ≥ β` → řez; vrací `best`. Hodnocení z pohledu `s`: součet
`(materiál × 100 + postup bii × 10)` vlastních kamenů minus soupeřových; postup bii hráče
`= 5 − r`, AI `= r − 2`, ostatní kameny 0. `+∞ = 2³⁰`. Rozpočet AI je hloubka (počet půltahů),
ne čas.

## Výsledek a hvězdy

`{winner, stars, score, byCount, player, ai, plies}` (`player`, `ai` = materiál). Výhra na
`timeout` → 1★; jinak `plies ≤ fastPlies` → 3★, jinak 2★. Remíza a prohra 0★.
`score = player × 10`.

## UI

- Deska 8 × 8 přes šířku telefonu, jednobarevná dřevěná (`color.makruk.board`) s čarami mezi poli
  (`line`), bez šachovnicového střídání a bez nápisů; řady proměny (hráč řádek 2, AI řádek 5) jemně
  podbarvené (`zone`).
- Kameny kreslí klient kódem jako siluety v krabici 100 × 100 (x doprava, y dolů), všechny na
  podstavci `rect(24, 82, 52, 8)`. Hráč `light` s okrajem `lightEdge`, AI `dark` s okrajem
  `darkEdge`; kameny AI se neotáčí. Polygony:
  - bia: `(28,82) (32,70) (50,64) (68,70) (72,82)` (nízký plochý kotouč);
  - met: `(32,82) (40,56) (50,46) (60,56) (68,82)` (špičatá kupolka);
  - khon: `(28,82) (34,64) (40,64) (44,42) (50,32) (56,42) (60,64) (66,64) (72,82)` (stupňovitá
    špička);
  - ma: `(30,82) (34,62) (40,48) (35,38) (44,24) (56,20) (70,34) (68,44) (56,42) (60,58) (70,82)`
    (koňská hlava);
  - rua: trup `(20,82) (16,60) (30,64) (70,64) (84,60) (80,82)` a kajuta `(38,64) (38,50) (62,50)
    (62,64)` (loďka);
  - khun: `(30,82) (36,58) (42,58) (42,38) (38,38) (40,32) (60,32) (62,38) (58,38) (58,58) (64,58)
    (70,82)` a kulička nahoře, kruh `(50, 24)` poloměr 7 (abstraktní vysoká figurka, žádná koruna).
- Klepnutí na vlastní kámen ukáže tečky legálních cílů (`dot`), klepnutí na cíl táhne; jinam zruší
  výběr. Poslední tah zvýrazněný (`last`), vybraný kámen `highlight`.
- Nahoře materiál (`makrukMaterial`); běží-li počítání samotného khuna, místo něj
  `makrukCount` (`bare` / `barePlies`); při šachu krátce `makrukCheck`, při proměně krátce
  `makrukPromote`. Pauza, vzdání a místo u stolu podle kontraktu (host hraje světlými, host
  u stolu tmavými s otočenou deskou, jako `xiangqi`).

## Upřesnění (oproti pravidlům Thajské šachové asociace)

- **Počítací pravidla zjednodušená** pro krátkou partii do feedu. Místo počítání cti desky (64 tahů
  bez bií, počítá slabší strana) platí `quiet_limit` půltahů bez braní a bez tahu bií pro obě
  strany. Místo počítání cti kamenů (8–64 tahů podle nejsilnějšího zbylého kamene silnější strany,
  počítá se od počtu kamenů na desce) platí jedno číslo `bare_plies` půltahů od chvíle, kdy jedné
  straně zbyl jen khun. Výsledek se nemění (remíza, když silnější strana nedá mat včas), hráč jen
  nemusí znát tabulku.
- Bez úvodního prvního tahu khuna a metu jako jezdce (staré varianty) a bez opakování pozice; místo
  opakování strop `max_plies`.
- Proměněná bia je obyčejný met (v materiálu i hodnocení 2); na desce se od metu neliší (ve
  skutečnosti se obrací na druhou stranu).
- Pat je remíza (v mak ruku obvykle), na rozdíl od xiangqi.
