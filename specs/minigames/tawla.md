# Tawla

**version: 1** · engine `board` · P0 · vektory `vectors/tawla.json` · kontrakt
`specs/minigames/README.md` · plán: `plans/M26_KAHIRA.md` bod 6 (místní hry, X8) · parita F-222 · jen Káhira

## Účel

Tawla (egyptské vrhcáby) v ahwě, káhirské kavárně se šíšou: 15 kamenů na každé straně, dvě kostky, 24 klínů. Vlastní
text pravidel tradiční hry; desku kreslí klient procedurálně a sdílí ji s takhte nard (`specs/minigames/nard.md`):
stejná geometrie, barvy a ovládání, jiná pravidla.

**Zvolená varianta: „31“ (wahed w talateen).** V egyptských kavárnách se hrají hlavně tři hry tawly: 'ada
(obyčejný backgammon s vyhazováním), mahbusa (osamocený kámen se dá „zavřít“ soupeřovým kamenem) a 31. 'Ada je
pravidly takhte nard z Teheránu, takže by Káhira jen zopakovala jinou hru. Mezi 31 a mahbusou volíme 31: je to
nejrozšířenější tawla arabského světa se jménem, které se ve hře dá rovnou použít, nikdo v ní nikoho nevyhazuje
ani nezavírá, a tak se pravidla vejdou na tři řádky a hráč backgammonu se učí jen dvě věci (start na jednom klínu
a „kde stojí soupeř, tam nesmíš“). Mahbusa by potřebovala další stav (zavřené kameny) a vlastní nápovědu.

**Zjednodušení:** jedna partie, ne série do 31 bodů (ta by na telefonu trvala přes hodinu); vítěz si jako
v kavárně počítá kameny, které poraženému zůstaly na desce, a to je skóre partie. Žádná sázka ani peníze (R11);
hází pravidla sama; po hodu o začátek hází začínající znovu oběma kostkami (jako nard); partie má nejvýš
`max_turns` kol.

`casino_like: false`: hra je o postupu kamenů a bez sázek.

## Config

`content/tuning.yaml` → `minigames.tawla`; ve vektoru camelCase stejné klíče bez klíčů UI.

| klíč | význam | default |
|---|---|---|
| `max_turns` | nejvýš kol (hodů) obou stran, pak rozhodnou zbývající pole | 240 |
| `ai_error_pct` | šance náhodného kroku, úroveň 1–5 | [40, 25, 12, 5, 0] |
| `ai_replies` | kolik nejlepších konců kola se ověří proti všem 36 hodům soupeře | [0, 0, 0, 3, 5] |
| `ai_weights` | váhy: pole, klín v soupeřově cestě, blok takových klínů, přebytek na klínu | [4, 10, 12, 3] |
| `star_men` | kolik soupeřových kamenů zůstalo na desce pro 3★ a 2★ | [10, 5] |
| `time_cap_s`, `ai_think_s` | jen UI | 720, 0,6 |

## Deska

Každá strana počítá klíny ze svého pohledu: index `k` 0–23 = kámen je `k + 1` polí od vyvedení, dům je 0–5. Táhne
se k nižším číslům. Obě strany jdou kolem desky **stejným směrem** a startují úhlopříčně proti sobě: klín `k`
jedné strany je klín `(k + 12) mod 24` druhé. Hrázka (bar) je jen střed desky, nic na ni nejde.
**Rozestavení** obou stran: všech 15 kamenů na `k = 23` (soupeřův klín 11). `pips` strany = součet `(k + 1)`
jejích kamenů (začátek 360).

## Stav

```
{ men, off, turn, dice, left, opening, turns, winner, byPips, over, rng }
```

- Strany 0 hráč, 1 soupeř. `men`: dvě pole po 24 počtech (index `k`). `off`: vyvedené kameny.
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
- **Krok** z `from` kostkou `d`, `to = from − d`, platí všechno:
  - na `from` je vlastní kámen;
  - **první kámen napřed:** je-li `from = 23`, na 23 už není všech 15 a žádný vlastní kámen nestojí na `k ≤ 10`
    (za soupeřovým startem), krok nejde;
  - `to ≥ 0`: na soupeřově klínu `(to + 12) mod 24` nesmí stát žádný kámen (klín drží i jediný, nevyhazuje se);
  - `to ≥ 0`: **žádná zeď:** po kroku nesmí mít táhnoucí strana šest obsazených klínů v řadě (počítáno
    v soupeřově číslování `q`, bez přetočení přes 23/0), za kterými (`q` vyšší než nejvyšší klín řady) stojí
    soupeřův kámen;
  - `to < 0` (vyvedení): všechny vlastní kameny jsou v domě a buď `to = −1`, nebo za `from` (výš) žádný není.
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

