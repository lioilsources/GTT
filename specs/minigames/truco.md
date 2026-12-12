# Truco

**version: 1** · engine `cards` · P0 · vektory `vectors/truco.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M20_BUENOS_AIRES.md` bod 6 (místní hry) · parita F-192 ·
jen Buenos Aires

## Účel

Argentinské truco v bodegónu: 40 španělských karet, tři do ruky, na dva vítězné zdvihy ze tří, a hlavně
sázky truco a envido, které se přijímají nebo odmítají. Vlastní text pravidel tradiční hry; karty a
znaky barev kreslí klient procedurálně z tokenů.

**Jeden na jednoho, ne dva páry** (plán počítal s páry): truco se odjakživa hraje i ve dvou a pravidla jsou
stejná. Kouzlo párů je v posuncích na spoluhráče, které proti NPC nefungují. Ve dvou jsou na telefonu
vidět všechny vynesené karty velké, každá sázka má jednoho adresáta a partie do 15 trvá kolem pěti minut; se
čtyřmi místy by se rozdání protáhlo na dvojnásobek čekání na NPC.

**Zjednodušení:** krátká partie do 15 (ne 30 na „malas“ a „buenas“), bez flor, envido se nedá zopakovat
(envido → real envido → falta envido, stupeň se smí přeskočit), falta envido je vždy za tolik, kolik chybí
vedoucímu, obě čísla envida se ukážou, a karty se neskládají („al mazo“ nahrazuje odmítnutí truca).

## Config

`content/tuning.yaml` → `minigames.truco`; ve vektoru camelCase stejné klíče bez klíčů UI.

| klíč | význam | default |
|---|---|---|
| `target` | body na vítězství | 15 |
| `ai_error_pct` | šance náhodné karty nebo odpovědi, úroveň 1–5 | [40, 25, 12, 5, 0] |
| `ai_samples` | vzorků soupeřovy ruky na rozhodnutí | [8, 16, 32, 48, 64] |
| `ai_bluff_pct` | šance na sázku bez karet | [0, 4, 6, 8, 10] |
| `call_pct`, `accept_pct`, `raise_pct` | šance na výhru v % pro truco, přijetí, zvýšení | 60, 34, 82 |
| `envido_call` | envido, od kterého NPC volá envido, real, falta | [27, 30, 32] |
| `envido_accept` | envido, od kterého je přijme | [25, 28, 31] |
| `star_margins` | náskok pro 3★ a 2★ | [8, 4] |
| `time_cap_s`, `ai_think_s` | jen UI | 540, 0,9 |

## Karty

Karta 0–39: `suit = c div 10` (0 meče, 1 hole, 2 mince, 3 poháry), číslo podle `c mod 10`: 1–7, 10, 11,
12. **Síla** 1–14:

| karta | síla | karta | síla |
|---|---|---|---|
| 1 mečů | 14 | 12 | 7 |
| 1 holí | 13 | 11 | 6 |
| 7 mečů | 12 | 10 | 5 |
| 7 mincí | 11 | 7 pohárů a holí | 4 |
| 3 | 10 | 6 | 3 |
| 2 | 9 | 5 | 2 |
| 1 mincí a pohárů | 8 | 4 | 1 |

**Envido** tří karet: nejlepší dvojice jedné barvy `20 + a + b`, kde 10–12 jsou za 0; bez dvojice nejvyšší
jedna karta.

## Stav

```
{ hands, table, mano, lead, turn, tricks, truco, envido, said, phase, scores, deal, last, over, rng }
```

- Strany 0 hráč, 1 soupeř. `hands`: karty v ruce vzestupně; `table`: vynesené karty stran v pořadí zdvihů.
- `mano`: kdo v rozdání vynáší první a bere remízy; `lead`: kdo vynáší běžící zdvih; `turn`: kdo se teď
  rozhoduje (karta nebo odpověď na sázku). `tricks`: vítězové dohraných zdvihů, 0, 1, nebo −1 (parda).
- `truco`: `{value, owner, ask, by}` – platná hodnota rozdání 1–4, kdo smí zvýšit (−1 oba), nabízená
  hodnota (0 nic) a kdo naposled volal (−1 nikdo).
