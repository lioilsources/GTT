# Mahjong

**version: 1** · engine `tiles` · P0 · vektory `vectors/mahjong.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M11_HONGKONG.md` bod 6 (místní hry), METROPOLE_PLAN 9.4
č. 92 · parita F-143 · jen Hongkong

## Účel

Zjednodušený hongkongský mahjong v herně v boční uličce: 136 kamenů bez květin, hráč proti třem NPC.
Kdo první složí čtyři sady a pár (nebo sedm párů), vyhrál; body (fan) za ruku dají hvězdy.
Stavba jako Okey (`okey.md`): stůl o čtyřech místech, NPC rozhodují jen podle stavu a vlastního PRNG.

## Config

`content/tuning.yaml` → `minigames.mahjong`; ve vektoru `{aiErrorPct, claimGain, bigFan}`.

| klíč | význam | default |
|---|---|---|
| `ai_error_pct` | šance náhodné legální akce NPC podle obtížnosti 1–5 | [40, 25, 12, 5, 0] |
| `claim_gain` | o kolik musí volání odhozu zvednout hodnotu ruky, aby ho NPC udělalo | 8 |
| `big_fan` | výhra hráče s aspoň tolika fan = 3★, jinak 2★ | 3 |
| `time_cap_s`, `ai_think_s` | jen UI | 600, 0,6 |

## Kameny

Kámen `t` 0–135, druh `k = t div 4` (každý druh čtyřikrát):

| `k` | druh |
|---|---|
| 0–8 | kruhy 1–9 |
| 9–17 | bambusy 1–9 |
| 18–26 | znaky 1–9 |
| 27–30 | větry východ, jih, západ, sever |
| 31–33 | draci červený, zelený, bílý |

Barva `suit = k div 9` pro `k < 27` (0 kruhy, 1 bambusy, 2 znaky), číslo `n = k mod 9 + 1`;
`k ≥ 27` jsou čestné kameny (bez barvy a čísla). `cnt[34]` = počty druhů v sadě kamenů.

## Stav

```
{ hands, melds, wall, discards, dealer, turn, phase, fresh, last, from, asked,
  over, winner, how, fan, rng }
```

- Místa 0–3, 0 je hráč, 1–3 NPC, tah po směru 0 → 1 → 2 → 3 → 0. Místo 1 sedí hráči vpravo,
  2 naproti, 3 vlevo.
- `hands[i]` skryté kameny vzestupně; `melds[i]` vyložené sady v pořadí vyložení, sada
  `{"type", "tiles"}`: `type` `"chow"` (postupka), `"pung"` (trojice), `"kong"` (otevřená čtveřice),
  `"ckong"` (skrytá čtveřice), `tiles` vzestupně. Každá sada se počítá jako jedna ze čtyř sad
  (čtveřice má o kámen víc, proto se za ni dobírá).
- `wall` zeď (bere se zepředu), `discards[i]` odhozy místa `i` (poslední je nejnovější; vzatý
  odhoz se z nich odebere).
- `phase` `"discard"` (místo `turn` odhazuje) nebo `"claim"` (ostatní se ptají na odhoz `last`
  místa `from`); `fresh` = poslední kámen místa na tahu přišel ze zdi (rozdání, dobrání,
  náhrada za čtveřici), jen pak smí vyhrát vlastním dobráním; `asked` = místa, která se ještě
  rozhodují o odhozu, v pořadí dotazu.
- `winner` = místo vítěze, nebo −1; `how` `""` během hry, pak `"self"` (vlastní dobrání),
  `"discard"` (cizí odhoz), `"wall"` (došla zeď) nebo `"timeout"`; `fan` body vítězné ruky, jinak 0.
- **init:** `r = Prng(seed)`; `deck = r.shuffle([0 … 135])`; `dealer = r.nextInt(4)`.
  Kámen `deck[j]`, `j` 0–52, dostane místo `(dealer + j) mod 4` (rozdávající má 14), zbytek je
  `wall` (83). `turn = dealer`, `phase = "discard"`, `fresh = true`, `last = −1`, `from = −1`,
  `asked = []`, `rng = r.state` (dál se nepoužije).

## Ruka a výhra

- **Sady:** postupka (`chow`) = tři po sobě jdoucí čísla jedné barvy (9 → 1 nenavazuje, čestné
  kameny ne); trojice (`pung`) = tři kameny jednoho druhu; čtveřice (`kong`) = čtyři.
- `shape(skryté)` = nejvíc kamenů, které jdou zároveň rozložit do trojic, postupek a nejvýš
  jednoho páru. Přesné hledání: nejnižší druh `k` s `cnt[k] > 0` (žádný → 0); maximum z
  trojice `k` (`cnt ≥ 3`, 3 + zbytek), postupky `k, k+1, k+2` (barevný, `n ≤ 7`, oba vyšší
  druhy v ruce, 3 + zbytek), páru `k` (pár ještě nepoužitý, `cnt ≥ 2`, 2 + zbytek) a `k` mimo
  sady (jeden kámen `k` stranou, 0 + zbytek). Nejvýš 14 kamenů, hledání je úplné.
