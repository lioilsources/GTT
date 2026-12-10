# Zvuk motoru a pneumatik

**version: 1** · P0 převodovka, otáčky a kvílení (`vectors/audio.json`, modul `audio`) · P1 kdy
hraje, nastavení, ztlumení · P2 barva zvuku · dogfooding Ol1na 2026-12 („kvílení pneumatik a zvuk
motoru“) · parita F-150 (P0), F-151 (P1), F-152 (P2)

## Účel

Auto hráče zní: motor podle otáček a zatížení, pneumatiky kvílí ve smyku a při prudkém brzdění,
na trávě a hlíně jen tlumeně duní. Žádné nahrávky: zvuk syntetizuje klient sám (jako rádio,
`specs/radio.md`), takže nic nepřibude do buildů, licence neřešíme a oba klienti zní stejně.
Převodovka, otáčky a síla kvílení jsou čistá logika P0 se zlatými vektory, shodná v obou
klientech; zvuk z nich je P2. Čísla jsou v `content/tuning.yaml` → `engine_audio`, texty v `i18n/`
(`sound*`, `perfOffAudio`). Za běhu se nic nestahuje ani neodesílá.

## Config (P0, z řízeného auta)

Profil auta `p` = `engine_audio.cars.<id auta>`, jinak `engine_audio.classes.<třída auta>`
(neznámá třída = `sedan`). `E = engine_audio`, `step_hz = drive.step_hz`, `top` = `top_speed`
řízeného auta (po úpravách z garáže, `specs/garage.md`). Klient z nich spočítá config modulu:

```
G = p.gears; topCms = round(top · 100)
gearCms[g − 1] = max(1, round(topCms · E.top_margin · (g / G) ^ E.gear_curve))   pro g = 1 … G
idleRpm = p.idle_rpm, maxRpm = p.max_rpm
upLowRpm = round(E.up_low · maxRpm), upHighRpm = round(E.up_high · maxRpm)
downRpm = round(E.down · maxRpm), revRpm = round(E.rev · maxRpm)
stopCms = round(E.stop_mps · 100)
loadStepPm = max(1, round(1000 / (E.load_s · step_hz)))
rpmUpStep = max(1, round(maxRpm / (E.rpm_up_s · step_hz)))
rpmDownStep = max(1, round(maxRpm / (E.rpm_down_s · step_hz)))
shiftSteps = round(E.shift_s · step_hz)
slipMinCms = round(skids.min_slip_mps · 100), slipFullCms = round(E.full_slip_mps · 100)
squealMinPm = round(E.squeal_min · 1000), brakePm = round(E.brake_squeal · 1000)
brakeMinCms = round(skids.brake_min_mps · 100)
attackPm = max(1, round(1000 / (E.attack_s · step_hz))), releasePm = max(1, round(1000 / (E.release_s · step_hz)))
```

`round` zaokrouhluje půlky nahoru (všechna čísla jsou kladná). `gearCms[g]` je rychlost v cm/s, při
které má převodový stupeň `g + 1` otáčky `maxRpm`. Kvílení začíná přesně tam, kde hra začne kreslit
stopy smyku (`skids.min_slip_mps`, `skids.brake_min_mps`, `specs/drive.md` „Smyk náprav“).

`init` selže, když `gearCms` je prázdné, není ostře rostoucí nebo má prvek ≤ 0, když neplatí
`0 ≤ idleRpm < maxRpm`, `downRpm < upLowRpm ≤ upHighRpm ≤ maxRpm`, `slipMinCms < slipFullCms`,
`0 ≤ squealMinPm ≤ 1000`, `0 ≤ brakePm ≤ 1000`, když je některý krok (`loadStepPm`, `rpmUpStep`,
`rpmDownStep`, `attackPm`, `releasePm`) < 1 nebo `shiftSteps < 0`, nebo když chybí pole či není
celé číslo.

## Stav (P0, modul `audio`)

```
config: {gearCms[], idleRpm, maxRpm, upLowRpm, upHighRpm, downRpm, revRpm, stopCms, loadStepPm,
         rpmUpStep, rpmDownStep, shiftSteps, slipMinCms, slipFullCms, squealMinPm, brakePm,
         brakeMinCms, attackPm, releasePm}
state:  {gear, rpm, load, shift, squeal, rumble, last}
```

- `gear` – zařazený stupeň 1 … `G` (couvání a stání = 1), `rpm` – otáčky, `load` – zatížení
  motoru v promile (0 … 1000), `shift` – kolik kroků ještě trvá řazení (zvuk ubere plyn),
  `squeal` – síla kvílení v promile, `rumble` – síla dunění pneumatik mimo asfalt v promile,
  `last` – `""`, `"up"` nebo `"down"` (řazení v tomto kroku).