- `envido`: `{calls, by, ask, winner, points, counts}` – volání v pořadí (`"envido"`, `"real"`, `"falta"`),
  kdo volal naposled, čeká se na odpověď, vítěz (−1 nic), připsané body, obě envida (`[−1, −1]`, když se
  neporovnávala).
- `said`: poslední slova stran pro bubliny: volání, `"truco2"`–`"truco4"`, `"quiero"`, `"no"`, nebo `""`.
- `phase`: `"play"` nebo `"score"`. `last`: `{how, winner, points}`, `how` `""`, `"tricks"`, `"declined"`,
  `"envido"` (partie skončila envidem). Na začátku `{"", −1, 0}`.

## Akce

`{"by", "op": "play", "card": c}`, `{"by", "op": o}` pro `o` z `truco` (volání i každé zvýšení), `envido`,
`real`, `falta`, `accept`, `decline`, a `{"by": "player", "op": "next"}`, `{"by": "timeout"}`.

## Pravidla

- **init:** `r = Prng(seed)`, `mano = r.nextInt(2)`, `rng = r.state`, `deal = 1`, rozdání.
- **Rozdání:** `deck = shuffle([0..39])` z `rng`; hráč `deck[0..3)`, soupeř `deck[3..6)`, vzestupně.
  `lead = turn = mano`, `truco = {1, −1, 0, −1}`, `envido` prázdné, `said = ["", ""]`.
- **Kdo je na řadě s kartou:** má-li obě strany stejně karet na stole, `lead`, jinak ten, kdo jich má méně.
- **`legalActions`** místa `turn`:
  - čeká envido: `accept`, `decline`, pak vyšší volání než poslední (v pořadí envido, real, falta);
  - čeká truco: `accept`, `decline`, `truco` (je-li `ask < 4`), pak envido volání, jsou-li otevřená;
  - jinak karty ruky vzestupně, `truco` (`value < 4` a `owner` je −1 nebo já), pak envido volání, jsou-li
    otevřená;
  - `"score"`: `next`.
- **Envido je otevřené,** dokud v rozdání nikdo envido nevolal, není dohraný žádný zdvih, já jsem ještě
  nevynesl a `truco.value = 1`. Na nezodpovězené truco tedy jde odpovědět envidem („envido je první“); truco
  pak čeká dál.
- **Volání envida:** přidá se do `calls`, `by = já`, `ask = true`, na tahu soupeř.
- **Přijaté envido:** `counts` z celých rukou (i s vynesenými kartami); vyšší bere, shodu `mano`. Body:
  součet volání (envido 2, real 3); je-li mezi nimi falta, `target − max(scores)`. **Odmítnuté:** bere, kdo
  volal, body volání před posledním, nebo 1, bylo-li jediné. Dosáhne-li vítěz `target`, rozdání hned končí
  (`phase = "score"`, `last = {"envido", …}`). Jinak odpovídá ten, na koho čeká truco, nebo se hraje karta.
- **Truco:** nabízená hodnota `ask = (čeká-li už nabídka, ona, jinak value) + 1`; zvýšení cizí nabídky ji tím
  přijímá (`value` = dosavadní `ask`). `owner = by = já`, na tahu soupeř. **Přijetí:** `value = ask`, `ask = 0`,
  `owner` = kdo přijal. **Odmítnutí:** rozdání končí, soupeř bere `value` (`"declined"`).
- **Zdvih:** vyšší síla bere a vynáší dál; stejná síla je parda a vynáší `mano`.
- **Vítěz rozdání:** dva zdvihy; po pardě v 1. zdvihu rozhodne 2., po dvou pardách 3., po třech `mano`; po
  výhře v 1. zdvihu stačí v dalším parda. Bere `truco.value` (`"tricks"`).
- **`next`:** má-li někdo aspoň `target`, `over = true`; jinak `deal += 1`, `mano` se vymění, rozdání.
- **`timeout`:** `over = true`; platí `scores`.
- `said[já]`: volání a odpovědi se zapíší, vynesení karty vlastní bublinu smaže.

