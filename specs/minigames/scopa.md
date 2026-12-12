# Scopa

**version: 1** · engine `cards` · P0 · vektory `vectors/scopa.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M17_RIM.md` bod 6 (místní hry) · parita F-203 · jen Řím

## Účel

Scopa u stolku v římském baru: 40 karet s latinskými barvami, tři do ruky, čtyři na stole, karta bere kartu
stejné hodnoty nebo součet. Vlastní text pravidel tradiční hry; karty kreslí klient procedurálně z tokenů.

**Zvolená varianta:** základní scopa (scopa classica) ve dvou do 11 bodů. Je to verze, kterou hraje celá
Itálie, pravidla se vejdou na tři karty návodu a ve dvou je na telefonu místo na velké karty i na stůl.
Varianty (scopone, scopa d'assi, napola, braní do 15) vynecháváme: každá přidává výjimku a žádná na
telefonu nic nezlepší.

**Zjednodušení:** o začátek se losuje z `rng` a pak se v rozdávání střídá; leží-li na stole na začátku tři
nebo čtyři krále, rozdá se znovu; primieru má jen ten, kdo sebral aspoň kartu od každé barvy; partie má nejvýš
`max_deals` rozdání.

`casino_like: false`: hraje se jen o body, bez sázek a výher (stejně jako Prší, Skat a Truco; `true` má
v katalogu jen Oko).

## Config

`content/tuning.yaml` → `minigames.scopa`; ve vektoru camelCase stejné klíče bez klíčů UI.

| klíč | význam | default |
|---|---|---|
| `target` | body, které po rozdání končí partii (při shodě se hraje dál) | 11 |
| `max_deals` | nejvýš rozdání | 9 |
| `ai_error_pct` | šance náhodného tahu, úroveň 1–5 | [40, 25, 12, 5, 0] |
| `ai_samples` | vzorků soupeřovy ruky na rozhodnutí | [4, 8, 16, 24, 32] |
| `ai_depth` | tahů ve vzorku včetně vlastního | [1, 2, 2, 4, 6] |
| `ai_weights` | cena karty, mince, settebella, stupně primiery, scopy | [6, 10, 80, 4, 100] |
| `star_margins` | náskok pro 3★ a 2★ | [6, 3] |
| `time_cap_s`, `ai_think_s` | jen UI | 540, 0,9 |

## Karty

Karta 0–39: `suit = c div 10` (0 meče, 1 hole, 2 mince, 3 poháry), hodnota `c mod 10 + 1`: 1–7, spodek 8,
jezdec 9, král 10. **Settebello** je sedmička mincí, karta 26.

**Primiera** hromádky: součet nejlepší karty každé barvy; chybí-li barva, 0. Body karty: 7 → 21, 6 → 18,
1 → 16, 5 → 15, 4 → 14, 3 → 13, 2 → 12, 8–10 → 10.

## Stav

```
{ hands, table, deck, taken, scope, taker, first, turn, move, phase, scores, deal, last, over, rng }
```

- Strany 0 hráč, 1 soupeř. `hands`: karty v ruce vzestupně. `table`: karty na stole v pořadí, jak přišly.
  `deck`: zbytek balíčku v pořadí rozdávání. `taken`: sebrané karty stran v pořadí braní. `scope`: scopy
  v rozdání.
- `taker`: kdo bral naposled (−1 nikdo). `first`: kdo v rozdání začíná. `turn`: kdo je na tahu.
- `move`: poslední tah `{by, card, take, scopa}`, na začátku rozdání `{−1, −1, [], false}`.
- `phase`: `"play"` nebo `"score"`. `last`: zúčtování `{cards, coins, settebello, prime, scope, gain}`, dvojice
  podle stran, `settebello` = kdo ho má (−1 nikdo). Na začátku nuly a −1; nové rozdání ho nemění.

## Akce

`{"by", "op": "play", "card": c, "take": [karty]}` (prázdné `take` = karta zůstává na stole),
`{"by": "player", "op": "next"}`, `{"by": "timeout"}`.

## Pravidla

- **init:** `r = Prng(seed)`, `first = r.nextInt(2)`, `rng = r.state`, `deal = 1`, rozdání.
- **Rozdání:** `deck = shuffle([0..39])` z `rng`, opakuj, dokud jsou mezi prvními čtyřmi aspoň tři krále.
  `table = deck[0..4)`, hráč `deck[4..7)`, soupeř `deck[7..10)` (vzestupně), zbytek `deck`. `turn = first`.
- **Co karta bere** (`captures`): leží-li na stole karty stejné hodnoty, právě jednu z nich (každá je jedna
  možnost, v pořadí stolu). Jinak každá skupina karet, jejichž součet hodnot je hodnota karty, v pořadí
  lexikograficky podle míst na stole (prohledávání do hloubky: místo `i`, pak vyšší).
- **`legalActions`:** po kartách ruky vzestupně všechny možnosti braní; nebere-li karta nic, jediná akce s `take =
  []`. Brát se musí, kartu si hráč vybírá. `"score"`: jen `next`.
- **Tah:** sebrané karty jdou do `taken[já]` jako vynesená karta a pak `take`, `taker = já`. Vyčistí-li tah stůl
  a není to poslední karta rozdání, je to scopa (`scope[já] += 1`). Bez braní se karta přidá na konec stolu.
- **Nové tři karty:** jsou-li obě ruce prázdné a `deck` ne, hráč dostane `deck[0..3)`, soupeř `deck[3..6)`.
- **Konec rozdání:** po poslední kartě vezme zbytek stolu `taker` (scopa to není). Body: víc karet 1, víc mincí 1,
  settebello 1, vyšší primiera 1 (shoda nikomu), každá scopa 1. `phase = "score"`.
- **`next`:** má-li někdo aspoň `target` a body nejsou stejné, nebo `deal ≥ maxDeals`, `over = true`; jinak
  `deal += 1`, `first` se vymění, rozdání.
- **`timeout`:** `over = true`; platí `scores`, rozehrané rozdání se nepočítá.

## AI

AI nečte soupeřovu ruku ani pořadí balíčku. `l = level − 1`.

1. `ai.nextInt(100) < aiErrorPct[l]` → `legal[ai.nextInt(len)]`. Jediná možnost → ta.
2. `unseen` = karty mimo vlastní ruku, stůl a obě hromádky, vzestupně; `k` = počet karet soupeře. Je-li `deck`
   prázdný, jsou to přesně soupeřovy karty a stačí 1 vzorek, jinak `aiSamples[l]`.
3. Vzorek: pro `i` 0..k−1 `j = i + ai.nextInt(len(unseen) − i)`, prohoď (jen když `deck` není prázdný); soupeř má
   `unseen[0..k)` v tomto pořadí. Každá akce se odehraje a pokračuje se střídavě nenasytnými tahy, dokud tahů není
   `aiDepth[l]` nebo strana na tahu nemá kartu. Vlastní zisky se přičítají, soupeřovy odečítají.
4. **Zisk tahu:** s braním cena vynesené karty a sebraných karet, plus `w[4]`, když se stůl vyčistí a není to
   poslední karta rozdání; bez braní `−floor(cena karty / 2)`. **Cena karty:** `w[0]`, mince `+w[1]`, settebello
   `+w[2]`, a `max(0, body primiery − 14) · w[3]`.
5. **Nenasytný tah:** největší zisk po kartách ruky a možnostech `captures`, shoda → první.
6. Nejvyšší součet přes vzorky, shoda → první akce.

Naměřeno (400 partií na dvojici, strana vlevo): úroveň 2 proti 1 61 %, 3 proti 2 57 %, 4 proti 3 68 %, 5 proti 4
59 %; náhodný hráč proti úrovni 1 vyhraje 21 %. Medián 4 rozdání.

## Výsledek a hvězdy

`{winner, stars, score, scores}`. `d = scores[0] − scores[1]`: `> 0` `"player"`, `= 0` `"draw"`, jinak `"ai"`.
Výhra: `d ≥ starMargins[0]` 3★, `≥ starMargins[1]` 2★, jinak 1★; jinak 0★. `score = scores[0]`.

## UI

- Nahoře soupeř (ruby karet, hromádka, body), uprostřed stůl s kartami, dole hráčova hromádka a ruka. Karty
  ukazují hodnotu 1–10, i u figur.
- Pod každou kartou ruky je, kolik karet vezme (`scopaTakes`), nebo že zůstane (`scopaLays`).
- Klepnutí na kartu s jedinou možností ji hned zahraje. Při víc možnostech se pod stolem objeví tlačítka se
  skupinami karet (`scopaChoose`); klepnutí na jinou kartu ruky volbu změní.
- Poslední tah je vidět: vynesená karta a co vzala v řádku nad rukou, scopa velkým nápisem. Zúčtování je tabulka
  pěti řádků pro obě strany, 0,9 s po poslední kartě.

## Hraniční případy

- Leží-li na stole karta stejné hodnoty, součet se brát nesmí, ani kdyby vzal víc karet.
- Nevzal-li v rozdání nikdo nic (`taker = −1`), zbytek stolu nikomu nepatří.
- Dosáhnou-li `target` obě strany ve stejném rozdání, vyhrává vyšší skóre; shoda přidá další rozdání.
