# Carrom

**version: 1** · engine `flick` · P0 · vektory `vectors/carrom.json` · kontrakt
`specs/minigames/README.md` · fyzika `specs/minigames/fyzika.md` v1 · plán `plans/M21_BOMBAJ.md`
bod 6 (místní hry, X8) · parita F-218 · jen Bombaj

## Účel

Místní hra Bombaje (METROPOLE_PLAN 9.4 č. 98, rozhodnutí Ol1na 2026-12-18): jedna hra („board“)
carromu proti NPC ve fiktivním klubu v Girgaumu. Čtvercová deska s kapsami v rozích, uprostřed
královna a kolem ní devět bílých a devět černých kamenů. Úderník se položí na vlastní základní čáru a
cvrnkne; kdo první potopí všechny své kameny, vyhrává.

Hraje se **jeden na jednoho** (skutečná dvouhra), hráč bílými a začíná, NPC černými. V simulacích
trvá hra 24–64 úderů obou stran, tedy 4–8 minut.

## Čím se liší od snookeru (`snooker`)

- Nemíří se bílou koulí z místa, kde zůstala: úderník se před každým úderem položí na vlastní
  základní čáru (hráč dole, NPC nahoře) a teprve odtud se míří. Poloha úderníku je součást úderu.
- Úderník je větší a dvakrát těžší než kameny (`striker_m`), kameny tak po zásahu letí rychleji.
- Body se nesbírají během hry, ale jednou na konci (body desky): kameny, které soupeři zůstaly,
  a královna.
- Kapsy jsou jen čtyři, v rozích.

## Zjednodušení proti skutečným pravidlům (ICF)

- Úderník smí letět **libovolným směrem**, i dozadu a bez doteku čar a kruhů na koncích základní
  čáry. Hrát se smí na kterýkoli kámen, i hned na královnu.
- Při **faulu** se vrátí na střed všechno, co úder potopil (i soupeřovy kameny), a navíc jeden už
  potopený kámen střelce (penalta). Ve skutečnosti soupeřovy kameny zůstávají dole.
- Bez prvního úderu na rozbití do tří pokusů, bez „due“ za kameny, které nejde vrátit, a bez
  dohrávání do 25 bodů v několika hrách: jedna hra.
- Královna se zakrývá vlastním kamenem v tomtéž nebo v příštím úderu; kdo potopí svůj poslední kámen
  dřív, než je královna zakrytá (kýmkoli), nebo soupeřův poslední kámen, fauluje.
- Strop `max_shots` úderů.

## Config

`content/tuning.yaml` → `minigames.carrom`; ve vektoru
`{board, coinR, strikerR, strikerM, pockets, rack, baseY, baseHalf, maxSpeed, dec, eCoin, eCushion, maxSteps, maxShots, queenPts, aiCandidates, aiContacts, aiScatter, aiPowerBase, aiPowerPerM, aiSafePower, aiCaution, starPoints}`.

| klíč | význam | default |
|---|---|---|
| `board` | strana čtvercové hrací plochy (u = 0,001 mm), y nahoru, hráčova základní čára dole | 740000 |
| `coin_r`, `striker_r` | poloměr kamene a úderníku | 15100, 20600 |
| `striker_m` | hmotnost úderníku (kámen má 1) | 2 |
| `pockets` | kapsy po trojicích (x, y, poloměr zachycení), index 0–3: vlevo dole, vpravo dole, vlevo nahoře, vpravo nahoře | rohy, 26000 |
| `rack` | posuny 18 kamenů od středu po dvojicích (dx, dy): 9 bílých, pak 9 černých | dva šestiúhelníkové kruhy |
| `base_y` | y hráčovy základní čáry; soupeřova je `board − base_y` | 118000 |
| `base_half` | jak daleko od středu smí úderník na čáře | 219000 |
| `max_speed` | rychlost úderníku při síle 100 (u/krok) | 11000 |
| `dec` | zpomalení (u/krok²) | 30 |
| `e_coin`, `e_cushion` | odrazivost těleso–těleso, těleso–mantinel (‰) | 900, 750 |
| `max_steps`, `max_shots` | strop kroků na úder, úderů na hru | 2400, 150 |
| `queen_pts` | body za zakrytou královnu | 3 |
| `ai_candidates`, `ai_contacts` | kolik potopení a kolik míst na čáře pro přímé rány AI zkusí, úroveň 1–5 | [4, 8, 12, 18, 24], [1, 1, 2, 2, 3] |
| `ai_scatter` | rozptyl AI na normovaném míření (u), úroveň 1–5 | [6000, 4000, 2500, 1400, 600] |
| `ai_power_base`, `ai_power_per_m`, `ai_safe_power` | síla AI | 30, 50, 40 |
| `ai_caution` | jak moc AI vadí dlouhé a tenké rány, úroveň 1–5 | [900, 800, 700, 600, 500] |
| `star_points` | body desky výhry pro 3★, 2★ | [7, 4] |
| `steps_per_frame`, `time_cap_s`, `ai_think_s` | jen UI | 4, 600, 0.8 |