Každé rozdání přidá někomu aspoň bod, takže partie má nejvýš `2 · target − 1` rozdání.

## AI

Na začátku **každého** rozhodnutí `err = ai.nextInt(100) < aiErrorPct[l]`, `bluff = ai.nextInt(100) <
aiBluffPct[l]` (`l = level − 1`). `e` = vlastní envido, +1 pro `mano`. AI nikdy nečte soupeřovu ruku.

1. **Čeká envido:** `err` → `ai.nextInt(2) = 0 ? accept : decline`. Poslední volání `top` (0–2): `top < 1` a
   `e ≥ envidoCall[1]` → `real`; `top < 2` a `e ≥ envidoCall[2]` → `falta`; `e ≥ envidoAccept[top]`, nebo by
   odmítnutí dalo soupeři `target`, → `accept`; jinak `decline`.
2. **Envido je otevřené a není `err`:** `e ≥ envidoCall[1]` → `real`; `e ≥ envidoCall[0]` nebo `bluff` →
   `envido`.
3. **Šance** `pct` a nejlepší karta (níže).
4. **Čeká truco:** `err` → `ai.nextInt(2) = 0 ? accept : decline`. `ask < 4`, `pct ≥ raisePct` a
   `scores[já] + ask < target` → `truco`; `pct ≥ acceptPct`, nebo by odmítnutí dalo soupeři `target`, →
   `accept`; jinak `decline`.
5. **Karta:** `err` → `ruka[ai.nextInt(len)]`. Smí-li zvýšit a `scores[já] + value < target`: `pct ≥`
   (`value = 1` ? `callPct` : `raisePct`), nebo `bluff` při `value = 1` po aspoň jednom zdvihu → `truco`.
   Jinak nejlepší karta.

**Šance:** `unseen` = karty mimo vlastní ruku a stůl vzestupně, `k` = počet karet soupeře,
`samples = k = 0 ? 1 : aiSamples[l]`. Kandidáti: je-li s kartou na řadě AI, její karty vzestupně, jinak jediný
„soupeř začne podle politiky“. Vzorek: pro `i` 0..k−1 `j = i + ai.nextInt(len(unseen) − i)`, prohoď `i` a `j`
(pole zůstává promíchané pro další vzorek); soupeř má `unseen[0..k)`. Každý kandidát se dohraje s oběma
rukama podle politiky: kdo vynáší, dá nejsilnější kartu; kdo odpovídá, nejslabší, která přebije, jinak
nejslabší stejně silnou, jinak nejslabší (shody → první v pořadí ruky; soupeřova ruka v pořadí vzorku).
Nejlepší = nejvíc výher, shoda → slabší karta, pak první. `pct = floor(100 · výhry / samples)`.

## Výsledek a hvězdy

`{winner, stars, score, scores}`. `d = scores[0] − scores[1]`: `> 0` `"player"`, `= 0` `"draw"` (jen po
`timeout`), jinak `"ai"`. Výhra: `d ≥ starMargins[0]` 3★, `≥ starMargins[1]` 2★, jinak 1★; jinak 0★.
`score = scores[0]`.

## UI

- Nahoře soupeř: rub karet, body, bublina s tím, co řekl. Uprostřed tři sloupce zdvihů, soupeřova karta nad
  hráčovou, vítězná s rámečkem. Dole hráčova ruka velkými kartami se silou (`trucoStrength`) a jeho envido.
- Volání se jmenují španělsky v obou jazycích; přijetí a odmítnutí mají překlad a řádek nad tlačítky řekne,
  o kolik se hraje (`trucoAsk`), u envida i vlastní součet (`trucoCount`).
- Sázky jsou tlačítka pod rukou, jen když jsou legální. Zúčtování ukáže soupeřovy
  zbylé karty, envido a body, 0,9 s po poslední kartě.

## Hraniční případy

- Envido se počítá i z karty, kterou druhá strana už vynesla.
- Envido, které dovede stranu na `target`, ukončí partii i při nezodpovězeném truku.
- Falta envido při `scores` 14 : 10 je za 1 bod.
- Body přes `target` se neořezávají.
