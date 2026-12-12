# Skat

**version: 1** · engine `cards` · P0 · vektory `vectors/skat.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M16_BERLIN.md` bod 6 (místní hry) · parita F-191 · jen Berlín

## Účel

Zjednodušený skat v rohové hospodě: tři hráči, 32 karet, jeden (sólista) proti dvěma. Zůstává, co dělá
skat skatem: dražba o sólo, skat, trumfy s kluky nahoře, přiznávání barvy a 61 bodů. Vlastní text
pravidel tradiční hry; karty kreslí klient z tokenů.

**Zjednodušení proti skutečnému skatu** (aby ho nováček na telefonu pochopil):

- Dražba je jedno kolo se třemi slovy: pas, barva, grand. Nedraží se čísla (18, 20, 22…).
- Když všichni pasují, hraje předák povinnou hru (žádný ramsch ani nové rozdání).
- Sólista vždy bere skat; hra z ruky, null, ouvert a ohlášený schneider nejsou.
- Hodnota hry = základ barvy, dvojnásobná při schneideru. Špičky (matadoři), schwarz a kontra nejsou.
- Trumfy se volí před odložením dvou karet (výsledek je stejný, ruka se dá hned seřadit).

## Config

`content/tuning.yaml` → `minigames.skat`; ve vektoru `{deals, base, bidSuit, bidGrand, aiErrorPct,
starMargins}`.

| klíč | význam | default |
|---|---|---|
| `deals` | rozdání v partii (násobek 3, každý je stejně často předák) | 6 |
| `base` | základ hry: ♦, ♥, ♠, ♣, grand | [9, 10, 11, 12, 24] |
| `bid_suit` | síla ruky, od které NPC nabídne barvu, úroveň 1–5 | [54, 52, 50, 50, 50] |
| `bid_grand` | totéž pro grand | [80, 78, 76, 74, 74] |
| `ai_error_pct` | šance náhodné karty NPC, úroveň 1–5 | [50, 35, 22, 10, 0] |
| `star_margins` | náskok před lepším soupeřem pro 3★ a 2★ | [40, 15] |
| `time_cap_s`, `ai_think_s`, `trick_hold_s` | jen UI | 600, 0,6, 1,4 |

## Karty a místa

Karta 0–31: `suit = c div 8` (0 ♦, 1 ♥, 2 ♠, 3 ♣), `rank = c mod 8` (0 = 7, 1 = 8, 2 = 9, 3 = dáma,
4 = král, 5 = desítka, 6 = eso, 7 = kluk). Body podle `rank`: `[0, 0, 0, 3, 4, 10, 11, 2]`, celkem
120. Místa 0 hráč, 1 vlevo, 2 vpravo, po řadě 0 → 1 → 2 → 0.

**Trumf** `trump`: 0–3 barva, 4 grand (trumfy jsou jen kluci). Síla karty: kluk `100 + suit`, jiná
karta trumfové barvy `50 + rank`, ostatní `rank`. Karty se přiznávají podle skupiny: všechny trumfy
(i kluci) jsou jedna skupina, jinak barva. Karta přebije jinou, má-li stejnou skupinu a vyšší sílu, nebo
je trumf a ta druhá ne.

## Stav

```
{ hands, skat, phase, forehand, turn, bids, solo, forced, trump, trick, leader, lastTrick,
  played, points, tricks, deal, scores, last, over, rng }
```

- `hands`: 3 pole karet vzestupně. `skat`: dvě skryté karty; od zvednutí do odložení `[]`, po odložení dvě
  odložené (UI je nikomu neukazuje).
- `phase`: `"bid"` → `"trump"` → `"discard"` → `"play"` → `"score"`.
- `bids`: −1 ještě nedražil, 0 pas, 1 barva, 2 grand. `solo`: sólista, nebo −1. `forced`: povinná hra.
- `trick`, `leader`, `lastTrick` `{cards, leader, winner}` jako Srdce (začátek rozdání `{[], −1, −1}`);
  `played`: karty dohraných zdvihů v pořadí; `points`: body v kartách `[sólista, obrana]`; `tricks` 0–10.
