# Snooker

**version: 1** · engine `flick` · P0 · vektory `vectors/snooker.json` · kontrakt
`specs/minigames/README.md` · fyzika `specs/minigames/fyzika.md` v1

## Účel

Místní hra Londýna (METROPOLE_PLAN 9.4 č. 74, `plans/M15_LONDYN.md` bod 6): jeden rámec snookeru
proti NPC ve fiktivním klubu v Holbornu. Potápí se střídavě červená a barva, barvy se vracejí na svá
místa, nakonec se potopí popořadě.

Hraje se **šest červených** (skutečná varianta „six-red“), ne patnáct: v simulacích vyjde rámec na
35–65 úderů obou stran, tedy 5–8 minut. Patnáct červených by mělo přes dvojnásobek a nevešlo by se
do stropu 10 minut (9.2).

## Čím se liší od kulečníku (`kulecnik`)

- Větší stůl, menší koule a těsnější kapsy; míření a síla jsou **dva kroky** (natočit, pak potáhnout
  pruh), protože tu jde o přesnost.
- Body místo skupin, barvy se vracejí, po sobě jdoucí potopené koule tvoří náběh (break).
- Bílá v ruce jen v půlkruhu D (první úder a po potopení bílé).
- AI hraje i obranu: když nemá co potopit, nechá bílou daleko od koulí na řadě.

## Zjednodušení proti skutečným pravidlům

- Barva se **nehlásí**: platí ta, kterou bílá trefí jako první.
- Bez **free ball**: po faulu hraje soupeř z místa, i když je zakrytý.
- Bez pravidla **miss** a bez „hraj znovu“: faul stojí body a tah přejde.
- Rámec končí, jakmile v závěru na barvy náskok přesáhne součet barev na stole (ve skutečnosti se
  hraje dál nebo se soupeř vzdá).
- Bez skoků, rotací a doteku (touching ball). Strop `max_shots` úderů.

## Config

`content/tuning.yaml` → `minigames.snooker`; ve vektoru
`{tableW, tableH, ballR, pockets, reds, rackY, rackDx, rackDy, baulkY, dR, spots, maxSpeed, dec, eBall, eCushion, maxSteps, maxShots, foulMin, aiCandidates, aiContacts, aiScatter, aiPowerBase, aiPowerPerM, aiSafePower, aiCaution, starMargins}`.

| klíč | význam | default |
|---|---|---|
| `table_w`, `table_h` | hrací plocha (u = 0,001 mm), klubový sedmistopý stůl, y nahoru | 1070000, 2140000 |
| `ball_r` | poloměr koule | 26250 |
| `pockets` | kapsy po trojicích (x, y, poloměr zachycení), index 0–5 | rohy 50000, středy 42000 |
| `reds` | počet červených | 6 |
| `rack_y`, `rack_dx`, `rack_dy` | vrchol trojúhelníku a rozteče | 1666000, 53500, 46500 |
| `baulk_y`, `d_r` | základní čára a poloměr půlkruhu D (střed `(table_w div 2, baulk_y)`) | 442000, 175000 |
| `spots` | místa barev 2–7 po dvojicích (x, y) | žlutá, zelená, hnědá, modrá, růžová, černá |
| `max_speed` | rychlost při síle 100 (u/krok) | 25000 |
| `dec` | zpomalení (u/krok²) | 40 |
| `e_ball`, `e_cushion` | odrazivost koule–koule, koule–mantinel (‰) | 950, 780 |
| `max_steps`, `max_shots` | strop kroků na úder, úderů na rámec | 4800, 120 |
| `foul_min` | nejmenší trest za faul | 4 |
| `ai_candidates`, `ai_contacts` | kolik potopení a kolik koulí pro obranu AI zkusí, úroveň 1–5 | [4, 8, 12, 18, 24], [1, 2, 2, 3, 3] |
| `ai_scatter` | rozptyl AI na normovaném míření (u), úroveň 1–5 | [3200, 2200, 1400, 850, 420] |
| `ai_power_base`, `ai_power_per_m`, `ai_safe_power` | síla AI | 22, 22, 30 |
| `ai_caution` | jak moc AI vadí dlouhé a tenké údery, úroveň 1–5 | [900, 800, 700, 600, 500] |
| `star_margins` | rozdíl bodů výhry pro 3★, 2★ | [25, 12] |
| `steps_per_frame`, `time_cap_s`, `ai_think_s` | jen UI | 4, 600, 0.8 |

Jednotka je 10× jemnější než v `kulecnik`: tření se zaokrouhluje po složkách a v hrubých jednotkách by
se dlouhý šikmý úder stáčel od vodicí čáry. Mezivýsledky zůstávají pod `2^53`: `|vn| ≤ 25000 × 52500 ×
1,42 < 1,9 × 10^9`, v čitateli `k` krát `1,95 × 10^6`, tedy pod `4 × 10^15`.