- **Výherní ruka:** skryté kameny `h` (s počtem sad `m`) mají `len(h) = 3 · (4 − m) + 2` a
  `shape(h) = len(h)` (čtyři sady a pár), nebo **sedm párů**: `m = 0`, 14 kamenů, sedm různých
  druhů po dvou.

## Fan (body za výherní ruku)

Součet (vše celá čísla): 1 za výhru; +1 vlastní dobrání (`how = "self"`); +1 skrytá ruka (žádná
sada kromě `ckong`); +3 samé trojice (všechny vyložené sady trojice nebo čtveřice a skryté
kameny jdou rozložit jen na trojice a pár: každý druh 0 nebo 3 kusy, právě jeden druh 2 kusy);
+3 jedna barva s čestnými (všechny barevné kameny jedné barvy, aspoň jeden čestný), nebo +6
čistá barva (jedna barva, žádný čestný); +1 za každou trojici nebo čtveřici draka; +1 trojice
nebo čtveřice vlastního větru místa (vítr místa `s` = `27 + (s − dealer) mod 4`); +1 trojice nebo
čtveřice východu (převládající vítr). Rozdávající s trojicí východu tak dostane 2.
**Sedm párů** = 1 + 4, k tomu vlastní dobrání, skrytá ruka a barvy podle pravidel výše (trojice
nemá). Kameny čtveřic se do barev počítají.

## Akce a tah

`by = "player"` pro místo 0, jinak `"ai"`. Rozhoduje místo `turn` ve fázi `discard`, místo
`asked[0]` ve fázi `claim`.

**Fáze `discard`** (`h = hands[turn]`):

- `{"by", "op": "win"}` – jen při `fresh` a když `h` vyhrává: `over`, `winner = turn`,
  `how = "self"`, `fan`.
- `{"by", "op": "kong", "tile"}` – jen je-li `wall` neprázdná. `tile` je nejnižší kámen druhu
  `k` v ruce: buď má ruka čtyři kameny `k` (sada `ckong` ze čtyř), nebo místo má vyloženou
  trojici `k` a v ruce kámen `k` (trojice se změní na `kong`, zůstane na svém místě). Pak
  první kámen ze `wall` do ruky, `fresh = true`, fáze zůstává.
- `{"by", "op": "discard", "tile"}` – kámen z ruky jde na `discards[turn]`, `last = tile`,
  `from = turn`, `fresh = false`, `phase = "claim"`, `asked` = dotazovaná místa (níže). Je-li
  `asked` prázdné, nastane **dobrání** (níže).

**Volání odhozu.** Každé místo `s ≠ from` s možností se ptá jednou. Možnosti místa `s` s odhozem
`d` (druh `k`): `win` (ruka + `d` vyhrává), `kong` (tři `k` v ruce a `wall` neprázdná), `pung`
(dva `k` v ruce), `chow` (jen místo `(from + 1) mod 4`: postupka s `d` a dvěma kameny z ruky,
`low` = nejnižší druh postupky). Při prázdné `wall` jen `win`. Úroveň místa = 3 má-li `win`,
2 má-li `kong` nebo `pung`, 1 jen `chow`. `asked` = místa s možností seřazená podle úrovně
sestupně, při shodě podle vzdálenosti po směru od `from` (`(s − from) mod 4`). Kdo se ptá dřív,
rozhoduje dřív (zjednodušení: místo s vyšší úrovní smí volit i nižší možnost).

**Fáze `claim`** (místo `s = asked[0]`, `h = hands[s]`):

- `{"by", "op": "win"}` – `d` do ruky, `over`, `winner = s`, `how = "discard"`, `fan`.
- `{"by", "op": "kong"}` – tři `k` z ruky a `d` jsou sada `kong`; první kámen ze `wall` do ruky,
  `turn = s`, `phase = "discard"`, `fresh = true`.
- `{"by", "op": "pung"}` – dva nejnižší `k` z ruky a `d` jsou `pung`; `turn = s`,
  `phase = "discard"`, `fresh = false`.
- `{"by", "op": "chow", "low"}` – kameny druhů `low … low + 2` kromě druhu `d` (z ruky nejnižší
  kámen každého druhu) a `d` jsou `chow`; `turn = s`, `phase = "discard"`, `fresh = false`.
- `{"by", "op": "pass"}` – `asked` bez `s`; prázdné → **dobrání**.

Kromě `win` a `pass` se `d` odebere z `discards[from]`; `last = −1`, `from = −1`, `asked = []`.

**Dobrání:** `wall` prázdná → `over`, `how = "wall"`. Jinak `turn = (from + 1) mod 4`, první
kámen ze `wall` do jeho ruky, `phase = "discard"`, `fresh = true`, `last = −1`, `from = −1`.

`{"by": "timeout"}` – kdykoli před koncem: `over`, `how = "timeout"`.

