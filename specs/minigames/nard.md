# Takhte nard

**version: 1** · engine `board` · P0 · vektory `vectors/nard.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M18_TEHERAN.md` bod 6 (místní hry) · parita F-204 · jen Teherán

## Účel

Takhte nard (backgammon) v čajovně: 15 kamenů na každé straně, dvě kostky, 24 klínů, vyhazování osamocených
kamenů a vyvádění z domu. Vlastní text pravidel tradiční hry; desku kreslí klient procedurálně z tokenů.

**Zvolená varianta:** běžná pravidla backgammonu s obvyklým rozestavením, jedna partie. Takhle se takhte nard
hraje a hráč, který zná backgammon, se nemusí nic učit; série partií (na pět nebo sedm) by na telefonu
trvala půl hodiny.

**Zjednodušení:** žádná zdvojovací kostka a nikde se neukazuje sázka ani peníze; hází pravidla sama; po hodu
o začátek hází začínající znovu oběma kostkami (první tah tak může být i dvojice a každý tah vzniká stejně);
mars (poražený nevyvedl ani jeden kámen) je dvojnásobné skóre a trojnásobná výhra se nerozlišuje; partie má
nejvýš `max_turns` kol.

`casino_like: false`: hra je o postupu kamenů a bez sázek, na rozdíl od Oka (jediné `true` v katalogu).

## Config

`content/tuning.yaml` → `minigames.nard`; ve vektoru camelCase stejné klíče bez klíčů UI.

| klíč | význam | default |
|---|---|---|
| `max_turns` | nejvýš kol (hodů) obou stran, pak rozhodnou zbývající pole | 200 |
| `ai_error_pct` | šance náhodného kroku, úroveň 1–5 | [40, 25, 12, 5, 0] |
| `ai_replies` | kolik nejlepších konců kola se ověří proti všem 36 hodům soupeře | [0, 0, 0, 3, 5] |
| `ai_weights` | váhy: pole, osamocený kámen, klín v domě, řada, kotva, přebytek na klínu, kámen na hrázce | [4, 6, 10, 6, 12, 3, 8] |
| `star_pips` | kolik polí zbývá soupeři pro 3★ a 2★ | [60, 25] |
| `time_cap_s`, `ai_think_s` | jen UI | 600, 0,7 |

## Deska

Každá strana počítá klíny ze svého pohledu: index `k` 0–23 = kámen je `k + 1` polí od vyvedení, dům je 0–5,
`k = 24` je hrázka (bar). Klín `k` jedné strany je klín `23 − k` druhé. Táhne se k nižším číslům.
**Rozestavení** obou stran: 23 → 2 kameny, 12 → 5, 7 → 3, 5 → 5. `pips` strany = součet `(k + 1)` jejích kamenů
(začátek 167).

## Stav

```
{ men, off, turn, dice, left, opening, turns, winner, byPips, over, rng }
```

- Strany 0 hráč, 1 soupeř. `men`: dvě pole po 25 počtech (index `k`). `off`: vyvedené kameny.
- `dice`: hod tohoto kola `[a, b]`; `left`: co z něj zbývá zahrát (dvojice čtyřikrát).
- `opening`: hod o začátek `[hráč, soupeř]`. `turns`: kolikáté kolo běží (od 1).
- `winner`: `""`, `"player"`, `"ai"`, `"draw"`; `byPips`: rozhodla zbývající pole.

## Akce

`{"by", "op": "move", "from": k, "die": d}` – jeden kámen o jednu kostku, `{"by", "op": "pass"}` – nejde nic,
`{"by": "timeout"}`.

## Pravidla

- **init:** `r = Prng(seed)`; `a = 1 + r.nextInt(6)`, `b = 1 + r.nextInt(6)`, dokud jsou stejné, znovu obě.
  Vyšší začíná. Pak hod kola.
- **Hod kola:** `a`, pak `b` (každé `1 + nextInt(6)` z `rng`), `dice = [a, b]`, `left` čtyři stejné při dvojici,
  `turns += 1`.
- **Krok** z `from` kostkou `d`, `to = from − d`: na `from` je vlastní kámen a je-li nějaký na hrázce, `from = 24`.
  `to ≥ 0`: na soupeřově klínu `23 − to` nesmí být dva a víc kamenů; právě jeden jde na jeho hrázku. `to < 0`
  (vyvedení): všechny vlastní kameny jsou v domě a buď `to = −1`, nebo za `from` (výš) žádný není.
- **Povinnost:** musí se zahrát co nejvíc kostek. Krok je legální, jen když po něm jde zahrát tolik zbylých
  kostek, aby součet byl největší možný. Jde-li ze dvou různých kostek zahrát jen jedna, ale kterákoli, musí to být
  vyšší.
- **`legalActions`:** od nejzadnějšího kamene (`from` sestupně), u každého vyšší kostka první, každá hodnota
  jednou. Nejde-li nic, jen `pass`.
- **Po kroku:** kostka zmizí z `left`. Patnáctý vyvedený kámen končí partii. Nejde-li zbylými kostkami hrát, nebo
  žádná nezbývá, hází soupeř (`pass` je jen pro kolo, ve kterém nešlo vůbec nic).
