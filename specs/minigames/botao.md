# Knoflíkový fotbal

**version: 1** · engine `flick` · P0 · vektory `vectors/botao.json` · kontrakt
`specs/minigames/README.md` · fyzika `specs/minigames/fyzika.md` v1

## Účel

Brazilský stolní fotbal z knoflíků (futebol de botão; METROPOLE_PLAN 9.4 č. 96,
`plans/M10_RIO.md` bod 6). Hřiště na výšku, hráčovo mužstvo dole, soupeř (NPC) nahoře. Strany se
střídají po jednom cvrnku: hráč táhne od svého knoflíku, směr tahu je směr cvrnku, délka síla.
Knoflík strčí do míčku, míček do branky. Kdo dá první `goals` gólů, vyhrál. Mužstva mají jen
fiktivní barvy z `design/tokens.json`, žádné skutečné kluby ani dresy (plán X12).

## Config

`content/tuning.yaml` → `minigames.botao`; ve vektoru
`{w, h, ballR, buttonR, ballM, buttonM, goalHalf, formation, eBody, eWall, decBall, decButton, maxSpeed, maxSteps, goals, maxFlicks, aiCandidates, aiScatter, aiPowerBase, aiPowerPerM, starMargins}`.

| klíč | význam | default |
|---|---|---|
| `w`, `h` | hřiště (u = 0,01 mm), y nahoru, hráč dole | 60000, 90000 |
| `ball_r`, `button_r` | poloměr míčku a knoflíku | 1200, 2500 |
| `ball_m`, `button_m` | hmotnost míčku a knoflíku | 1, 3 |
| `goal_half` | polovina šířky branky (střed `w div 2`) | 6000 |
| `formation` | hráčovy knoflíky po dvojicích (x, y), index 0–4 | `[30000,5000, 16000,18000, 44000,18000, 22000,34000, 38000,34000]` |
| `e_body`, `e_wall` | odrazivost těleso–těleso a o mantinel (‰) | 900, 700 |
| `dec_ball`, `dec_button` | zpomalení míčku a knoflíku (u/krok²) | 10, 4 |
| `max_speed` | rychlost knoflíku při síle 100 (u/krok) | 700 |
| `max_steps` | strop kroků na cvrnk | 1200 |
| `goals` | gólů k výhře | 3 |
| `max_flicks` | strop cvrnků obou stran, pak konec | 40 |
| `ai_candidates` | kolik cvrnků AI zkusí, úroveň 1–5 | [2, 4, 6, 9, 15] |
| `ai_scatter` | rozptyl AI na normovaném míření (u), úroveň 1–5 | [9000, 5000, 3000, 1600, 700] |
| `ai_power_base`, `ai_power_per_m` | síla AI = základ + za každý metr dráhy | 55, 120 |
| `star_margins` | rozdíl gólů výhry pro 3★, 2★ | [3, 2] |
| `steps_per_frame` | kroků simulace na snímek (jen UI, 240 kroků/s) | 4 |
| `time_cap_s`, `ai_think_s` | strop a pauza před cvrnkem AI (UI) | 360, 0.8 |

`n` = počet knoflíků jednoho mužstva = `len(formation) div 2`. Mezivýsledky fyziky zůstávají
s defaulty pod `2^53` (`|vn| < 2 × 10^7`); míček po srážce s knoflíkem nepřekročí rychlost
`ballR` za krok, protože `maxSpeed × (1000 + eBody) × buttonM / ((ballM + buttonM) × 1000) <
ballR`.

## Hřiště

- **Tělesa** (pořadí indexů ve fyzice): 0 míček (`ballR`, `ballM`, tření `decBall`), 1…n hráčovy
  knoflíky, n+1…2n soupeřovy (`buttonR`, `buttonM`, tření `decButton`); `eBody` pro všechny dvojice.
- **Výchozí postavení:** míček `(w div 2, h div 2)`; hráčův knoflík `i` na `(formation[2i],
  formation[2i + 1])`, soupeřův knoflík `i` zrcadlově na `(w − formation[2i], h − formation[2i + 1])`.
