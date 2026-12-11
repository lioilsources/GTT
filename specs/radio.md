# Rádio v autě: generativní elektronická hudba

**version: 1** · P0 sekvencer (`vectors/radio.json`) · P2 zvuk, přechody, UI · dogfooding Ol1na 2026-12 ·
parita F-098

## Účel

Za jízdy hraje rádio se stanicemi elektronické hudby (minimal, ambient, techno, trance, deep house,
drum & bass, synthwave). Žádné nahrávky ani streamy: hudbu skládá a syntetizuje klient sám, ze
seedu, donekonečna a bez sítě. Pravidla skladby (vzory bicích, basa, melodie, akordy, stavba
skladby) jsou čistá logika P0 se zlatými vektory, stejná v obou klientech; zvuk z nich je P2.
Čísla jsou v `content/tuning.yaml` → `radio`, texty v `i18n/` (`app_radio`, `radio*`,
`radioStation_<id>`, `radioGenre_<id>`), barvy `design/tokens.json` → `color.radio`. Rádio nic
neodesílá ani nestahuje (zásady soukromí se nemění).

Proč syntéza, ne smyčky: CC0 smyčky by přidaly megabajty do obou buildů, rychle by se opakovaly a
každý soubor potřebuje ověřenou licenci. Generátor má pár kilobajtů, nekonečnou variaci a stejnou
hudbu v obou klientech.

## Stanice

Pořadí stanic = pořadí klíčů v `radio.stations` (index v pravidlech). Každá stanice má id (klíč),
jméno `radioStation_<id>` a žánr `radioGenre_<id>`; jména jsou vymyšlená (R10). Pole stanice:

| Pole | P | Význam |
|---|---|---|
| `scale` | 0 | stupnice v půltónech od základního tónu (např. moll `[0,2,3,5,7,8,10]`) |
| `degrees` | 0 | stupně, ze kterých se losují akordy (první je vždy `degrees[0]`) |
| `keys` | 0 | posuny tóniny v půltónech, losuje se jeden na skladbu |
| `phrase` | 0 | taktů v jednom dílu skladby (≥ 1) |
| `form` | 0 | stavba skladby: maska vrstev pro každý díl; skladba = `len(form)` dílů |
| `fill` | 0 | kroky (0–15) přidané do tlesknutí v posledním taktu dílu (přechod) |
| `kick`, `clap`, `hat`, `stab` | 0 | 16 pravděpodobností v % pro krok (kopák, tlesknutí/virbl, činel, akordový úder) |
| `bass`, `lead` | 0 | 16 pravděpodobností v %, že na kroku zazní tón basy / melodie |
| `bass_moves`, `lead_tones` | 0 | stupně nad akordem, ze kterých se losuje tón basy / melodie |
| `pad_tones` | 0 | stupně nad akordem, které tvoří plochu (akord) |
| `bpm`, `swing`, `root` a další | 2 | tempo, swing v % kroku, MIDI základní tón; zvuk viz „Zvuk“ |

## Vrstvy

Bity masky `mask`: `1` kopák, `2` tlesknutí, `4` činel, `8` basa, `16` plocha, `32` melodie.

## Stav (P0, modul `radio`)

Takt má 16 kroků (šestnáctiny ve 4/4). Pravidla neznají čas; klient si vyžádá další takt, když
ho potřebuje zahrát.

```
config: {stations: [{scale, degrees, keys, phrase, form, fill, kick, clap, hat, stab, bass, lead,
                     bassMoves, leadTones, padTones}]}
state:  {station, bar, key, prog[4], kickPat, clapPat, hatPat, stabPat, bassPat[16], leadPat[16],
         mask, chord, kick, clap, hat, stab, bass[16], lead[16], pad[], rng}
```

- `station` – index naladěné stanice, `bar` – index příštího taktu ve skladbě, `key` – posun tóniny.
- Vzor dílu: `prog` – 4 stupně akordů, `*Pat` – 16bitové masky kroků (bit `i` = krok `i`),
  `bassPat`, `leadPat` – stupeň nad akordem nebo `-1` (pauza).