`legalActions`: fáze `discard`: `win`, pak `kong` vzestupně podle `tile`, pak `discard` pro každý
kámen ruky vzestupně. Fáze `claim`: `win`, `kong`, `pung`, `chow` vzestupně podle `low`, `pass`.

## AI

`err = aiErrorPct[úroveň − 1]` (úroveň oříznutá na 1–5); `r = ai.nextInt(100)` (los vždy);
`r < err` → `legal[ai.nextInt(len)]`. Jinak:

- **Hodnota ruky** `value(h, m) = 16 · (shape(h) + 3 · m) + links(h)`; `m` = počet sad;
  `links` = pro každý držený druh `k`: počet držených druhů téže barvy s číslem o ±1 a ±2
  (jen barevné), a +2, má-li `k` aspoň dva kusy (i čestné).
- **Fáze discard:** `win`, je-li v `legal`. Jinak první `kong` z `legal`. Jinak `discard`
  kamene `x` s největší `value(h − x, m)`; shoda → nižší číslo kamene.
- **Fáze claim:** `win`, je-li v `legal`. Jinak pro každou možnost v pořadí `legal` (bez
  `pass`) zisk: `kong` → `value(h − tři k, m + 1)`; `pung`, `chow` → `max_x value(h' − x, m + 1)`
  (`h'` = ruka bez kamenů sady, `x` přes `h'`). Nejlepší možnost (první s největším ziskem)
  se vezme, když `zisk − value(h, m) ≥ claimGain`, jinak `pass`.

## Výsledek a hvězdy

`{winner, stars, score, seat, how, fan, shape}`: `seat = winner` ze stavu, `fan` ze stavu,
`shape` = `shape(hands[0]) + 3 · len(melds[0])` na konci. `shape_npc` = největší totéž u NPC.

- Hráč vyhrál → `"player"`, `fan ≥ bigFan` → 3★, jinak 2★. NPC vyhrálo → `"ai"`, 0★.
- `wall` (došla zeď) → `"draw"`; `shape ≥ shape_npc` → 1★, jinak 0★.
- `timeout` → `shape > shape_npc` → `"player"`, 1★, jinak `"ai"`, 0★.

`score = stars × 100 + (hráč vyhrál ? fan × 10 : 0)`.

## UI

- Nahoře místo 2 (naproti), po stranách 3 (vlevo) a 1 (vpravo): počet skrytých kamenů
  (`mahjongTiles`), vyložené sady malými kameny a vítr místa. Uprostřed odhozy všech čtyř míst
  (malé kameny, nejnovější zvýrazněný `highlight`), počet ve zdi (`mahjongWall`).
- Dole vlastní vyložené sady a pod nimi ruka v jedné řadě (14 kamenů přes šířku telefonu, kámen
  ~24 × 34 px na 390 px); naposledy dobraný kámen odsazený vpravo. Ťuknutí vybere, druhé ťuknutí
  nebo `mahjongDiscardBtn` odhodí; tažení nahoru odhodí.
- Tlačítka podle `legalActions` hráče: `mahjongWin` (Mahjong!), `mahjongKong`, `mahjongPung`,
  `mahjongChow` (víc postupek → výběr ukázaný kameny), `mahjongPass`. NPC hrají po `ai_think_s`,
  hráč bez možnosti volání se neptá (pravidla ho do `asked` nedají).
- **Kameny** se kreslí procedurálně (slonovinová destička `tile`, okraj `tileEdge`, rub
  `tileBack`): kruhy = `n` kroužků (`dots`), bambusy = `n` svislých tyček (`bamboo`), znaky =
  číslice a znak 萬 (`chars`), větry 東 南 西 北 (`ink`), draci 中 (`red`), 發 (`green`) a bílý
  = prázdný rámeček (`dots`). Znaky jsou obrázky kamenů jako kandži šógi (`shogi.md`), kreslí je
  systémové písmo s CJK (Android, iOS i prohlížeče ho mají), ne text UI; čísla kamenů nic
  nepřekládají.
- Stav `mahjongYourTurn`, `mahjongClaim` (co jde volat), `mahjongWaitNpc`; konec ukáže fan
  (`mahjongFan`) a způsob výhry (`mahjongSelf`, `mahjongRon`, `mahjongWallOut`).

## Upřesnění (oproti hongkongským pravidlům)

- Bez květin a ročních období, bez minima fan, bez plateb a bez kol větru: hraje se jedno kolo
  (cíl ~6 min), převládající vítr je vždy východ.
- Náhrada za čtveřici se bere zepředu zdi (žádná mrtvá zeď); kong při prázdné zdi nejde.
- Bez okradení čtveřice (robbing the kong), bez svaté ruky, třinácti sirotků a dalších limitních
  rukou; fan jen podle tabulky výše.
- Volání: každé místo se ptá jednou podle úrovně (výhra > trojice/čtveřice > postupka), takže
  pořadí nikdy nečeká na víc odpovědí najednou.
- Vlastním dobráním vyhrát jde jen s kamenem ze zdi (`fresh`), ne hned po vzetí trojice nebo
  postupky.