Mezivýsledky zůstávají pod `2^53`: rychlosti jsou nejvýš asi `1,3 × max_speed` (kámen po zásahu
těžším úderníkem), `|vn| ≤ 2,6 × 10^4 × 35700 < 10^9`, v čitateli `k` krát `1,9 × 10^6`, tedy pod
`2 × 10^15`. Za krok se nic nepohne o víc než poloměr kamene, takže nic neproletí mantinelem ani kamenem.

## Deska

- **Kameny** `coins`: index 0 královna, 1–9 bílé (hráč), 10–18 černé (NPC). Kámen má poloměr
  `coinR` a hmotnost 1. **Úderník** se do stavu neukládá; existuje jen během úderu.
- **Rozestavení:** střed `m = board div 2`; královna na `(m, m)`, kámen `i` = 1–18 na
  `(m + rack[2(i − 1)], m + rack[2(i − 1) + 1])`.
- Mantinely jako v `snooker` s tloušťkou `T = 200000` (levý, pravý, dolní, horní), odrazivost
  `eCushion`. Kapsy zachytávají stejně (`dx² + dy² ≤ rp²`, kapsy 0–3).
- **Základní čára** strany: y = `baseY` (hráč), `board − baseY` (NPC). **Úderník smí** na `x`, když
  `|x − m| ≤ baseHalf` a od každého kamene na desce je střed úderníku aspoň `coinR + strikerR`.
- **Místa na čáře** v pevném pořadí: `q = baseHalf div 4`, `x = m + i × q` pro `i` = 0, 2, −2, 4, −4,
  1, −1, 3, −3. **Výchozí místo:** první z nich, kam úderník smí; jinak první volné `m + d`, pak
  `m − d` pro `d = coinR, 2 coinR, …` do `baseHalf`; jinak `m`.

## Stav

```
{ coins, turn, queen, shots, last, winner, over }
```

- `coins` = 19 × `{x, y, on}`; `turn` `"player"` | `"ai"`.
- `queen`: `""` na desce, `"pending"` potopená stranou na tahu a ještě nezakrytá, `"player"` / `"ai"`
  zakrytá touto stranou.
- `shots` počet úderů; `last = {by, pots, striker, foul}`: `pots` potopené kameny v pořadí pádu (v
  kroku podle indexu), `striker` padl úderník, `foul`; na začátku `{"", [], false, false}`.
- `winner` `""`, pak `"player"`, `"ai"`, `"draw"`.
- `init`: začíná hráč, `queen = ""`. Hra náhodu pravidel nepoužívá, stav nemá `rng`.

## Akce

- `{"by", "op": "shot", "sx", "x", "y", "power"}` – úderník na `(sx, základní čára strany)`, bod
  míření `(x, y)` (u) a síla 1–100;
- `{"by": "timeout"}`: `over = true`, vítěz jako při stropu úderů (níže).

Nelegální: po konci, strana mimo tah, necelá čísla, síla mimo 1–100, úderník tam, kam nesmí,
míření do středu úderníku. `legalActions` vrací prázdné pole.

## Úder

1. **Simulace** podle `fyzika.md`: těleso 0 úderník (`strikerR`, `strikerM`) na `(sx, y čáry)`,
   tělesa 1–19 kameny 0–18 (`coinR`, hmotnost 1, `on` podle stavu). Rychlost úderníku podle „Úder“ se
   `sp = trunc(power × maxSpeed / 100)`. Zachycení: každé těleso s `on` v pořadí indexů, kapsy 0–3,
   první zachytí; kámen se zapíše do `pots`, úderník nastaví `striker`. Konec jako „Konec simulace
   úderu“ s `maxSteps`. Kameny dostanou polohy a `on` z těles.
2. `mine` = v `pots` je kámen střelce; `Q` = v `pots` je královna. **Královna:** při `Q` je
   `queen` = střelec, když `mine`, jinak `"pending"`. Bez `Q`, když byla `"pending"`: střelec, když
   `mine`, jinak `""`.
3. **Faul**, když: padl úderník; nebo střelci nezbyl na desce kámen a královna není zakrytá (`""` nebo
   `"pending"`); nebo soupeři nezbyl kámen a střelci ano.
4. **Při faulu:** `queen` = `""`, pokud byla před úderem `"pending"`, jinak jako před úderem. Na střed
   se vrátí (Návrat na střed): královna, když byla před úderem `"pending"` nebo je v `pots`; pak kameny
   z `pots` vzestupně podle indexu; pak penalta, potopený kámen střelce s nejnižším indexem (když
   nějaký je). Hraje soupeř.
5. **Bez faulu:** když je `queen = ""` a před úderem byla `"pending"`, královna se vrátí na střed.
   Střelec hraje dál při `mine` nebo `Q`, jinak hraje soupeř.
6. `shots += 1`. **Konec:** bez faulu a střelci nezbyl kámen → vyhrává střelec. Jinak při `shots =
   maxShots` konec podle stropu.
7. **Strop úderů a `timeout`:** `tally(strana)` = jejích potopených kamenů + `queenPts`, když zakryla
   královnu. Vyšší `tally` vyhrává, shoda `"draw"`.

## Návrat na střed