- **Konec bez vítěze:** začínalo-li by kolo po `max_turns`, nebo `timeout`: vyhrává, komu zbývá méně polí, shoda
  `"draw"`, `byPips = true`.

## AI

`l = level − 1`, váhy `w` podle pořadí v tabulce.

1. `err = ai.nextInt(100) < aiErrorPct[l]` (losuje se vždy). Nejde-li nic, `pass`. `err` →
   `legal[ai.nextInt(len)]`. Jediný krok → ten.
2. **Konce kola:** projdou se všechna pokračování do hloubky (kroky v pořadí `legalActions`, bez povinnosti),
   nechají se jen ta s nejvíc kroky; stejná pozice se stejným zbytkem kostek se prochází jednou. Konec si pamatuje
   svůj první krok; není-li legální, vypadne.
3. Ohodnotí se každý konec (níže) a seřadí se sestupně (shoda → dřívější). Je-li `aiReplies[l] > 1`, u prvních
   tolika se spočte součet přes 36 hodů (dvojice jednou, ostatní dvakrát, `a` 1–6, `b` 1–a) z nejlepšího
   hodnocení, kterého soupeř dosáhne; vyhrává nejnižší, shoda → dřívější. Vyhrává-li už první konec partii, hraje
   se rovnou. Zahraje se jeho první krok; další krok kola se rozhoduje znovu.

**Hodnocení** pozice pro stranu po jejím kole: partie vyhraná 100 000, mars 200 000. Jinak
`(soupeřova pips − moje) · w[0]`. Bez kontaktu (nejzadnější kámen můj + jeho `< 23`) ještě `(jeho kamenů na desce −
mých) · 2 · w[0]`. S kontaktem `− floor(ohrožení moje · w[1] / 36) + floor(ohrožení jeho · w[1] / 144) + tvar můj
− tvar jeho`.

- **Ohrožení:** za každý osamocený kámen na `k ≤ 23` `min(36, součet HITS[vzdálenost])` přes soupeřovy klíny a
  hrázku za ním (vzdálenost `j + k − 23 ≥ 1`), krát `24 − k + 8`. `HITS` 1–24: 11, 12, 14, 15, 15, 17, 6, 6, 5, 3,
  2, 3, 0, 0, 1, 1, 0, 1, 0, 1, 0, 0, 0, 1.
- **Tvar:** za každý klín domu se dvěma a více kameny `w[2]`; za třetí a další klín v souvislé řadě obsazených
  klínů do `k = 11` po `w[3]`; obsazený klín `k` 18–20 `w[4]`; za pátý a další kámen na klínu `−w[5]`; za každý
  soupeřův kámen na hrázce `obsazené klíny domu · w[6]`.

Naměřeno (150 partií na dvojici, strana vlevo): úroveň 2 proti 1 56 %, 3 proti 2 58 %, 4 proti 3 62 %, 5 proti 4
59 %; 5 proti 1 97 % (60 partií), náhodný hráč proti úrovni 1 7 %. Medián kolem 50 kol obou stran dohromady.

## Výsledek a hvězdy

`{winner, stars, score, mars, byPips, turns}`. `lead` = soupeřova `pips` − hráčova. Výhra: `byPips` 1★; mars nebo
`lead ≥ starPips[0]` 3★, `lead ≥ starPips[1]` 2★, jinak 1★. Jinak 0★. `score` při výhře `lead`, u marsu dvojnásobek,
jinak 0.

## UI

- **Na výšku** leží deska na boku: klíny jdou zleva a zprava, hrázka vodorovně uprostřed. Hráčův dům je vpravo
  dole (`k` 0 u spodního okraje), kameny jdou zleva zdola nahoru, přes horní okraj a vpravo dolů. **Na šířku** je
  deska klasická: dům vpravo dole, hrázka svisle. Klín je na obojím dost široký na prst.
- Dům má tyrkysový okraj. Kameny, které mohou táhnout, mají žlutý kroužek; po klepnutí se ukážou cíle. Cíl
  vyvedení je odkladiště u domu. Při jediném možném kameni se vybere sám.
- Víc než pět kamenů na klínu ukáže číslo. Kostky jsou na hrázce nebo vedle desky, zahrané zblednou.
- Bez tahu se hráč musí dotknout tlačítka (`nardNoMove`), soupeřovo kolo bez tahu i nehratelný
  zbytek vlastního hodu (`nardRestLost`) ohlásí řádek. Soupeř táhne po
  jednom kameni a poslední kroky jsou vidět.
- Pod deskou zbývající pole obou stran (`nardPips`). Mars a konec na pole vysvětlí řádek pod výsledkem.

## Hraniční případy

- Z hrázky se vstupuje na `24 − d`, tedy do soupeřova domu; dokud tam kámen stojí, jiný se nehne.
- Vyhodit jde i v domě při vyvádění; pak se nesmí vyvádět, dokud se kámen nevrátí domů.
- Hráč, který z hrázky nemůže vstoupit, kolo vynechá celé.