## Stůl

- Index koule: 0 bílá, 1…`reds` červené, dál žlutá, zelená, hnědá, modrá, růžová, černá.
  **Hodnota**: červená 1, barvy 2–7 v tomto pořadí.
- Mantinely jako v `kulecnik` s tloušťkou `T = 200000` (levý, pravý, dolní, horní), odrazivost
  `eCushion`. Kapsy zachytávají stejně (`dx² + dy² ≤ rp²`, pořadí 0–5, zápis do `pots`). Hmotnost
  koulí 1, tření `dec`.
- **Rozestavení:** červené po řadách `k` = 0, 1, …: koule `j` = 0–k má
  `x = tableW div 2 + trunc((2j − k) × rackDx / 2)`, `y = rackY + k × rackDy`, dokud jich není
  `reds`. Barvy na svých místech. Bílá na **výchozím místě**.
- **Výchozí místo bílé:** `q = dR div 4`; pro `j` = 0–3 a `i` v pořadí 2, −2, 1, −1, 3, −3, 0 první
  bod `(tableW div 2 + i × q, baulkY − j × q)`, kam smí bílá; jinak `(tableW div 2 + 2q, baulkY)`.
  **Bílá smí** na `(x, y)`, když `y ≤ baulkY`, vzdálenost od středu D je nejvýš `dR` a od každé
  koule na stole aspoň `2 × ballR`.

## Stav

```
{ balls, turn, on, scores, run, best, inHand, shots, last, winner, over }
```

- `balls` = `reds + 7` × `{x, y, on}`; `turn` `"player"` | `"ai"`.
- `on` koule na řadě: 1 červená, 0 libovolná barva, 2–7 právě tato barva.
- `scores = {player, ai}`; `run` rozehraný náběh strany na tahu; `best = {player, ai}` nejvyšší náběh.
- `inHand` bílou jde před úderem přemístit v D; `shots` počet úderů.
- `last = {by, firstHit, pots, pts, foul}`: `pts` body střelce, `foul` body soupeři (0 = bez faulu);
  na začátku `{"", −1, [], 0, 0}`. `winner` `""`, pak `"player"`, `"ai"`, `"draw"`.
- `init`: začíná hráč, `on = 1`, `inHand = true`. Hra náhodu pravidel nepoužívá, stav nemá `rng`.

## Akce

- `{"by", "op": "shot", "x", "y", "power"}` – bod míření (u) a síla 1–100;
- `{"by", "op": "place", "x", "y"}` – přemístí bílou (jen s `inHand`, kam smí); nic jiného nemění a
  jde opakovat;
- `{"by": "timeout"}`: `over = true`, vyhrává vyšší skóre, shoda `"draw"`.

Nelegální: po konci, strana mimo tah, necelá čísla, síla mimo 1–100, míření do středu bílé.
`legalActions` vrací prázdné pole.

## Úder

1. Simulace jako v `kulecnik` (bez rozptylu); `firstHit` a `pots` se zapisují stejně.
2. **Hodnota na řadě** `V`: při `on > 0` je to `on`; při `on = 0` hodnota koule `firstHit`, je-li to
   barva, jinak 0. Koule je „na řadě“, když má hodnotu `on` (při `on = 0` každá barva).
3. **Faul**, když: `firstHit = −1`; nebo `firstHit` není na řadě; nebo v `pots` je bílá nebo jiná
   koule než s hodnotou `V`. Trest = největší z `foulMin`, `V`, hodnoty špatně trefené první koule a
   hodnot špatně potopených koulí (bílá 0); vychází 4–7. Dostane ho soupeř, střelec nemá nic.
4. Bez faulu střelec dostane součet hodnot koulí v `pots` (víc červených najednou platí všechny).
5. **Vracení barev:** potopené barvy se vrátí při faulu nebo při `on = 0`, od nejvyšší hodnoty.
   Zkouší se vlastní místo, pak místa barev od 7 do 2, pak body nad vlastním místem po `ballR div 10`
   k hornímu mantinelu (`y ≤ tableH − ballR`), pak pod ním (`y ≥ ballR`); volné = každá jiná koule
   na stole aspoň `2 × ballR`. Když nic, vlastní místo. Červené se nevracejí nikdy.
6. Potopená bílá jde na výchozí místo a `inHand = true`, jinak `inHand = false`.
7. **Dál hraje** střelec, když získal body; jinak soupeř. `on`: po potopené červené (`on` bylo 1)
   0; jinak 1, dokud je na stole červená; jinak nejnižší barva na stole.