Kámen `i` jde na první volné místo: `(m, m)`, pak `(m, m + k × (coinR div 10))` pro `k = 1, 2, …`
dokud `y ≤ board − coinR`, pak `(m, m − k × (coinR div 10))` dokud `y ≥ coinR`; volné = každý jiný
kámen na desce aspoň `2 × coinR`. Když nic, `(m, m)`. Vrácený kámen je `on`.

## AI

Rozhoduje na kopii stavu bez rozptylu pro stranu na tahu (vektory ho používají i za hráče).

1. **Cíle** = kameny strany na tahu na desce vzestupně, před nimi královna, když je `queen = ""`.
2. **Potopení:** pro každé místo na čáře (pořadí „Místa na čáře“), kam úderník smí, s úderníkem `S`,
   každý cíl `T` (pořadí cílů) a kapsu `P` (0–3): `d = coinR + strikerR`, `L = isqrt(|P − T|²)`,
   ghost `G = T − trunc((P − T) × d / L)` po složkách, `Lc = isqrt(|G − S|²)`; nulové délky se
   přeskočí. `cos = trunc(trunc((G − S)·(P − T) / L) × 1000 / Lc)`, `cos < 200` se přeskočí.
   `ease = trunc((Lc + L) × 1000 / cos)`, síla `clamp(aiPowerBase + trunc(ease × aiPowerPerM /
   1000000), 15, 100)`, míření `G`. Stabilně podle `ease`, prvních `aiCandidates[level − 1]`.
3. **Přímé rány:** když je dosud nejlepší hodnota záporná (nebo není žádná), pro prvních
   `aiContacts[level − 1]` míst na čáře, kam úderník smí: tři nejbližší cíle k úderníku (při shodě
   podle pořadí cílů), míření na střed cíle, síla `clamp(aiSafePower + trunc(L × aiPowerPerM /
   1000000), 15, 100)` s `L` od úderníku, `ease = 0`.
4. **Hodnota** po celém úderu (`me` strana na tahu): konec = výhra `+1000000`, prohra `−1000000`,
   remíza 0; faul `−5000`. Jinak `1000 × (vlastních v pots − soupeřových v pots)`, `+2000`, když
   `queen` je nově `me`, `+1000` při `"pending"`, `+200`, když `me` hraje dál, a `−trunc(ease ×
   aiCaution[level − 1] / 1000000)`. Vítězí nejvyšší, při shodě dřívější. Míření do středu úderníku se
   přeskočí; bez kandidáta úderník na výchozím místě míří na `(m, m)` silou `aiSafePower`.
5. **Rozptyl** jako v `snooker`: normované míření z `(sx, y čáry)`, `ex`, pak `ey` z `ai`
   (`nextInt(2 × scatter + 1) − scatter`), vždy dvě čísla; `sx` a síla beze změny.

## Výsledek a hvězdy

`{winner, stars, score, playerCoins, aiCoins, queen}`: `playerCoins`, `aiCoins` potopené kameny
stran, `queen` kdo zakryl královnu (`""` nikdo).
**Body desky** vítěze: dohrál-li všechny kameny, soupeřovy kameny na desce + `queenPts`, když
královnu zakryl vítěz; při stropu a `timeout` rozdíl `tally`. Remíza 0.
`score` = body desky, vyhrál-li hráč, jinak 0. Výhra s `≥ starPoints[0]` → 3★, `≥ starPoints[1]` →
2★, jinak 1★; jinak 0★.

## UI

- Čtvercová deska na výšku i na šířku stejně (hráčova čára dole), na šířku ovládání vedle ní.
- **Úderník:** tah po vlastní základní čáře (nebo přímo za úderník) ho posouvá; kam nesmí, tam
  nezajede. **Míření:** tah jinde po desce natáčí směr kolem úderníku, klepnutí zamíří na místo.
  Vodicí čára k prvnímu kameni, obrys úderníku v místě dotyku a směr odchodu kamene.
- **Síla:** pruh `carromPower`, tah doprava natahuje, puštění hraje, návrat doleva úder zruší.
- **Bez závislosti na barvách:** bílé a černé kameny se liší jasem, královna má uprostřed kroužek,
  úderník je větší a má hvězdu. Kameny, na které má hráč hrát, mají světlý kroužek; text říká, kolik
  kamenů má která strana dole (`carromScore`) a co je s královnou (`carromQueenCover`, …).
- Nahoře stav kamenů, pod ním tah; faul a zakrytá královna jako toast.

## Hraniční případy

- Královna a vlastní kámen v jednom úderu: královna je hned zakrytá.
- Královna sama: střelec hraje dál a musí ji zakrýt hned dalším úderem, jinak se vrátí na střed.
- Faul v úderu, kterým se měla zakrývat: královna se vrátí na střed.
- Poslední vlastní kámen spolu s královnou: zakrytá, výhra (body: soupeřovy kameny + 3).
- Poslední vlastní kámen, když královnu zakryl soupeř: výhra bez bodů za královnu.
- Potopený soupeřův kámen se počítá soupeři; střelec bez vlastního kamene nehraje dál.
- Penalta bez potopeného vlastního kamene: nic dalšího se nevrací.
