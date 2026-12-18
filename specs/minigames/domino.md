# Domino

**version: 1** · engine `tiles` · P0 · vektory `vectors/domino.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M13_HAVANA.md` bod 6 (místní hry) · parita F-190 · Havana a Miami
(`plans/M23_MIAMI.md` bod 6: stejná hra u stolků v Domino Parku na Calle Ocho, beze změny pravidel)

## Účel

Kubánské domino u stolku na náměstí: sada do dvojité devítky, čtyři hráči ve dvou párech (hráč a
spoluhráč naproti proti dvěma NPC), deset kamenů do ruky, nic se nedobírá. Vlastní text pravidel
tradiční hry; kameny kreslí klient procedurálně z tokenů.

**Zjednodušení proti hře u stolu:** začínající prvního rozdání se losuje z `rng` (nelosuje se
kamenem), zavřená hra se pozná sama (nečeká se na čtyři stání), body jsou jen z rukou poražených,
bez prémií za stání a za dvojitou nulu, a hraje se nejvýš `max_deals` rozdání.

## Config

`content/tuning.yaml` → `minigames.domino`; ve vektoru `{hand, target, maxDeals, aiErrorPct,
partnerErrorPct, starMargins}`.

| klíč | význam | default |
|---|---|---|
| `hand` | kamenů do ruky (zbytek z 55 zůstane stranou) | 10 |
| `target` | pár s aspoň tolika body končí partii | 100 |
| `max_deals` | nejvýš rozdání | 8 |
| `ai_error_pct` | šance náhodného tahu soupeřů, úroveň 1–5 | [40, 25, 12, 5, 0] |
| `partner_error_pct` | totéž pro spoluhráče, na všech úrovních | 5 |
| `star_margins` | náskok páru pro 3★ a 2★ | [90, 45] |
| `time_cap_s`, `ai_think_s` | jen UI | 540, 0,6 |

## Kameny a místa

Kámen 0–54 je dvojice `[nižší, vyšší]` v pořadí 0-0, 0-1, …, 0-9, 1-1, 1-2, …, 9-9. Body kamene =
součet obou čísel. Místa 0–3: 0 hráč, 1 vlevo, 2 spoluhráč naproti, 3 vpravo; hraje se 0 → 1 → 2 →
3 → 0. Pár místa = `místo mod 2` (0 = hráčův).

## Stav

```
{ hands, line, first, turn, starter, deal, passed, voids, scores, phase, last, over, rng }
```

- `hands`: 4 pole kamenů vzestupně. `line`: položené kameny zleva doprava, každý jako
  `[levá půlka, pravá půlka]`, jak leží. `first`: index prvního kamene rozdání v `line` (UI podle něj
  drží řadu na místě), na prázdném stole 0.
- `starter`: místo, které rozdání začalo (po konci rozdání: které začne další).
- `passed[i]`: poslední tah místa `i` v rozdání bylo stání. `voids[i]`: čísla, na která místo `i`
  stálo (vzestupně, bez opakování) – veřejná informace.
- `scores`: body párů `[hráčův, soupeřů]`. `phase`: `"play"` nebo `"score"` (zúčtování čeká na hráče).
- `last`: poslední zúčtování `{how, seat, team, points, pips}`: `how` `""`, `"out"`, `"block"`;
  `seat` vítězné místo, `team` jeho pár (obojí −1 při shodě), `points` připsané body, `pips` body
  v ruce všech čtyř míst. Na začátku `{"", −1, −1, 0, [0,0,0,0]}`; nové rozdání ho nemění.

## Akce

- `{"by", "op": "play", "tile": t, "side": "l"|"r"}` – přiložení na levý nebo pravý konec,
- `{"by", "op": "pass"}` – stání,
- `{"by": "player", "op": "next"}` – pokračovat po zúčtování,
- `{"by": "timeout"}`.

`by` je `"player"` pro místo 0, jinak `"ai"`.

## Pravidla

- **init:** `r = Prng(seed)`; `starter = r.nextInt(4)`; `rng = r.state`; `deal = 1`; rozdání.
- **Rozdání:** `deck = shuffle([0..54])` z `rng`; místo `i` dostane `deck[i·hand .. (i+1)·hand)`,
  vzestupně. `line = []`, `first = 0`, `turn = starter`, `passed` samé `false`, `voids` prázdné.
