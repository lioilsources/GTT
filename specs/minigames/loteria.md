# Lotería

**version: 1** · engine `cards` · P0 · vektory `vectors/loteria.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M22_MEXICO_CITY.md` bod 6 (místní hry, X8, rozhodnutí Ol1na
2026-12-18) · parita F-210 · jen Mexico City

## Účel

Mexická lotería u stolu na náměstí: vyvolávač („gritón“) otáčí karty jednu po druhé, hráči pokládají fazole
na shodné obrázky své tabulky 4 × 4 a kdo první složí obrazec, zakřičí „¡Lotería!“. Hraje se proti třem NPC
u jednoho stolu na tři kola. Vlastní text pravidel tradiční hry.

**Vlastní sada karet, ne chráněná klasická sada.** 54 karet má vlastní náměty a jména (zvířata, jídlo,
hračky, věci a příroda Mexico City), nepřebírá jména ani kresby žádné vydané sady. Obrázky jsou vlastní
(Qwen-Image, `tools/art/make_loteria.py`), bez textu, čísel, rámečků a log (R10); jméno karty píše klient
z `i18n/`.

**Není to hazard (R11, `casino_like: false`):** žádný vklad, žádná sázka, žádná výhra v penězích ani
v herní měně podle vkladu. Hraje se o kola; odměna je jako u každé minihry jen podle hvězd. Lotería se
v Mexiku hraje v rodinách a ve škole jako obrázkové bingo; tady je to hra na pozornost a rychlost.

**Zjednodušení:** fazoli jde položit jen na kartu, která právě leží u vyvolávače (karta, která přejde
bez fazole, je propadlá); vítězí kterýkoli z 16 obrazců (níže), ne obrazec vyhlášený předem; bez „versos“
(hádanek vyvolávače).

## Config

`content/tuning.yaml` → `minigames.loteria`; ve vektoru camelCase stejné klíče bez klíčů UI.

| klíč | význam | default |
|---|---|---|
| `rivals` | NPC u stolu | 3 |
| `rounds` | kol v partii | 3 |
| `ai_miss_pct` | šance, že NPC přehlédne svou kartu, úroveň 1–5 | [40, 25, 14, 7, 3] |
| `star_wins` | vyhraných kol pro 3★ (výhra s méně koly 2★) | 3 |
| `cards` | jména karet 0–53 (id obrázků a klíčů `i18n`), jen UI | ajolote … organillo |
| `call_s` | jak dlouho leží karta u vyvolávače, úroveň 1–5, jen UI | [5.0, 4.5, 4.0, 3.5, 3.0] |
| `time_cap_s` | jen UI | 600 |

## Karty a tabulky

Karty 0–53, pořadí podle `cards`. Tabulka má 16 polí: pole `i` je řádek `i div 4`, sloupec `i mod 4`.
**Obrazce** (masky polí, pořadí je součást specifikace): 4 řádky (0–3), 4 sloupce (4–7), úhlopříčka
0, 5, 10, 15 (8), úhlopříčka 3, 6, 9, 12 (9), čtyři rohy 0, 3, 12, 15 (10), střed 5, 6, 9, 10 (11),
a 2 × 2 v rozích: 0, 1, 4, 5 (12), 2, 3, 6, 7 (13), 8, 9, 12, 13 (14), 10, 11, 14, 15 (15).
Celkem 16 obrazců, indexy 0–15. Tabulka je hotová, když nějaký obrazec má všechna pole s fazolí.

## Stav

```
{ boards, marks, deck, called, round, phase, wins, winner, shape, beans, misses, fouls, over, rng }
```

- Místa: 0 hráč, 1..`rivals` NPC. `boards[s]`: 16 karet tabulky místa `s` (pole v pořadí).
  `marks[s]`: bitová maska fazolí (bit `i` = pole `i`).
- `deck`: 54 karet v pořadí vyvolávání, `called`: kolik je jich venku; **karta u vyvolávače** je
  `deck[called − 1]`.
- `round`: číslo kola od 1. `phase`: `"play"` nebo `"score"`. `wins[s]`: vyhraná kola.
- `winner`: vítěz kola (místo), −1 v běžícím kole i v kole bez vítěze. `shape`: index obrazce vítěze, jinak −1.
- Hráčovy čítače za celou partii: `beans` (správně položené fazole), `misses` (jeho karty, které přešly bez
  fazole), `fouls` (fazole na špatné pole a falešné „¡Lotería!“).

## Akce

`{"by": "player", "op": "mark", "cell": i}`, `{"by": "player", "op": "loteria"}`,
`{"by": "ai", "op": "call", "marks": [b1, …]}` (tah vyvolávače, níže), `{"by": "player", "op": "next"}`,
`{"by": "timeout"}`.