- Výstup posledního taktu: `mask`, `chord` (půltóny základu akordu), masky `kick`, `clap`, `hat`,
  `stab`, `bass`, `lead` (půltóny nad `root`, `-1` = pauza), `pad` (půltóny tónů akordu).
- `semi(d) = scale[d mod L] + 12 · floor(d / L)` pro `d ≥ 0`, `L = len(scale)`.
- `init(config, seed)`: `station = 0`, `bar = 0`, `key = 0`, `prog = [0,0,0,0]`, masky 0, vzory
  i výstup samé `-1`, `pad = []`, `rng = Prng(seed)` (`specs/prng.md`).

## Akce

Všechny `by: "player"`:

- `{op: "tune", station}` – naladí stanici: `station` = zadaný index, `key = keys[rng.nextInt(len(keys))]`,
  `bar = phrase · rng.nextInt(len(form))` (rádio „vysílá pořád“: naladění skočí do náhodného dílu
  skladby), výstup se vynuluje (masky 0, tóny `-1`, `pad = []`). Vzor dílu zůstává (přepíše ho
  příští `bar`). Index mimo `0 … počet−1` nebo neceločíselný = nelegální. Stejná stanice je legální.
- `{op: "bar"}` – vygeneruje takt `bar` naladěné stanice:
  1. `n = bar mod phrase`, `sec = floor(bar / phrase)`.
  2. Když `n = 0` (začátek dílu), v tomto pořadí:
     - když `sec mod len(form) = 0` (začátek skladby): `key = keys[rng.nextInt(len(keys))]`;
     - `prog[0] = degrees[0]`; pro `k = 1..3`: `prog[k] = degrees[rng.nextInt(len(degrees))]`;
     - `kickPat`, `clapPat`, `hatPat`, `stabPat`: pro krok `i = 0..15` bit `i`, když
       `rng.nextInt(100) < p[i]` (vždy jedno volání na krok, i pro 0 a 100);
     - `bassPat`, `leadPat`: pro krok `i = 0..15`: když `rng.nextInt(100) < p[i]`, pak
       `moves[rng.nextInt(len(moves))]` (`bass_moves`, resp. `lead_tones`), jinak `-1`.
  3. `c = prog[floor(n · 4 / phrase)]`, `s(d) = key + semi(c + d)`.
  4. `mask = form[sec mod len(form)]`, `chord = s(0)`, `kick = kickPat`, `hat = hatPat`,
     `stab = stabPat`, `clap = clapPat | (bity fill, když n = phrase − 1, jinak 0)`,
     `bass[i] = bassPat[i] < 0 ? -1 : s(bassPat[i])`, totéž `lead`, `pad = [s(t) pro t v padTones]`.
  5. `bar += 1`.

Nelegální: neznámé `op`, `by ≠ "player"`. `legalActions(state)`: `bar`, pak `tune` pro každou
stanici v pořadí. `result` je vždy `null`, `aiAction` neexistuje. Konfigurace musí mít aspoň jednu
stanici, pole o 16 prvcích, neprázdné `scale`, `degrees`, `keys`, `form`, `bassMoves`, `leadTones`,
`padTones`, nezáporné stupně a `fill` v 0–15; jinak `init` selže.

## Zvuk (P2)

Klient hraje takt po kroku: délka kroku `60 / bpm / 4` s, liché kroky později o `swing` % kroku
(sudé o tolik dřív). Vrstva hraje, jen když má v `mask` bit. Hlasy:

- **Kopák**: sinus s klesající výškou (~160 → 48 Hz), útlum `kick_decay`, krátké cvaknutí šumu;
  předchozí úder dozní za 1 ms (bez lupnutí).
- **Tlesknutí**: šum přes pásmovou propust se třemi krátkými údery; `snare: true` = virbl (šum přes
  horní propust + tón ~185 Hz).
- **Činel**: šum přes horní propust; na krocích `i mod 4 = 2` otevřený (`hat_open` s), jinak krátký
  a tišší. Lehká náhodná síla úderu (jen zvuk, ne pravidla).