- `init(config, seed)`: `gear = 1`, `rpm = idleRpm`, `load = 0`, `shift = 0`, `squeal = 0`,
  `rumble = 0`, `last = ""`. Modul nemá náhodu (`seed` se nepoužije).

## Akce

Jediná, jedna za pevný krok jízdy:
`{by: "player", op: "step", speedCms, throttlePm, slipCms, brake, surface}`

- `speedCms` – podélná rychlost auta v cm/s se znaménkem (`floor(forwardSpeed · 100)`, couvání < 0),
- `throttlePm` – plyn 0 … 1000: plný plyn (`specs/drive.md` v6: boost nebo klávesa plynu) = 1000;
  jinak pro zrychlení motoru `a > 0` (`accel` kroku jízdy) `min(1000, floor(1000 · a / (power · povrch)))`,
  jinak 0 (brzda, brzdění motorem, ruční brzda),
- `slipCms` – boční smyk zadní nápravy v cm/s (`floor(rearSlip · 100)`, ten, podle kterého se kreslí stopy),
- `brake` – auto brzdí (`braking` kroku jízdy),
- `surface` – povrch pod autem (`asphalt`, `grass`, `sand`, `dirt`, `forest`; `specs/nature.md`),
  mimo vrstvu 0 vždy `asphalt`.

Nelegální (`IllegalAction`): jiné `by` nebo `op`, chybějící nebo špatně typované pole, `throttlePm`
mimo 0 … 1000, záporné `slipCms`, prázdný `surface`. `legalActions(state)` = `[{step, speedCms: 0,
throttlePm: 0, slipCms: 0, brake: false, surface: "asphalt"}]`; `result` je vždy `null`,
`aiAction` je chyba.

## Pravidla `step`

1. `last = ""`, `shift = max(0, shift − 1)`.
2. `load += clamp(throttlePm − load, −loadStepPm, loadStepPm)`.
3. `v = |speedCms|`, `G = len(gearCms)`, otáčky stupně `r(g) = floor(v · maxRpm / gearCms[g − 1])`.
4. Řazení, v tomto pořadí:
   - `v < stopCms` nebo `speedCms < 0` → `gear = 1` (bez události);
   - jinak když `shift = 0`: `up = upLowRpm + floor((upHighRpm − upLowRpm) · load / 1000)`;
     když `gear < G` a `r(gear) ≥ up` → `gear += 1`, `last = "up"`, `shift = shiftSteps`;
     jinak když `gear > 1` a `r(gear) < downRpm` → `gear −= 1`, `last = "down"`, `shift = shiftSteps`.
     Za krok nejvýš jedno řazení; během `shift > 0` se neřadí (žádné cukání tam a zpět).
5. Cílové otáčky: `launch = gear = 1 ? idleRpm + floor((revRpm − idleRpm) · load / 1000) : idleRpm`
   (spojka v jedničce prokluzuje); `target = v < stopCms ? launch : max(launch, r(gear))`;
   `target = min(target, maxRpm)`.
6. `rpm += clamp(target − rpm, −rpmDownStep, rpmUpStep)`.
7. Kvílení: `s = 0`; když `slipCms ≥ slipMinCms`: `span = slipFullCms − slipMinCms`,
   `s = squealMinPm + floor((1000 − squealMinPm) · min(slipCms − slipMinCms, span) / span)`;
   když `brake` a `v > brakeMinCms`: `s = max(s, brakePm)`. Na asfaltu `cíl kvílení = s`,
   `cíl dunění = 0`; na jiném povrchu `cíl kvílení = 0`, `cíl dunění = s`.
8. `squeal` i `rumble` se ke svému cíli blíží nejvýš o `attackPm` za krok nahoru a o `releasePm`
   dolů (`x < cíl ? min(cíl, x + attackPm) : max(cíl, x − releasePm)`): plynulý náběh a dozvuk,
   žádné lupnutí.

Krokování: jednou za pevný krok jízdy (`specs/drive.md` „Snímek a pevný krok“). Klient smí kroky
jednoho snímku krokovat se stavem auta na konci snímku (stejná akce tolikrát, kolik kroků fyzika
udělala). Pauza a minihra = žádný krok. Přesednutí do jiného auta (`specs/cars.md`) = nový config
a nové `init`.

## Zvuk (P2)

