# Pétanque

**version: 1** · engine `flick` · P0 · vektory `vectors/petanque.json` · kontrakt
`specs/minigames/README.md` · fyzika `specs/minigames/fyzika.md` v1

## Účel

Místní hra Paříže (METROPOLE_PLAN 9.4 č. 77, `plans/M14_PARIZ.md` bod 6): jeden na jednoho proti NPC
na pískovém hřišti Place Dauphine. Z kruhu se hází koule co nejblíž košonku (malé oranžové kuličce).
Hráč volí mezi **koulením** (zastavit se u košonku) a **vyražením** (vysoký hod, který všechno
přeletí a odpálí soupeřovu kouli). Hází vždy strana, která má k košonku dál.

Hraje se do **7** bodů, ne do 13: v simulacích dvou stejně silných stran vyjde partie do 7 na 6–8 kol,
36–47 hodů, tedy 4–5 minut. Do 13 by byla dvojnásobná a přes cíl jedné minihry (9.2).

## Zjednodušení proti skutečným pravidlům

- Každá strana má 3 koule (jako ve skutečnosti jeden na jednoho), ale hřiště je zkrácené a koule i
  košonek zvětšené, aby byly na telefonu čitelné (skutečný hod je 6–10 m, koule 7–8 cm).
- Košonek nehází hráč, umístí ho náhoda pravidel. První kolo začíná hráč, další vítěz předchozího.
- Žádné překážky, značení ani měření: vzdálenosti se počítají přesně, od středu ke středu.
- Koule, jejíž střed opustí hřiště, je mrtvá. Košonek mimo hřiště ukončí kolo (viz „Konec kola“).

## Config

`content/tuning.yaml` → `minigames.petanque`; ve vektoru
`{laneW, laneH, circleY, bouleR, jackR, bouleM, jackM, jackDx, jackY0, jackY1, boules, target, maxEnds, eBody, decBoule, decJack, lobSpeed, maxSteps, scatterRoll, scatterLob, aiScatterRoll, aiScatterLob, aiRolls, aiLobs, aiLobCost, starMargins}`.

| klíč | význam | default |
|---|---|---|
| `lane_w`, `lane_h` | hřiště (u = 0,001 mm), y nahoru, hází se zdola | 2400000, 4200000 |
| `circle_y` | střed kruhu pro hod `O = (lane_w div 2, circle_y)` | 260000 |
| `boule_r`, `jack_r` | poloměr koule a košonku | 65000, 28000 |
| `boule_m`, `jack_m` | hmotnost koule a košonku | 12, 1 |
| `jack_dx`, `jack_y0`, `jack_y1` | kde košonek leží: střed ± `jack_dx`, `jack_y0` až `jack_y1` | 650000, 2500000, 3500000 |
| `boules` | koulí na stranu a kolo | 3 |
| `target` | body k výhře | 7 |
| `max_ends` | strop kol | 15 |
| `e_body` | odrazivost těles (‰) | 700 |
| `dec_boule`, `dec_jack` | zpomalení koule a košonku (u/krok²) | 40, 90 |
| `lob_speed` | vodorovná rychlost po dopadu vyražení (u/krok) | 7000 |
| `max_steps` | strop kroků na hod | 1200 |
| `scatter_roll`, `scatter_lob` | rozptyl hráče (u), obtížnost 1–5 | [60000 … 140000] |
| `ai_scatter_roll`, `ai_scatter_lob` | rozptyl AI (u), úroveň 1–5 | [330000 … 115000], [260000 … 90000] |
| `ai_rolls`, `ai_lobs` | kolik koulení a vyražení AI zkusí, úroveň 1–5 | [1, 2, 4, 7, 9], [0, 0, 1, 2, 3] |
| `ai_lob_cost` | o kolik musí být vyražení lepší | 8000 |
| `star_margins` | rozdíl bodů výhry pro 3★, 2★ | [5, 3] |
| `aim_gain`, `lob_frames`, `steps_per_frame`, `end_show_s`, `time_cap_s`, `ai_think_s` | jen UI | 2.2, 42, 4, 2.2, 540, 0.8 |