- **Basa**: oscilátor `bass_wave` (0 sinus, 1 trojúhelník, 2 pila, 3 obdélník) + sub-sinus o oktávu
  níž, dolní propust `bass_cutoff` s obálkou `bass_env`, tón drží `bass_len` kroků.
- **Plocha**: dvě rozladěné pily na tón (levá a pravá), dolní propust `pad_cutoff` s pomalým LFO.
  `pad_len = 0`: akord drží a mění se s akordem taktu (náběh `pad_attack` s); `pad_len > 0`:
  krátké akordové údery na krocích `stab` (délka `pad_len` kroků). Oktáva `pad_octave` nad `root`.
- **Melodie**: oscilátor `lead_wave`, oktáva `lead_octave` nad `root`, propust `lead_cutoff`,
  tón drží `lead_len` kroků.
- **Efekty**: ping-pong delay na 3 kroky (melodie a údery plochy, podíl `delay_mix`), stereo
  dozvuk typu Freeverb (`radio.reverb_size`, `reverb_damp`, podíl `reverb_mix`), sidechain:
  kopák stáhne basu a plochu o `pump` a za ~90 ms je vrátí.
- **Master**: odstranění DC, `master_db`, `gain_db` stanice, hlasitost, look-ahead limiter 3 ms
  pod stropem `ceiling_db` a měkké omezení nad 90 % stropu – nikdy nepřekročí strop.

Tóny v MIDI: basa `root + bass[i]`, plocha `root + 12·pad_octave + pad[j]`,
melodie `root + 12·lead_octave + lead[i]`.

### Hlasitost

`gain_db` každé stanice je změřený offline (render 180 s, EBU R128) tak, aby všechny stanice měly
integrovanou hlasitost −16 LUFS (± 1 LU) a skutečnou špičku nejvýš −1 dBTP (strop limiteru
`ceiling_db` −2 dB nechává rezervu na špičky mezi vzorky). Změna zvuku stanice =
nové měření (`web/scripts/radioRender.ts`, viz „Testy“).

## Ve hře (P2)

- **Mluvené slovo:** mezi skladbami vtip v jazyce města, `specs/radiotalk.md` (vlastní modul a vektory).

- **Zapnutí:** rádio je po instalaci vypnuté. Zapne ho aplikace Rádio nebo tlačítko v HUD. W smí
  spustit zvuk až po gestu uživatele (autoplay policy): `AudioContext` vzniká nebo se obnovuje
  v obsluze klepnutí; je-li rádio z minula zapnuté, rozehraje se při prvním klepnutí nebo klávese.
- **Přepnutí stanice:** nová stanice se prolne se starou za `radio.fade_s` s (stejný výkon, sinus
  a kosinus); naladění nové = akce `tune` s pokračujícím PRNG. Během prolínání hrají obě.
- **Seed:** každé spuštění rádia nový náhodný seed (hudba se neopakuje, neukládá se).
- **Kdy hraje** (čistá funkce `radioOutput(overlays, phoneApp) → play | duck | pause`,
  overlaye z `specs/pause.md`):
  - `pause` (hudba se ztiší za `pause_fade_s` a sekvencer stojí na místě): telefon (kromě otevřené
    aplikace Rádio), garáž, Pas, O mapách, minihra a výsledek, Galerie, ladicí panel, benchmark,
    úvodní karta; dále skrytá karta / aplikace na pozadí.
  - `duck` (hraje dál na `radio.duck` × hlasitost): Foťák, pohlednice, dialog s NPC, karta příjezdu,
    nabídka budky, karta obchodu a baru, karta metra / taxi.
  - `play` jinak (jízda, krátká upozornění). `pause` má přednost před `duck`.
  - Telefon s aplikací Rádio hraje, aby šlo stanice zkoušet; hra přitom stojí jako jindy.
- **Nastavení zařízení** (ne uložení hry): `{on, station, volume}`; W `localStorage`
  `metropole:radio`, F `radio.json` v dokumentech. Station se ukládá jako id; neznámé id = první
  stanice. Výchozí `on = false`, `volume = radio.volume`. Nečitelné nastavení = výchozí.

## UI (P2)

