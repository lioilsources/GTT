# Congklak

**version: 1** · engine `board` · P0 · vektory `vectors/congklak.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M19_JAKARTA.md` bod 6 (místní hry) · parita F-205 · jen Jakarta

## Účel

Congklak (dakon), indonéská mancala s mušlemi: dvě řady po sedmi důlcích, dva sklady (lumbung), v každém důlku
sedm mušlí. Rozdává se po směru hodin, kolo za kolem, dokud poslední mušle nespadne do prázdna. Vlastní text
pravidel tradiční hry; desku a mušle kreslí klient procedurálně z tokenů.

**Zvolená varianta:** jedno kolo na desce 2 × 7 se sedmi mušlemi, navazujícím rozdáváním a zajímáním naproti
(„tembak“). To je podoba, kterou znají indonéské děti. Další kola s „vyhořelými“ důlky vynecháváme: partie by
trvala dvacet minut a vítěz prvního kola skoro vždy vyhraje i zbytek.

**Zjednodušení a vyvážení:** místo společného začátku obou hráčů najednou se losuje, kdo začne, a střídá se. Poslední mušle
ve vlastním skladu dá další tah, ale nejvýš `turn_moves` tahů za kolo a v úplně prvním kole jen jeden. Ve hře
stejných úrovní (400 simulovaných partií) vyhrával začínající bez tohoto stropu na úrovni 3 76 % a na úrovni 4 80 %
partií, se stropem 62 % a 31 %, a jeden šťastný tah nerozhodne celou partii. Dvě bezchybné úrovně 5 proti sobě hrají
pořád stejnou partii (vyhraje druhý), protože AI bez chyb nelosuje.

`casino_like: false`: bez náhody (kromě losu začátku) a bez sázek, stejně jako Mlýn a Dáma.

## Config

`content/tuning.yaml` → `minigames.congklak`; ve vektoru camelCase stejné klíče bez klíčů UI.

| klíč | význam | default |
|---|---|---|
| `shells` | mušlí v každém důlku | 7 |
| `turn_moves` | nejvýš tahů v jednom kole | 2 |
| `first_moves` | totéž pro úplně první kolo partie | 1 |
| `ai_error_pct` | šance náhodného důlku, úroveň 1–5 | [40, 25, 12, 5, 0] |
| `ai_depth` | hloubka hledání v tazích | [1, 2, 3, 4, 5] |
| `ai_nodes` | strop uzlů na rozhodnutí | 20000 |
| `star_margins` | náskok mušlí pro 3★ a 2★ | [16, 6] |
| `time_cap_s`, `ai_think_s`, `sow_step_ms`, `sow_max_ms` | jen UI | 420, 0,9, 110, 4200 |

## Deska

Strany 0 hráč, 1 soupeř. Důlek `k` (0–6) strany je `k + 1` kroků před jejím skladem. Naproti důlku `k` leží
soupeřův důlek `6 − k`. Rozdává se: vlastní důlky `k − 1 … 0`, vlastní sklad, soupeřovy důlky `6 … 0`, vlastní
důlek `6` a dál dokola; soupeřův sklad se vynechává. Důlek, ze kterého se bralo, se nevynechává.

## Stav

```
{ holes, store, turn, left, plies, move, over, rng }
```

- `holes`: dvě pole po sedmi počtech. `store`: sklady. `turn`: kdo je na tahu. `left`: kolik tahů mu v tomto kole
  zbývá (i s tímto). `plies`: počet tahů.
- `move`: poslední tah `{by, hole, laps, end, taken}`: `laps` kolikrát se nabíralo, `end` `"store"`, `"empty"`,
  `"take"`, `taken` zajaté mušle. Na začátku `{−1, −1, 0, "", 0}`.

## Akce

`{"by", "hole": k}`, `{"by": "timeout"}`. `legalActions`: vlastní neprázdné důlky, `k` vzestupně.

## Pravidla

- **init:** `r = Prng(seed)`, `turn = r.nextInt(2)`, `rng = r.state`, důlky po `shells`, `left = firstMoves`.
- **Tah:** všechny mušle důlku se rozdají po jedné. Podle toho, kam padne poslední:
  - vlastní sklad → `"store"`;
  - důlek, ve kterém už něco bylo (kterákoli strana) → nabere se všechno i s ní a rozdává se dál (`laps += 1`);
  - prázdný vlastní důlek a naproti je aspoň jedna mušle → tato mušle i všechny naproti jdou do vlastního skladu
    (`"take"`, `taken` = jejich součet);
  - jiný prázdný důlek → mušle zůstane ležet (`"empty"`).
- **Kdo hraje dál:** po `"store"` a `left > 1` tatáž strana s `left − 1`; jinak soupeř s `left = turnMoves`.
- **Konec:** nemá-li strana na tahu ve svých důlcích nic, zbylé mušle jdou do skladu strany, na které leží, a
  `over = true`.
- **`timeout`:** `over = true`; platí jen sklady.

Každé kolem dokola přidá mušli do skladu, takže každý tah skončí.

## AI

1. `ai.nextInt(100) < aiErrorPct[l]` → náhodný legální důlek (`ai.nextInt(len)`).
2. Jinak negamax s alfa-beta do hloubky `aiDepth[l]` tahů, důlky `k` vzestupně; hraje-li tatáž strana dál, hodnota
   se neobrací. List: můj sklad − jeho. Nemá-li strana na tahu nic, můj sklad − jeho − mušle v jeho důlcích. Uzly
   se počítají od kořenových potomků; překročí-li počet `aiNodes`, je každý další uzel list. Shoda → první důlek.

Naměřeno (400 partií na dvojici, strana vlevo): úroveň 2 proti 1 75 %, 3 proti 2 84 %, 4 proti 3 83 %, 5 proti 4 94 %; náhodný
hráč proti úrovni 1 vyhraje 11 %. Průměrně 30 tahů obou stran.

## Výsledek a hvězdy

`{winner, stars, score, stores}`. `d = store[0] − store[1]`: `> 0` `"player"`, `= 0` `"draw"`, jinak `"ai"`. Výhra:
`d ≥ starMargins[0]` 3★, `≥ starMargins[1]` 2★, jinak 1★; jinak 0★. `score = store[0]`.

## UI

- **Na šířku** je deska klasická: hráčovy důlky dole, jeho sklad vlevo, soupeřův vpravo. **Na výšku** je otočená:
  hráčovy důlky vpravo, jeho sklad dole, soupeřův nahoře. V obou případech se rozdává po směru hodin.
- Rozdávání se ukazuje po jedné mušli (`sow_step_ms`, celý tah nejvýš `sow_max_ms`); klepnutí na desku ho
  dokončí hned. Po tu dobu se nehraje.
- U každého důlku je počet. U hráčových důlků značka, kam tah dojde: zelená šipka dokola = další tah (jen když ho
  ještě smí mít), `+n` zajetí. Navazující rozdávání se z hlavy na telefonu spočítat nedá a bez značek by hráč tipoval.
- Řádek nad deskou řekne, co udělal poslední tah (`congklakAgain`, `congklakTook`).

## Hraniční případy

- Důlek se 15 a více mušlemi se rozdá i do sebe; je-li v něm poslední, rozdává se dál.
- Padne-li poslední mušle do vlastního prázdného důlku a naproti nic není, tah končí a mušle zůstává.
- Po tahu do vlastního skladu, kterým hráč vyprázdnil své důlky a měl by hrát dál, partie končí.