Jednotka je 100× jemnější než u starších her s fyzikou: tření se zaokrouhluje po složkách a v hrubých
jednotkách by se šikmo koulená koule stáčela. Mezivýsledky zůstávají pod `2^53`: `|vn|` je nejvýš asi
`17000 × 130000 = 2,2 × 10^9`, v čitateli `k` krát `1,7 × 10^6`, tedy pod `4 × 10^15`.

## Stav

```
{ end, jack, boules, left, turn, starter, scores, last, lastEnd, over, rng }
```

- `end` číslo kola od 1; `jack = {x, y}`; `boules` = hozené koule kola v pořadí hodů
  `{by, x, y, on}` (`on = false`: mrtvá, poloha je místo, kde opustila hřiště).
- `left = {player, ai}` zbývající koule; `turn`, `starter` strany; `scores = {player, ai}`.
- `last = {by, kind, x, y}` poslední hod a jeho skutečný cíl po rozptylu (na začátku
  `{by: "", kind: "", x: 0, y: 0}`).
- `lastEnd = {winner, pts, void}` poslední dohrané kolo (`winner = ""` bez bodů, `void` = košonek
  opustil hřiště); na začátku `{"", 0, false}`.
- `init`: kolo 1, `turn = starter = "player"`, `rng` ze seedu a z něj košonek.
- **Košonek z `rng`:** `x = laneW div 2 + nextInt(2 × jackDx + 1) − jackDx`, pak
  `y = jackY0 + nextInt(jackY1 − jackY0 + 1)`.

## Akce

`{"by": "player", "op": "throw", "kind": "roll" | "lob", "x": int, "y": int, "level": 1–5}` – kam
má koule dojet (koulení) nebo dopadnout (vyražení) a obtížnost; `{"by": "ai", "op": "throw", "kind",
"x", "y"}` – cíl už s rozptylem; `{"by": "timeout"}`. Nelegální: po konci, strana mimo tah, jiné
`op` nebo `kind`, necelá čísla; u hráče navíc `y ≤ circleY` a `level` mimo 1–5. `legalActions` vrací
prázdné pole.

## Hod

1. **Rozptyl hráče:** `s = scatterRoll[level − 1]` nebo `scatterLob[level − 1]`,
   `x += rng.nextInt(2s + 1) − s`, pak `y` stejně. U AI se `rng` nepoužije. Kdyby cíl vyšel přesně
   do `O`, `y += 1`.
2. **Svět** (pořadí těles): 0 košonek, 1…n koule kola v pořadí hodů (mrtvé s `on = false`), n + 1
   hozená koule. Žádná statika, `eBody` pro všechny dvojice, tření `decJack` pro košonek, jinak
   `decBoule`. Směr je od `O` k cíli („Úder“ ve fyzice):
   - **koulení:** start v `O`, rychlost `max(1, isqrt(2 × decBoule × d + h²) − h)`, kde `d` je
     `isqrt` čtverce vzdálenosti cíle a `h = decBoule div 2`; na prázdném hřišti tak zastaví u cíle;
   - **vyražení:** start v cíli, rychlost `lobSpeed`. Před dopadem se ničeho nedotkne.
3. **Zachycení** (krok 2 fyziky): těleso s `on`, jehož střed je mimo `[0, laneW] × [0, laneH]`, se
   vypne. Simulace běží dál do klidu (`maxSteps`).
4. `left[by] −= 1`, `last` podle hodu.

## Kdo drží bod a kdo hází

Vzdálenost = čtverec vzdálenosti středů od košonku, mrtvé koule se nepočítají. Bod drží strana
s bližší nejlepší kouli; strana bez koule na hřišti je nejdál. Shoda (i obě bez koule) = nikdo.
**Body** = počet koulí té strany bližších než nejlepší soupeřova (soupeř bez koule: všechny).