- **Aplikace Rádio** v telefonu (mřížka před Nastavením, `specs/phone.md` v5): seznam stanic
  (jméno, žánr, tempo; hrající zvýrazněná `color.radio.accent`), ťuk na stanici ji naladí a zapne,
  tlačítko `radioPlay` / `radioStop`, posuvník hlasitosti `radioVolume` (0–100 %) a věta
  `radioPrivacy`.
- **HUD:** malé kulaté tlačítko s notou vedle ostatních tlačítek. Ťuk: vypnuté → zapne poslední
  stanici; hrající → další stanice; po poslední → vypnout. Toast `radioToast` (jméno · žánr) nebo
  `radioOff` na `radio.toast_s` s. Hrající rádio = ikona v `color.radio.accent`, vypnuté
  `color.radio.off`. Tlačítko pauzu nespouští.
- **Ovladač** (`specs/gamepad.md` v2): X zapne poslední stanici / vypne rádio; kříž → další a kříž ←
  předchozí stanice bez polohy „vypnuto“ (vypnuté → poslední stanice, za poslední první, před
  první poslední). Toasty stejné.
  Jen UI (P2): pravidla P0 a vektory se nemění (stanici ladí dosavadní `tune`), proto bez nové verze.

## Klienti

- **W:** syntéza v `AudioWorklet` (mimo hlavní vlákno), pravidla běží ve workletu; hlavní vlákno
  posílá jen zprávy (`tune`, `volume`, `run`). Bez podpory workletu rádio nehraje (tlačítko a
  aplikace řeknou `radioUnsupported`).
- **F:** generátor v čistém Dartu (`packages/radio_core`, sdílí vektory; 16bitový render je s W
  shodný bit po bitu), syntéza v izolátu (bloky PCM float32 stereo po 1024 vzorcích předané přes
  `TransferableTypedData`), výstup `flutter_soloud` 4.x (buffer stream *released*, hlavní izolát
  drží předstih `radio.buffer_s` s podle odehraného času). Pauza = ztišení hlasu za
  `pause_fade_s` a pozastavení (nic se neodebírá, izolát nepočítá, sekvencer stojí), ztlumení =
  hlasitost hlasu hned. Audio session `audio_session`: iOS kategorie *ambient* + *mixWithOthers*
  (mix s jinou hudbou, ztlumí ji přepínač ticha), Android usage *media*, obsah *music*, bez
  žádosti o focus (jiná hudba hraje dál); přerušení (hovor) = `pause`, ztlumení systémem = `duck`,
  odpojení sluchátek = `pause`. flutter_soloud 5.x nejde: build hooks s `code_assets ^2` se
  nesnesou s `forge2d <0.15.2` v `drive_core`.
- **Výkon:** syntéza ≤ 2 % jednoho jádra Macu (render offline ≥ 50× rychleji než reálný čas);
  hlavní vlákno W nesmí přijít o snímky (120 Hz drží jako bez rádia).

## Ladění

- F: `--dart-define=RADIO=<id stanice>` hraje zvolenou stanici od startu (neukládá se).
- W: `npx tsx scripts/radioRender.ts <složka> [s]` – WAV všech stanic a hlasitost.

## Testy

Oba klienti: vektory `vectors/radio.json`; `radioOutput` pro každý overlay; nastavení zařízení
(čtení, poškozené, neznámé id); syntéza 10 s každé stanice bez NaN, špička ≤ strop; pauza = ticho
a sekvencer stojí; prolínání. W `npx tsx scripts/radioRender.ts` udělá WAV všech stanic a změří
hlasitost (ffmpeg `ebur128`).

## Hraniční případy

- `phrase < 4`: akordy se střídají po taktech, některé z `prog` se nezahrají.
- `tune` během prolínání: nejstarší doznívající stanice zmizí hned, hrají nejvýš dvě.
- Pauza během prolínání: obě stojí a po návratu dohrají prolínání.
- Hlasitost 0: rádio hraje dál potichu (HUD i aplikace ho ukazují jako zapnuté).
- Přepnutí města: rádio hraje dál beze změny.