## Pravidla

- **init:** `r = Prng(seed)`, `rng = r.state`, `round = 1`, `wins` nuly, čítače nuly, kolo.
- **Kolo:** z `rng`: pro každé místo `s = 0..rivals` `boards[s] = shuffle([0..53])[0..16)` (každé místo
  zamíchá nové pole 0..53), pak `deck = shuffle([0..53])`. `marks` nuly, `called = 1`, `phase = "play"`,
  `winner = shape = −1`.
- **`legalActions`:** v `"play"` `mark` pro každé pole bez fazole vzestupně, pak `loteria`; v `"score"` `next`.
  Tah vyvolávače `call` není v seznamu: dělá ho strana `ai` (UI po `call_s`, vektor `{"by": "ai", "level": L}`).
- **`mark`** (pole bez fazole): je-li na poli karta u vyvolávače, fazole se položí a `beans += 1`; byla-li
  karta pole už vyvolaná dřív, nestane se nic (pozdě); jinak `fouls += 1`.
- **`loteria`:** má-li hráčova tabulka hotový obrazec, hráč vyhrává kolo (první hotový obrazec v pořadí
  indexů); jinak `fouls += 1`.
- **`call`** (`marks` má `rivals` booleanů): každé NPC `s` s `marks[s − 1]` a kartou u vyvolávače na tabulce
  na ni položí fazoli (jinak nic). Má-li hráč kartu u vyvolávače na tabulce bez fazole, `misses += 1`.
  Pak má-li některé NPC hotový obrazec, vyhrává kolo to s nejnižším `s` (NPC volá samo). Jinak, je-li
  `called = 54`, kolo končí bez vítěze; jinak `called += 1`.
- **Výhra kola:** `wins[s] += 1`, `winner = s`, `shape` = první hotový obrazec, `phase = "score"`.
  Kolo bez vítěze: `phase = "score"`, `winner = −1`.
- **`next`:** je-li `round = rounds`, `over = true`; jinak `round += 1` a nové kolo.
- **`timeout`:** `over = true`; platí dosavadní `wins`.

Hráč vyhrává remízu na stejné kartě: NPC rozhoduje až tahem vyvolávače, hráč může zakřičet dřív.

## AI

`aiAction` jen ve `"play"`: pro `s = 1..rivals` vzestupně: je-li karta u vyvolávače na tabulce `s` bez
fazole, `b = ai.nextInt(100) ≥ aiMissPct[level − 1]` (jinak `b = false` bez losu). Vrací
`{"by": "ai", "op": "call", "marks": [b…]}`. AI nečte hráčovu tabulku.

## Výsledek a hvězdy

`{winner, stars, score, wins}`. `top = max(wins[1..])`, `d = wins[0] − top`: `> 0` `"player"`, `= 0`
`"draw"`, jinak `"ai"`. Hráč vyhrál: `wins[0] ≥ starWins` 3★, jinak 2★; remíza s aspoň jedním vyhraným
kolem 1★; jinak 0★. `score = max(0, 10 · wins[0] + beans − fouls)`.

## UI

- Nahoře tři NPC: jméno, vyhraná kola a malá tabulka 4 × 4 jen s fazolemi (karty NPC nejsou vidět). Uprostřed
  karta u vyvolávače velká s obrázkem a jménem, pod ní ubíhající proužek `call_s` a dvě předchozí karty
  malé. Dole hráčova tabulka 4 × 4 s obrázky; ťuknutí položí fazoli. Velké tlačítko „¡Lotería!“.
- Špatné pole krátce zčervená, pozdní ťuknutí jen zablikne. Obrazec se nezvýrazní, dokud hráč nezakřičí;
  po výhře kola se vítězný obrazec orámuje (u NPC se ukáže jeho tabulka s obrázky).
- Obrázek karty `assets/minigames/loteria/<id>.png` (`metro sync`); chybí-li, karta je barevná plocha se
  jménem. Jméno karty je španělsky v obou jazycích (`loteriaCard_<id>`).
- Mezi koly list s vítězem kola a tlačítkem Další kolo / Výsledek.

## Hraniční případy

- Kolo může skončit bez vítěze, když všichni přehlédli dost karet; těch 54 karet pak dojde.
- Falešné „¡Lotería!“ jen přičte chybu, kolo pokračuje.
- Dvě NPC hotová na stejné kartě: vyhrává nižší místo.
- Karta je na tabulce nejvýš jednou; různá místa mohou mít stejné karty.