- `scores`: body partie po místech. `last`: poslední zúčtování `{solo, trump, points, won, schneider,
  value}`, na začátku `{−1, −1, 0, false, false, 0}`.

## Akce

`{"by", "op": "bid", "bid": 0|1|2}`, `{"by", "op": "trump", "trump": 0–4}`,
`{"by", "op": "discard", "cards": [a, b]}` (vzestupně), `{"by", "op": "play", "card": c}`,
`{"by": "player", "op": "next"}`, `{"by": "timeout"}`.

## Pravidla

- **init:** `rng = Prng(seed).state`, `deal = 1`, rozdání.
- **Rozdání:** `deck = shuffle([0..31])` z `rng`; místo `i` má `deck[10i .. 10i+10)`, `skat =
  deck[30..32)`, vše vzestupně. Předák `forehand = (deal − 1) mod 3` draží první a vynáší první zdvih.
- **Dražba:** každý jednou po řadě od předáka; legální `0` a každá nabídka vyšší než dosavadní nejvyšší.
  Grand dražbu hned končí. Sólista = místo s nejvyšší nabídkou; samé pasy → předák a `forced = true`.
  Sólista dostane skat do ruky (12 karet, vzestupně). Po grandu `trump = 4` a `phase = "discard"`, jinak
  `phase = "trump"`.
- **Trumfy:** kterákoli z 0–4 (z barvy smí sólista přejít na grand).
- **Odložení:** kterékoli dvě karty ruky; jejich body se hned počítají sólistovi (`points = [součet, 0]`).
  `legalActions` je všech 66 dvojic `i < j` podle pořadí v ruce. Vynáší předák.
- **Zdvihy:** přiznává se skupina vynesené karty; kdo ji nemá, hraje cokoli (přebíjet se nemusí). Zdvih
  bere nejsilnější karta, vítěz vynáší; body jdou straně vítěze.
- **Konec rozdání** (10. zdvih): `won = points[0] ≥ 61`. `schneider` = při výhře `points[0] ≥ 90`, při
  prohře `points[0] ≤ 30`. `b = base[trump]`, při schneideru dvojnásobek. Sólista dostane `+b`; při prohře
  `−2b`, v povinné hře jen `−b`. Obránci se nemění. `phase = "score"`.
- **`next`:** `deal ≥ deals` → `over = true`, jinak `deal += 1` a rozdání.
- **`timeout`:** `over = true`; platí zapsané `scores` (rozehrané rozdání se nepočítá).

## AI

`r = ai.nextInt(100)` na začátku **každého** rozhodnutí; `r < aiErrorPct[level−1]` má význam jen při
hraní karty: `legal[ai.nextInt(len)]`. AI čte jen vlastní ruku, odehrané karty a veřejný stav (sólista
i svůj odložený skat).

**Síla ruky** pro trumf `t`: za každou barvu (bez kluka): je-li to `t`, eso 9, desítka 8, jiná 6. Jinak
eso 8 (grand 12); desítka s esem 6 (grand 9), bez esa 2, má-li barva v ruce aspoň dvě karty; a
když `t` není grand: žádná karta barvy +5, jediná +2; v grandu eso a aspoň 4 karty barvy +5. Za kluka
`8 + suit` (grand `13 + suit`).

- **Dražba:** nejlepší barva ≥ `bidSuit[level−1]` → 1; grand ≥ `bidGrand[level−1]` → 2; není-li nabídka
  vyšší než dosavadní, pas. Nejlepší barva = nejvyšší síla, shoda nižší číslo.