Syntéza mono 48 kHz (W podle `AudioContext`), na oba kanály stejně. Mezi kroky se `rpm`, `load`,
`squeal` a `rumble` po vzorcích plynule dorovnávají (jednopólový filtr s časovou konstantou
`engine_audio.smooth_s`). Zatížení pro zvuk `L = load / 1000`, během `shift > 0` × 0,25 (řazení je
slyšet jako krátké ubrání plynu). `R = rpm / maxRpm`. Šum je xorshift32 se seedem 1 (žádné
`Math.random`, render je v obou klientech stejný).

- **Pístový motor** (`kind: piston`): frekvence zážehů `f = rpm / 60 · cyl / 2 · pitch`. Každý zážeh
  je jeden vzorek budicího impulzu o síle `a · √(30 / max(f, 30))` (stejná energie za sekundu při
  každých otáčkách), `a = 1 − rough · (0,5 · c_k + 0,5 · u)`, kde `c_k` je pevná nerovnost válce `k`
  (z šumu při startu) a `u` náhoda zážehu – nízký počet válců a vysoké `rough` dají „brblání“.
  K buzení se přidá šum sání `(0,03 + 0,12·L) · (0,3 + R)`. Buzení rozezní dvě rezonance těla
  (dvoupólové rezonátory, přeladění každých 64 vzorků): výfuk `tone · (220 + 260·R)` Hz s Q 4 a blok
  `tone · (650 + 1400 · R · (0,5 + 0,5·L))` Hz s Q 3; směs `0,15 · impulz e^(−12φ) + výfuk +
  (1,5 + L) · blok` (φ = fáze mezi zážehy). Dvě jednopólové dolní propusti `tone · (1500 + 3000·R)` Hz,
  hlasitost `3 · gain · (0,7 + 0,3·L) · (0,85 + 0,15·R)`. Volnoběh při stání má otáčky `idle_rpm`;
  rezonance drží zvuk i na reproduktoru telefonu nad 300 Hz.
- **Elektromotor** (`kind: electric`): kvílení měniče `sin(2πψ) + 0,3 · sin(4πψ)` na frekvenci
  `rpm / 60 · pitch` a trocha šumu, hlasitost `0,45 · gain · (0,15 + 0,85·L) · min(1, 20·R)` (v klidu ticho).
- **Bez motoru** (`kind: none`, kolo, koloběžka, rikša): motor mlčí, pneumatiky zní.
- **Kvílení pneumatik**: tón ~1,1 kHz (`1100 + 400 · squeal/1000` Hz plus pomalá náhodná procházka
  ±120 Hz) se 2. a 3. harmonickou, drsná amplituda (dolní propust šumu) a syčení (horní propust
  šumu); hlasitost `(squeal/1000)^1,5`, tón × 0,5, syčení × 0,2.
- **Dunění** mimo asfalt: šum přes dvě dolní propusti 150 Hz, hlasitost `4 · rumble / 1000`.
- **Výstup**: `master · (motor · hlasitost motoru + (kvílení + dunění) · hlasitost pneumatik)`,
  měkké omezení `x · (27 + x²) / (27 + 9x²)` a ořez na ±1 (nikdy nepřebudí).

- **Rána** (P2, tank `specs/ram.md` v1; pravidla modulu `audio` beze změny): jednorázový zvuk při odpalu auta nebo nárazu do tramvaje
  se silou `a = ram.sound.gain · min(1, rychlost / ram.sound.full_mps)` (× `ram.sound.chain_gain`
  u řetězu). Směs po dobu 0,25 s: dunivý sinus 70 Hz s obálkou `e^(−t/0,09)`, šum přes dolní
  propust 400 Hz s obálkou `e^(−t/0,06)` a plechové cvaknutí (šum přes horní propust 2 kHz,
  `e^(−t/0,02)`, × 0,3). Šum je xorshift32 se seedem 7. Jde do větve pneumatik (× hlasitost
  pneumatik, vypne se přepínačem Pneumatiky), nejvýš jedna rána za `ram.sound.min_gap_s`, a při
  pauze nehraje. Bez nahrávek (plán 09 K9).

## Ve hře (P1)

- **Kdy hraje** (čistá funkce `engineOutput(paused, hidden, talking) → play | duck | pause`):
  - `pause`: svět stojí (`specs/pause.md`: telefon, garáž, Pas, minihra a výsledek, dialog,
    pohlednice, Foťák, ladicí panel, …), skrytá karta / aplikace na pozadí, přerušení systémem
    (hovor). Zvuk se ztiší za `engine_audio.pause_fade_s` a syntéza stojí. Minihry ve světě
    (Taxi, drift, sprint) svět nezastaví, motor hraje.
  - `duck`: rádio právě mluví (`specs/radiotalk.md`): motor i pneumatiky × `engine_audio.talk_duck`.
  - `play` jinak. `pause` má přednost před `duck`.
