# Okey

**version: 1** · engine `tiles` · P0 · vektory `vectors/okey.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M9_ISTANBUL.md` bod 6 (místní hry), METROPOLE_PLAN 9.4
č. 86 · parita F-102 · jen Istanbul

## Účel

Okey v kahvehane: 106 kamenů, ukazatel, divoký okey, stojánek se dvěma řadami. Hráč proti třem NPC.
Kdo první složí 14 kamenů do postupek a skupin a odhodí patnáctý, vyhrál.

## Config

`content/tuning.yaml` → `minigames.okey`; ve vektoru `{aiErrorPct, aiPlan, takeGain, level}`.

| klíč | význam | default |
|---|---|---|
| `ai_error_pct` | šance náhodné legální akce NPC podle obtížnosti 1–5 | [40, 25, 12, 5, 0] |
| `ai_plan` | 1 = NPC počítá kameny v sadách, 0 = jen sousedy | [0, 0, 1, 1, 1] |
| `take_gain` | o kolik musí odhoz zvednout hodnotu stojánku, aby ho NPC vzalo | 8 |
| `time_cap_s`, `ai_think_s`, `rack_cols` | jen UI | 480, 0,6, 12 |

## Kameny

Kámen `t` 0–105. `t < 104`: druh `k = t mod 52` (každý druh dvakrát), barva `c = k div 13`
(0 červená, 1 modrá, 2 černá, 3 žlutá), číslo `n = k mod 13 + 1`. `t = 104, 105`: falešní žolíci
(druh 52).

- **Okey** = druh téže barvy jako ukazatel s číslem +1, po 13 je 1: `okey = c·13 + (k mod 13 + 1) mod 13`.
- Kámen druhu `okey` je **divoký** (zastoupí cokoli). Falešný žolík se počítá jako druh `okey`
  (obyčejný kámen toho čísla a barvy).
- `counts(kameny)` = `cnt[52]` počty efektivních druhů (bez divokých) a `w` = počet divokých.

## Stav

```
{ racks, stock, piles, indicator, okey, turn, phase, over, winner, how, rng }
```

- Místa 0–3, 0 je hráč, 1–3 NPC, tah po směru 0 → 1 → 2 → 3 → 0. Místo 1 sedí hráči vpravo,
  2 naproti, 3 vlevo.
- `racks[i]` kameny vzestupně, `stock` balík (bere se zepředu), `piles[i]` odhozy místa `i`
  (vrchní je poslední).
- `phase` `"draw"` nebo `"discard"`; `winner` = místo vítěze, nebo −1; `how` = `""` během hry,
  pak `"set"`, `"pairs"`, `"stock"` nebo `"timeout"`.
- **init:** `r = Prng(seed)`; `deck = r.shuffle([0 … 105])`; `starter = r.nextInt(4)`;
  `indicator` = poslední kámen `deck`, který není falešný žolík, vyjme se (do hry se nevrací).
  Kámen `deck[j]`, `j` 0–56, dostane místo `(starter + j) mod 4` (začínající má 15), zbytek je
  `stock` (48). `turn = starter`, `phase = "discard"`, `rng = r.state` (dál se nepoužije).

## Sady a výhra

- **Postupka:** 3–13 kamenů jedné barvy s po sobě jdoucími čísly; 13 → 1 nenavazuje.
- **Skupina:** 3–4 kameny stejného čísla, každý jiné barvy.
- Divoký kámen zastoupí kterýkoli kámen sady; sada má aspoň jeden skutečný kámen.
- `cover(kameny)` = nejvíc kamenů, které jdou zároveň rozložit do sad (ostatní zbydou).
- **Výhra sadami:** 14 kamenů, `cover = 14`. **Sedm dvojic:** 14 kamenů, dvojice = dva kameny
  stejného efektivního druhu, divoký se spáruje s čímkoli: `jednotlivé ≤ w` a `(w − jednotlivé)`
  sudé (`jednotlivé` = druhy s `cnt = 1`). `wins` vrátí `"set"`, jinak `"pairs"`, jinak `""`.

`cover` je přesné hledání (pořadí neovlivní výsledek): vezmi nejnižší druh `k` s `cnt[k] > 0`
(žádný → 0). Zkus každou sadu, která obsahuje `k` (skupiny `k` s podmnožinou vyšších barev téhož
čísla a 0–`w` divokými, velikost 3–4; postupky barvy `k` s `p` divokými pod `k` a nahoru po jednom
skutečný kámen, nebo divoký), a `k` mimo sady; maximum `velikost + cover(zbytek)`.
Hledání smí skončit, jakmile pokryje všechny zbývající kameny.

## Akce a tah

`by = "player"` pro místo 0, jinak `"ai"`. Na tahu je `turn`.