8. `run += pts`, `best` střelce = maximum; když tah přejde, `run = 0`. `shots += 1`.
9. **Konec:** po úderu na černou jako poslední (`on` bylo 7), který dal body nebo byl faul; nebo když
   `on ≥ 2` a náskok je větší než součet hodnot barev na stole; nebo `shots = maxShots`.
   **Rozhodující černá:** první případ při shodném skóre hru nekončí: ze stolu zmizí všechno, černá
   jde na své místo, bílá na výchozí s `inHand`, `on = 7`, hraje soupeř střelce.
   `winner` podle skóre, shoda (jen `maxShots`, `timeout`) `"draw"`.

## AI

Rozhoduje na kopii stavu bez rozptylu; bílou v ruce nechává na výchozím místě.

1. **Cíle** = koule na řadě podle vzdálenosti od bílé, při shodě podle indexu.
2. **Potopení:** každá koule na řadě `T` (podle indexu) a kapsa `P` (0–5): `L = isqrt(|P − T|²)`,
   ghost `G = T − trunc((P − T) × 2r / L)` po složkách, `Lc = isqrt(|G − C|²)` od bílé `C`; nulové
   délky se přeskočí. `cos = trunc(trunc((G − C)·(P − T) / L) × 1000 / Lc)`, `cos < 200` se přeskočí.
   `ease = trunc((Lc + L) × 1000 / cos)`, síla `clamp(aiPowerBase + trunc(ease × aiPowerPerM /
   1000000), 15, 100)`, míření `G`. Stabilně podle `ease`, prvních `aiCandidates[level − 1]`.
3. **Obrana:** prvních `aiContacts[level − 1]` cílů, `L` od bílé (0 přeskočit), kolmice
   `o = (trunc((C.y − T.y) × 3r / 2L), trunc((T.x − C.x) × 3r / 2L))`; míření `T`, `T + o`, `T − o`;
   síla `clamp(aiSafePower + trunc(L × aiPowerPerM / 2000000), 15, 100)`, `ease = 0`.
4. **Odraz:** když je dosud nejlepší hodnota záporná, nejbližší cíl zrcadlený přes levý, pravý, dolní
   a horní mantinel (`2r − x`, `2(W − r) − x`, `2r − y`, `2(H − r) − y`); síla
   `clamp(aiSafePower + trunc(L × aiPowerPerM / 1000000), 15, 100)`, `ease = 0`.
5. **Hodnota** po celém úderu: konec = výhra `+1000000`, prohra `−1000000`, remíza 0; faul
   `−1000 ×` trest. Jinak `near = min(99, isqrt(vzdálenost² bílé od nejbližší koule na řadě) div
   20000)` a: hraje-li dál AI, `1000 × pts + 200 − near − trunc(ease × aiCaution[level − 1] /
   1000000)`, jinak `near`. Vítězí nejvyšší, při shodě dřívější. Míření do středu bílé se přeskočí;
   bez kandidáta se míří na `(C.x, C.y + 1)` silou `aiSafePower`.
6. Rozptyl jako v `kulecnik` (normované míření, `ex`, pak `ey`, vždy dvě čísla z `ai`).

## Výsledek a hvězdy

`{winner, stars, score, playerPts, aiPts, bestRun}`: `score = playerPts`, `bestRun = best.player`.
Výhra o `≥ starMargins[0]` → 3★, `≥ starMargins[1]` → 2★, jinak 1★; jinak 0★.

## UI

- Stůl na výšku, na plátně širším než vyšším naležato (základní čára vlevo), ovládání vedle něj.
- **Míření:** tah po stole natáčí směr kolem bílé (dál od bílé jemněji), klepnutí zamíří na místo.
  Vodicí čára k první kouli, obrys bílé v místě dotyku; když je první koule na řadě, i směr jejího
  odchodu (u faulu chybí). S bílou v ruce se tahem za bílou přemísťuje v D.
- **Síla:** pruh `snookerPower`, tah doprava natahuje, puštění hraje, návrat doleva úder zruší.
- **Bez závislosti na barvách:** každá barva má na sobě svou hodnotu, červené jsou bez čísla, koule na
  řadě mají světlý kroužek a text říká, co je na řadě (`snookerOnRed`, `snookerOnAny`, `snookerOn2…7`).
- Nahoře skóre, pod ním tah, koule na řadě a náběh (`snookerBreak`); faul a body jako toast.

## Hraniční případy

- Potopená poslední červená: střelec má ještě libovolnou barvu (vrací se), potom jdou barvy popořadě.
- Na `on = 0` trefená červená a nic v kapse: trest 4.
- Potopená červená spolu s barvou je faul: barva se vrátí, červená ne.
- Bílá a koule na řadě v jednom úderu: faul s hodnotou té koule (nejméně 4).
- V závěru potopená barva na řadě a s ní jiná: faul, obě se vrátí.