- **Nastavení zařízení** (ne uložení hry): `{engine, engineVolume, tyres, tyresVolume}`; W
  `localStorage` `metropole:sound`, F `sound.json` v dokumentech. Výchozí `engine = true`,
  `tyres = true`, hlasitosti `engine_audio.engine_volume` a `tyres_volume`. Nečitelné nastavení
  nebo pole = výchozí; hlasitost se ořízne na 0 … 1. Obojí vypnuté = syntéza neběží.
- **Nastavení** v telefonu (`specs/phone.md`): oddíl `soundTitle` („Zvuk“) se dvěma řádky
  `soundEngine` („Zvuk motoru“) a `soundTyres` („Pneumatiky“), každý vypínač a posuvník hlasitosti
  0–100 %. Změna platí hned.
- **Přepínač ticha a jiná hudba**: stejně jako rádio. F audio session `audio_session`: iOS
  *ambient* + *mixWithOthers* (přepínač ticha ztlumí, hudba jiných aplikací hraje dál), Android
  *media* bez žádosti o focus. W: zvuk smí začít až po gestu uživatele (autoplay policy),
  `AudioContext` vzniká při prvním klepnutí nebo klávese.
- **Přesednutí**: nové auto = nový profil i config; mezi auty se zvuk prolne přes `smooth_s`.
- **Ostatní auta** (provoz, Spolu) zvuk motoru nemají (rozhodnutí v1: hluk mnoha aut by stál
  výkon a přehlušil vlastní auto).

## Výkon

- Syntéza ≤ 1 % jednoho jádra Macu (render offline ≥ 100× rychleji než reálný čas); stav
  modulu `audio` je pár celých čísel za krok.
- **W:** syntéza v `AudioWorklet` (mimo hlavní vlákno), vlastní `AudioContext` s
  `latencyHint: "interactive"`. Hlavní vlákno jednou za snímek pošle `{rpm, load, shift, squeal,
  rumble}` a při změně profil, hlasitosti a běh.
- **F:** syntéza v hlavním izolátu po blocích 512 vzorků (bez kopírování mezi izoláty, nízká
  latence), výstup `flutter_soloud` buffer stream (mono) jako rádio s předstihem `engine_audio.buffer_s`
  s; čerpá se ze snímku hry a z časovače 20 ms. Rádio a zvuk motoru sdílí jednu audio session a
  jeden engine SoLoud (`app/lib/audio/audio_out.dart`). Pauza = ztišení hlasu a jeho pozastavení (nic se
  nepočítá).
- Přepínač výkonu `audio` (`specs/diag.md` v2 „Přepínače výkonu“, popisek `perfOffAudio`):
  vypnuto = syntéza i hlas stojí (W zavře svůj `AudioContext`), modul `audio` dál nekrokuje.
  Úrovně kvality (`specs/quality.md`) zvuk nemění.
- Hlasitost (offline render `scripts/engineRender.ts`, výchozí hlasitosti): volnoběh ≈ −32 dBFS RMS,
  plný plyn ≈ −22, smyk ≈ −20, dunění ≈ −26; rádio hraje kolem −19 LUFS. Doladění sluchem je na Ol1novi.

## Testy

Oba klienti: vektory `vectors/audio.json`; config z tuningu (shodná čísla pro `taxi_metro`,
`mini_tatu` a `kolo` v obou klientech); `engineOutput`; nastavení zařízení (čtení, poškozené,
ořez hlasitosti); syntéza: sweep otáček 2 s bez NaN, špička ≤ 1, ticho při `kind: none` bez smyku,
kvílení roste se `squeal`, pauza = ticho. W navíc `npx tsx scripts/engineRender.ts <složka>` udělá
WAV sweepu otáček každé třídy a smyku (poslech, ladění barvy).

## Hraniční případy

- Couvání: `gear = 1`, otáčky podle rychlosti couvání.
- Skok a let (`specs/hop.md`): kola nemají kontakt, ale modul o tom neví – motor hraje dál
  podle rychlosti a plynu, smyk je 0.
- Donut a otočka (`specs/drive.md` 3b, 3c): smyk zádi je velký, pneumatiky kvílí (na trávě duní).
- Náraz do zdi z vysoké rychlosti: řadí se dolů po jednom stupni (`shift_s`), pod `stop_mps`
  rovnou jednička.
- Hlasitost 0: syntéza běží (vypínač ji zastaví).