- **`legalActions`** (`"play"`): na prázdném stole každý kámen ruky se `side "r"`. Jinak po kamenech
  vzestupně: pasuje-li na levé číslo, `"l"`; je-li pravé číslo jiné než levé a kámen na ně pasuje,
  `"r"`. Nepasuje-li nic, jen `pass`. `"score"`: jen `next`.
- **Přiložení:** kámen se otočí pasující půlkou k řadě; na levý konec se vloží před `line` a
  `first += 1`. `passed[místo] = false`. Pak: prázdná ruka → konec `"out"`; nemá-li nikdo u stolu
  kámen na žádný z obou konců → konec `"block"`; jinak hraje další místo.
- **Stání:** `passed[místo] = true`, obě čísla konců se přidají do `voids[místo]`, hraje další.
- **Konec rozdání:** `pips` = body v rukou. `"out"`: vítězné místo je to, které dohrálo. `"block"`:
  místo s nejmenšími `pips`; má-li nejméně víc míst jednoho páru, první z nich; patří-li shoda
  oběma párům, nevyhrál nikdo (`seat = team = −1`, 0 bodů). Vítězný pár dostane součet `pips` obou
  soupeřů. `starter` = vítězné místo (při shodě beze změny), `phase = "score"`, `turn` beze změny.
- **`next`:** má-li některý pár aspoň `target` nebo `deal ≥ maxDeals` → `over = true`; jinak
  `deal += 1` a rozdání.
- **`timeout`:** `over = true`; platí zapsané `scores`.

Ve fázi `"play"` může vždy někdo táhnout (jinak by hra byla zavřená), takže stání netvoří smyčku
a rozdání má nejvýš 40 přiložení.

## AI

`err` = `partnerErrorPct` pro místo 2, jinak `aiErrorPct[level−1]`. `r = ai.nextInt(100)` u každého
tahu, i když je jediný. `r < err` → `legal[ai.nextInt(len)]`. Jinak akce s nejvyšším hodnocením (shoda →
první). AI čte jen vlastní ruku, stůl a `voids`.

- Úroveň 1–2 (soupeři): body kamene.
- Úroveň 3–5 a spoluhráč vždy: poslední kámen ruky `10000`; jinak body kamene + 10 za dvojitý + 6 za
  každý zbylý kámen ruky, který pasuje na nové konce, a za každé různé nové číslo konců: +14, je-li ve
  `voids` dalšího místa, +7 předchozího místa, −14 spoluhráče.

## Výsledek a hvězdy

`{winner, stars, score, scores}`. Rozdíl `d = scores[0] − scores[1]`: `> 0` `"player"`, `= 0`
`"draw"`, jinak `"ai"`. Výhra: `d ≥ starMargins[0]` 3★, `≥ starMargins[1]` 2★, jinak 1★; jinak 0★.
`score = scores[0]`.

## UI

- Nahoře body párů a číslo rozdání, kolem stolu tři místa s rubem kamenů a počtem; stání ukáže bublina
  (`dominoPass`). Uprostřed řada: první kámen je na středu, pravá větev pokračuje dolů, levá nahoru, na
  okraji se lomí, dvojité leží napříč; celé se zmenší, aby se vešla.
- Na šířku: stůl vlevo, ostatní vpravo (totéž skat a truco).
- Dole ruka hráče v jedné řadě, nehratelné kameny ztlumené. Ťuknutí kámen položí; pasuje-li na oba konce,
  objeví se dvě tlačítka s čísly konců. Když nic nepasuje, tlačítko `dominoPass`.
- Zúčtování: všechny ruce lícem, kdo vyhrál, kolik bodů, tlačítko `mgNextDeal` (na konci `mgShowResult`). List zakryje stůl až 0,9 s po posledním kameni, aby byl vidět.

## Hraniční případy

- Oba konce se stejným číslem: nabízí se jen `"l"`.
- Dvojitý kámen číslo konce nezmění.
- Zavřít hru může i vlastní tah hráče; vítěz se určí stejně.
- Shoda nejlehčích rukou uvnitř páru není shoda párů.
- Partii u `max_deals` může vyhrát pár pod `target`.