Dál hází strana, která bod **nedrží**; když ho nedrží nikdo, soupeř toho, kdo právě házel. Když už
nemá koule, hází druhá strana.

## Konec kola

- Košonek je mimo hřiště: kolo hned končí. Má-li koule v ruce jen jedna strana, dostane za každou
  bod; jinak nikdo nic. `void = true`.
- Obě strany bez koulí: držitel bodu dostane své body, při shodě nikdo nic.
- `scores`, `lastEnd`. Když má strana aspoň `target` bodů (skóre může cíl přeskočit) nebo
  `end = maxEnds`, `over = true` a kolo zůstane ležet. Jinak `end += 1`, prázdné hřiště, plné
  `left`, nový košonek z `rng`; začíná vítěz kola, po kole bez bodů ten, kdo začínal minule.

`timeout`: `over = true`, nic jiného se nemění (rozehrané kolo se nepočítá).

## AI

Zkouší hody na kopii bez rozptylu, rozpočet = počet hodů:

1. **Koulení:** prvních `aiRolls[level − 1]` z bodů `košonek + (i, j) × ((bouleR + jackR) div 2)`
   pro `(i, j)` = (0, −2), (0, 0), (−2, −1), (2, −1), (0, −4), (−3, 0), (3, 0), (0, 2), (0, −6).
2. **Vyražení:** hráčovy koule na hřišti bližší než nejlepší koule AI (AI bez koule: všechny) podle
   vzdálenosti, při shodě podle pořadí hodu, prvních `aiLobs[level − 1]`. Cíl = střed koule
   posunutý o `bouleR` zpátky k `O`: `b − trunc((b − O) × bouleR / L)` po složkách,
   `L = max(1, isqrt(|b − O|²))`.
3. **Hodnota** po hodu: `10000 ×` body, které by teď kolo dalo AI (hráči záporně; košonek mimo:
   podle „Konec kola“ se zbývajícími koulemi), `−` vzdálenost nejlepší koule AI od košonku
   `div 1000` (bez koule nebo bez košonku 5000), u vyražení ještě `− aiLobCost`. Vítězí nejvyšší,
   při shodě dřívější.
4. Rozptyl: `ex = ai.nextInt(2s + 1) − s`, pak `ey` stejně, `s = aiScatterRoll` nebo `aiScatterLob`
   podle druhu hodu. Tato dvě čísla z `ai` jsou **vždy**.

## Výsledek a hvězdy

`{winner, stars, score, playerPts, aiPts}`: víc bodů vyhrává, shoda `"draw"`; `score = playerPts`.
Výhra o `≥ starMargins[0]` → 3★, `≥ starMargins[1]` → 2★, jinak 1★; jinak 0★.

## UI

- Hřiště na výšku, na plátně širším než vyšším naležato (hází se zleva doprava), ovládání vedle něj.
- Dvě tlačítka `petanqueRoll` / `petanqueLob`. Tah prstem po hřišti směrem od kruhu: směr míří,
  délka × `aim_gain` je vzdálenost. Kroužek v cíli má poloměr koule + rozptyl, vyražení má oblouk a
  šipku dojezdu. Tah zpátky ke kruhu hod zruší.
- Koule se liší i značkou, ne jen barvou: hráč kroužek, soupeř křížek. Koule, které právě bodují,
  mají světlý obrys; zbývající koule leží v rozích u kruhu.
- Let vyražení (`lob_frames`), pak simulace krokováním. Dohrané kolo zůstane `end_show_s` s čarami
  od košonku k nejlepší kouli obou stran a s toastem.

## Hraniční případy

- Vyražení, které dopadne za střed koule (vzdaluje se), ji nesrazí a může se s ní zprvu překrývat.
- Koule, která dopadne mimo hřiště, je mrtvá po prvním kroku.
- Kolo, ve kterém košonek vyrazí poslední koule obou stran, je bez bodů.
- Při `over` kvůli `maxEnds` rozhoduje skóre, i remízou.