`l = level − 1`, váhy `w` podle pořadí v tabulce. Postup je stejný jako u nard (`nard.md`, AI 1–3), jiné je jen
hodnocení.

1. `err = ai.nextInt(100) < aiErrorPct[l]` (losuje se vždy). Nejde-li nic, `pass`. `err` →
   `legal[ai.nextInt(len)]`. Jediný krok → ten.
2. **Konce kola:** projdou se všechna pokračování do hloubky (kroky v pořadí `legalActions`, bez povinnosti),
   nechají se jen ta s nejvíc kroky; stejná pozice se stejným zbytkem kostek se prochází jednou. Konec si pamatuje
   svůj první krok; není-li legální, vypadne.
3. Ohodnotí se každý konec (níže) a seřadí se sestupně (shoda → dřívější). Je-li `aiReplies[l] > 1`, u prvních
   tolika se spočte součet přes 36 hodů (dvojice jednou, ostatní dvakrát, `a` 1–6, `b` 1–a) z nejlepšího
   hodnocení, kterého soupeř dosáhne; vyhrává nejnižší, shoda → dřívější. Vyhrává-li už první konec partii, hraje
   se rovnou. Zahraje se jeho první krok; další krok kola se rozhoduje znovu.

**Hodnocení** pozice pro stranu po jejím kole: partie vyhraná `100 000 + 1 000 ·` soupeřových kamenů na desce.
Jinak `(soupeřova pips − moje) · w[0] + tvar můj − tvar jeho`.

- **Tvar** strany: projdou se klíny soupeřovým číslováním `q` 0–23 (vlastní klín `(q + 12) mod 24`). Obsazený klín
  s `q` nižším než soupeřův nejzadnější kámen (stojí mu v cestě) `w[1]`, a je-li i předchozí `q` takový, ještě
  `w[2]`; jinak se řada přeruší. Za pátý a další kámen na klínu mimo start (`k ≠ 23`) `−w[3]`.

Naměřeno (150 partií na dvojici, strana vlevo, `web/`): úroveň 2 proti 1 61 %, 3 proti 2 61 %, 4 proti 3 61 %,
5 proti 4 65 % (100 partií); 5 proti 1 78 %, náhodný hráč proti úrovni 1 33 %, proti úrovni 5 15 %. Bez tvaru
(jen pole) vyhrává úroveň 3 proti plné úrovni 3 jen 29 %. Medián kolem 93 kol obou stran dohromady; vítěz nechá
soupeři na desce medián 7 kamenů.

## Výsledek a hvězdy

`{winner, stars, score, men, byPips, turns}`. `men` = soupeřovy kameny na desce (`15 − off[1]`), když vyhrál
hráč, jinak 0. Výhra: `byPips` 1★; `men ≥ starMen[0]` 3★, `men ≥ starMen[1]` 2★, jinak 1★. Jinak 0★.
`score = men`.

## UI

- Deska, kameny, kostky, ovládání a rozložení na výšku i na šířku jako nard (sdílené kreslení `drawNardBoard`
  ve webu, `NardBoardPainter` ve Flutteru); soupeřovy kameny se kreslí na hráčův klín `(k + 12) mod 24`, hrázka
  je prázdná.
- Hráčův start je klín 23 (kde má v nard dva zadní kameny), soupeřův start je hráčův klín 11 úhlopříčně
  naproti; oba jdou kolem desky stejným směrem jako hráč v nard, dům hráče má tyrkysový okraj.
- Bez tahu tlačítko (`tawlaNoMove`); dokud první kámen nemine soupeřův start a zbytek čeká, řádek
  `tawlaRunner`; soupeřovo kolo bez tahu i nehratelný zbytek vlastního hodu (`tawlaRestLost`) ohlásí řádek.
- Pod deskou zbývající pole obou stran (`tawlaPips`). Pod výsledkem řádek `tawlaMen` (kolik kamenů soupeři
  zůstalo), konec na pole `tawlaByPips`.

## Hraniční případy

- Soupeřův start (vlastní klín 11) je obsazený, dokud z něj soupeř neodtáhne všechny kameny; první kámen ho musí
  přeskočit.
- Uvízne-li první kámen (všechny jeho cíle obsadil soupeř), strana nehraje a kolo propadá.
- Zeď z pěti klínů je dovolená; šestý klín v řadě jen tehdy, když za řadou už žádný soupeřův kámen nečeká.