- **Mantinely** = šest statických obdélníků v tomto pořadí (`T = 20000`, `mid = w div 2`,
  `g = goalHalf`), odrazivost `eWall`: levý `[−T, 0] × [−T, h + T]`, pravý `[w, w + T] × [−T, h + T]`,
  dolní levý `[0, mid − g] × [−T, 0]`, dolní pravý `[mid + g, w] × [−T, 0]`, horní levý
  `[0, mid − g] × [h, h + T]`, horní pravý `[mid + g, w] × [h, h + T]`. Mezi dolními a mezi horními
  je ústí branky; jeho rohy jsou tyče.
- **Zachycení** (krok 2 fyziky): tělesa s `on` v pořadí indexů; těleso, jehož střed je za brankovou
  čarou (`y < 0` nebo `y > h`) a `|x − mid| ≤ g`:
  - míček (index 0): **gól** – `y < 0` dal soupeř (`"ai"`), `y > h` hráč (`"player"`); míček
    `on = false` a simulace končí (kroky 3–5 se neprovedou, jako u minigolfu);
  - knoflík: `on = false` (zajel do branky), simulace pokračuje.

## Stav

```
{ ball, player, ai, turn, playerGoals, aiGoals, flicks, last, over }
```

- `ball = {x, y}`, `player` a `ai` = `n` × `{x, y}` (index = knoflík).
- `turn` `"player"` | `"ai"`; `flicks` počet odehraných cvrnků obou stran.
- `last = {by, b, goal}` posledního cvrnku: kdo, kterým knoflíkem, `goal` `""` | `"player"` |
  `"ai"` (kdo dal gól); na začátku `{by: "", b: −1, goal: ""}`.
- `init`: výchozí postavení, `turn = "player"` (hráč rozehrává), góly a `flicks` 0, `over = false`.
  Hra náhodu pravidel nepoužívá; stav nemá `rng`.

## Akce

`{"by": "player" | "ai", "op": "flick", "b": int, "x": int, "y": int, "power": int}` – knoflík
`b` (0 až n − 1) strany `by`, bod míření (u) a síla 1–100; `{"by": "timeout"}`. Nelegální: po
konci, strana mimo tah, `op` jiné než `flick`, `b` mimo rozsah, síla mimo 1–100, necelá čísla,
bod míření ve středu knoflíku. `legalActions` vrací prázdné pole.

## Cvrnk

1. Svět podle „Hřiště“ z polohy ve stavu, vše v klidu a `on`. Knoflík strany `by` s indexem `b`
   dostane rychlost podle „Úder“ ve fyzice (`sp = trunc(power × maxSpeed / 100)`), bez rozptylu.
   Simulace do klidu nebo do gólu (`maxSteps`, „Konec simulace“ ve fyzice).
2. **Gól:** `playerGoals` nebo `aiGoals` `+= 1`; všechna tělesa na výchozí postavení; rozehrává
   strana, která gól dostala (`turn` = ta druhá než střelec gólu).
3. **Bez gólu:** knoflík, který zajel do branky (`on = false`), se vrátí na své výchozí místo
   (i kdyby tam něco leželo); ostatní zůstanou, kde se zastavily. `turn` přejde na druhou stranu.
4. `flicks += 1`, `last = {by, b, goal}`. Když má některá strana `goals` gólů nebo
   `flicks ≥ maxFlicks`, `over = true`.

Vlastní gól platí: míček v dolní brance je gól soupeře, ať cvrnkl kdokoli.

`timeout`: `over = true`, nic jiného se nemění.

## AI

Útočí na dolní branku (`y = 0`). Rozhoduje na kopii stavu, simulace bez rozptylu, rozpočet = počet
zkoušených cvrnků:

1. **Cíle** v tomto pořadí: `(mid, 0)`, `(mid − g div 2, 0)`, `(mid + g div 2, 0)`.
2. Pro každý soupeřův knoflík `b` (0 až n − 1) a každý cíl `T` (v pořadí) **kandidát**: míček `B`,
   `L = isqrt(|T − B|²)`, `L = 0` se přeskočí; místo dotyku `G = B − trunc((T − B) × (ballR +
   buttonR) / L)` po složkách; knoflík `P`, `Lc = isqrt(|G − P|²)`, `Lc = 0` se přeskočí;
   `ease = Lc + L`; síla `clamp(aiPowerBase + trunc(ease × aiPowerPerM / 100000), 20, 100)`;
   míření = `G`.
3. Kandidáti se stabilně seřadí podle `ease` vzestupně a vezme se prvních
   `aiCandidates[level − 1]`.
4. Každý se zahraje na kopii jako cvrnk strany `"ai"` (celý cvrnk včetně bodů 2–4). Hodnota:
   gól AI `+100000`, gól hráče `−100000`, jinak `−isqrt(|B' − (mid, 0)|²)` (vzdálenost míčku po
   cvrnku od středu dolní branky). Vítězí nejvyšší, při shodě dřívější.
5. Rozptyl: z míření vítěze se udělá normované míření (`AIM_R` z fyziky, od středu jeho knoflíku)
   a přičte se `ex = ai.nextInt(2s + 1) − s`, pak `ey` stejně, `s = aiScatter[level − 1]`. Tyto
   dva tahy z `ai` jsou **vždy**. Výsledek `{by: "ai", op: "flick", b, x, y, power}`.
6. Bez kandidáta (všechny přeskočené): knoflík 0, míření na střed míčku, síla 50, rozptyl stejně.

## Výsledek a hvězdy

`{winner, stars, score, playerGoals, aiGoals}`: víc gólů vyhrává, shoda `"draw"`;
`score = playerGoals`. Výhra hráče o `≥ starMargins[0]` → 3★, `≥ starMargins[1]` → 2★, jinak 1★;
jinak 0★.

## UI

Hřiště na výšku s fiktivními barvami mužstev (žádné skutečné dresy), hráč dole. Prst stiskne
vlastní knoflík (nejbližší do `1,5 × buttonR`) a táhne: směr tahu míří, délka dává sílu (pruh),
vodicí čára od knoflíku. Simulaci kreslí krokováním (`steps_per_frame`), výsledek bere z `apply`.
Řádek nahoře: skóre `botaoScore` a cvrnky `botaoFlicks`; po gólu toast `botaoGoal`.

## Hraniční případy

- Cvrnk, který se nikoho nedotkne, je legální; tah přejde.
- Knoflík i míček mohou ve stejném cvrnku zajet do branky; míček má index 0, takže gól se
  vyhodnotí dřív a všechno se postaví znovu.
- Míček zastavený v ústí branky před čarou (střed `0 ≤ y ≤ h`) gól není.
- Po gólu, kterým hra skončila, se tělesa stejně postaví na výchozí místa a `turn` se spočte
  jako u každého gólu.

## Upřesnění v1

- Zachycení se kontroluje po kroku 1 (pohyb) v každém kroku; střed přesně na čáře (`y = 0`,
  `y = h`) ještě za čarou není. Těleso za čarou mimo ústí (`|x − mid| > g`) se nezachytí (při
  rychlostech pod poloměrem nenastane, odrazí ho mantinel).
- Knoflík vypnutý v brance se do konce cvrnku nehýbe a s ničím nekoliduje; vrací se až v bodě 3.
- `timeout` změní jen `over`; `turn`, `flicks` a `last` zůstanou. `result.winner` se počítá jen
  z gólů.
- AI zkouší kandidáty jako cvrnk strany `"ai"` bez ohledu na `turn`; hodnota se bere z celého
  cvrnku včetně vrácení knoflíků a případného nového postavení po gólu. Při shodě `ease` rozhoduje
  pořadí vzniku (knoflík, pak cíl).
- Vektory `vectors/botao.json` (11 případů) nahrál W; F je přehrává shodně.