- `{"by", "op": "draw"}` – fáze `draw`: první kámen ze `stock` do stojánku, `phase = "discard"`.
- `{"by", "op": "take"}` – fáze `draw`: vrchní odhoz souseda vlevo (`piles[(turn + 3) mod 4]`,
  jen neprázdný), `phase = "discard"`.
- `{"by", "op": "discard", "tile"}` – fáze `discard`: kámen jde na `piles[turn]`. Je-li `stock`
  prázdný → `over`, `how = "stock"`. Jinak `turn` = další místo, `phase = "draw"`.
- `{"by", "op": "finish", "tile"}` – fáze `discard`, jen když zbylých 14 vyhrává: kámen jde na
  `piles[turn]`, `over`, `winner = turn`, `how = wins(zbytek)`.
- `{"by": "timeout"}` – kdykoli před koncem: `over`, `how = "timeout"`.

`legalActions`: `draw`: `draw`, pak `take` (je-li co vzít); `discard`: `finish` pro každý kámen,
po jehož odhození zbytek vyhrává, vzestupně, pak `discard` pro každý kámen vzestupně.

## AI

`err = aiErrorPct[level−1]`; `r = ai.nextInt(100)`; `r < err` → `legal[ai.nextInt(len)]`. Jinak
s `plan = aiPlan[level−1] = 1`:

- **Hodnota stojánku** `value = 64 · w + links + (plan ? 16 · cover : 0)`; `links` = pro každý
  držený efektivní druh počet držených druhů téže barvy s číslem o ±1, ±2 a téhož čísla v jiné barvě.
- **Fáze draw:** sousedův odhoz `d` chybí → `draw`. Pokud s `d` jde hned vyhrát (některý kámen
  stojánku + `d` po odhození nechá výherních 14) → `take`. Jinak `take`, když
  `max_x value(stojánek + d − x) − value(stojánek) ≥ takeGain` (`x` přes kameny stojánku), jinak `draw`.
- **Fáze discard:** první `finish` z `legal`, jinak `discard` kamene `x` s největší
  `value(stojánek − x)`; shoda → nižší číslo kamene.

## Výsledek a hvězdy

`{winner, stars, score, seat, how, cover}`: `seat = winner` ze stavu, `cover` = `cover` hráčova
stojánku na konci. `cover_npc` = největší `cover` stojánku NPC.

- Hráč složil → `"player"`, 3★. NPC složilo → `"ai"`, 0★.
- `stock` (balík došel) → `"draw"`; `cover ≥ cover_npc` → 2★, jinak 1★.
- `timeout` → `cover > cover_npc` → `"player"`, 1★, jinak `"ai"`, 0★.

`score = stars × 100`.

## UI

- Nahoře hráč 2 (naproti), po stranách hráči 3 (vlevo) a 1 (vpravo) s počtem kamenů (`okeyOpp`,
  `okeyTiles`) a vrchním odhozem; uprostřed balík (`okeyStock`), ukazatel (`okeyIndicator`) a okey
  (`okeyWild`); pod nimi vlastní odhoz (`okeyYou`) jako cíl odhazování.
- Dole stojánek: 2 řady po `rack_cols` místech, kameny jen v UI rozmístěné hráčem (pravidla mají
  stojánek seřazený). Nový kámen jde na první volné místo.
- Ťuknutí na kámen ho vybere, ťuknutí na jiné místo ho tam přesune (prohodí). Tažení kamene na místo
  ho přesune, tažení na vlastní odhoz ho odhodí. Ve fázi `draw` ťuknutí na balík = `draw`, na odhoz
  vlevo = `take`.
- Tlačítka `okeyRuns` (barva, pak číslo) a `okeyGroups` (číslo, pak barva): divoké na konec, mezera
  mezi nenavazujícími kameny, mezery se vynechají, když by se nevešly. `okeyDiscardBtn` odhodí
  vybraný kámen; `okeyFinish` se ukáže, když jde složit (vybraný kámen, je-li výherní, jinak první
  výherní).
- Kámen: slonovinová destička s číslem v barvě (`color.okey.*`), okey s tyrkysovým kroužkem,
  falešný žolík jako znak ✦. Stav `okeyDraw`, `okeyDiscard`; NPC táhnou po `ai_think_s`.

## Upřesnění (oproti zadání)

- Hraje se jedno kolo (cíl ~6 min): body do N se nepočítají, hvězdy dává pořadí kola.
- Postupka 12-13-1 neplatí (13 → 1 nenavazuje), skupina nesmí mít dvě stejné barvy.
- Okey se pozná z ukazatele a v UI je zvýrazněný (pomůcka; ve skutečné hře se pozná jen z ukazatele).
- Odhoz souseda lze vzít i bez povinnosti ho hned použít; vzatý kámen lze hned zase odhodit.
- Došel-li balík, končí kolo po odhozu bez vítěze (`stock`), sázky ani body za okey se nepočítají.
- Okey odhozený jako vítězný kámen nic navíc nedává.