- **Trumfy** (12 karet): grand, je-li jeho síla ≥ `bidGrand[level−1] + 12`, jinak nejlepší barva.
- **Odložení:** dvakrát po sobě karta s nejvyšším hodnocením (shoda → první). `n` = kolik zbylých
  netrumfových karet má barvu, `e` = je v ruce její eso: trumf `−200 − síla`, eso `−100`, jinak
  `2 · body − 2n`, +15 při `n ≤ 2` (podruhé `n ≤ 1`) a bez `e`, −30 za desítku s `e`.
- **Karta:** nejvyšší hodnocení (shoda → první). `pts` body karty, `tp` body ve zdvihu, `cena` = kluk
  `14 + 2·suit`, jiný trumf 8, jinak 0. `neznámé` = karty mimo vlastní ruku, `played`, `trick` (a u
  sólisty i `skat`). Karta **drží**: trumf – žádná neznámá ji nepřebije; jiná – žádná neznámá karta její
  barvy není vyšší a buď jsou aspoň 3 neznámé té barvy, nebo už není neznámý trumf.

| situace | úroveň 1–2 | úroveň 3–5 |
|---|---|---|
| vynáší sólista, trumf | síla | žádný neznámý trumf −40; drží `200 + síla`; má-li trumfů aspoň jako je neznámých `60 − 4·pts + rank`; jinak `−30 − 4·pts` |
| vynáší sólista, jiná | síla | drží `100 + 4·pts`, jinak `−4·pts` |
| vynáší obránce | `−pts` | trumf `−60 − pts`; drží `100 + 4·pts`; jinak `−4·pts` + počet karet té barvy v ruce |
| zdvih má spoluobránce | jako níže | `(jisté ? 4 : −4)·pts − cena − rank`, −6 když ho přebíjí; jisté = poslední na řadě, nebo jeho karta drží |
| karta přebíjí | `100 + 2·tp − síla` | `(tp + pts) · (poslední nebo drží ? 4 : 1) − cena − rank` |
| nepřebíjí | `−2·pts − cena` | `−(tp + pts) · (poslední nebo sólista ? 4 : 2) − cena − rank` |

## Výsledek a hvězdy

`{winner, stars, score, scores}`. `d = scores[0] − max(scores[1], scores[2])`: `> 0` `"player"`, `= 0`
`"draw"`, jinak `"ai"`. Výhra: `d ≥ starMargins[0]` 3★, `≥ starMargins[1]` 2★, jinak 1★; jinak 0★.
`score = max(0, scores[0])`.

## UI

- Soupeři vlevo a vpravo nahoře s body, rubem karet a značkou sóla, uprostřed zdvih, pod ním řádek s trumfy
  a s body v kartách: sólista vidí svoje z 61, obrana svoje z 60 (odložený skat sólisty se neprozradí).
- V dražbě leží uprostřed dvě skryté karty a pod otázkou je rada (`skatHint`): nabídka, kterou by s tou rukou dalo
  NPC úrovně 5 (bez ohledu na cizí nabídky).
- Ruka dole ve dvou řadách: trumfy první, pak barvy. Nelegální karty ztlumené. Dražba a trumfy jsou velká tlačítka.
  Odložení: ťuknutím se vyberou dvě karty a potvrdí `skatDiscardBtn`.
- Dohraný zdvih zůstane na stole `trick_hold_s`, vítězná karta má rámeček.
- Zúčtování: kdo hrál, body v kartách, schneider, zisk nebo ztráta, součty, tlačítko `mgNextDeal` /
  `mgShowResult`; objeví se 0,9 s po posledním zdvihu.

## Hraniční případy

- 60 : 60 je prohra sólisty. `points[0] + points[1] = 120` po každém rozdání.
- Odložit jde i trumf a kluk (body se počítají, jen se jimi neberou zdvihy).
- Povinnou hru s vysokou rukou smí předák změnit na grand; prohra zůstává jednoduchá.
- Součet může být záporný; `score` je pak 0.
