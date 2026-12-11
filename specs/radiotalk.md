# Rádio: mluvené slovo mezi skladbami

**version: 2** · P0 výběr vtipu (`vectors/radiotalk.json`) · P2 přehrávání, ztlumení hudby ·
dogfooding Ol1na 2026-12 · parita F-099 (v1), F-189 (v2) · navazuje na `specs/radio.md`

**v2 (rozhodnutí Ol1na 2026-12-11):** vtipy po městech, ne po jazycích. Havana a Buenos Aires
mluví obě španělsky, ale mají vlastní sadu (kubánskou a argentinskou), Londýn má jinou anglickou
sadu než New York. Obsah `jokes.<city>.yaml`, klipy `assets/radio/<city>/`. Pravidla P0 se
nemění, vektory jen nesou `specVersion: 2`.

## Účel

Rádio (`specs/radio.md`) po každých `radio.talk.every_songs` skladbách vloží krátký vstup
moderátora: úvodní větu („A teď vtip…“) a jeden lidový vtip v jazyce města, ve kterém hráč jede
(Praha česky, New York anglicky, Tokio japonsky – dadžare, Moskva rusky – anekdoty, Istanbul turecky – fíkry o Nasreddinu Hodžovi, Rio portugalsky – příhody o Pedru Malasartesovi, Hongkong
mandarínsky – staré čínské anekdoty a bajky, zatím nenamluvené, viz níže; Havana kubánsky –
Pepito, Paříž francouzsky – Toto a slovní hříčky, Londýn britsky – „Doctor, doctor“ a vtipy
z crackerů, Berlín německy – Fritzchen a Berliner Schnauze, Řím italsky – Pierino a „colmi“,
Teherán persky – Mulla Nasreddin, nenamluvené, Jakarta indonésky – Kančil a Abu Nawas, Buenos
Aires argentinsky – Jaimito s voseem). Hudba se pod řečí ztlumí. Vtipy se v jednom městě
neopakují, dokud nezazní všechny.

## Obsah

- `content/radio/jokes.<city>.yaml` (jeden soubor = jedno město, `<city>` = id města):
  `lang`, `city`, `voice` (stroj a hlas pro nahrávání), volitelně `dir` a `voiced`, `intros`
  a `jokes` (pole `{id, text}`, položka smí mít `seed` pro přenamluvení). Jsou to texty obsahu
  jako dialogy NPC (`docs/metro.md`), ne texty UI, proto nejsou v `i18n/`; u cizích jazyků je ke
  každé položce komentář `# cs:` s českým překladem pro revizi. Dvě města téhož jazyka mají každé
  svou sadu i hlas.
- Jen lidové anonymní vtipy převyprávěné vlastními slovy; bez urážek skupin, politiky,
  náboženství, fotbalových klubů, sprostot a skutečných značek (R10).
- Řeč se namlouvá offline (`tools/radio/voice.py`, služby TTS na SPARKu) do
  `assets/radio/<city>/<id>.mp3` (mono 24 kHz, 40 kbit/s, −16 LUFS, true peak −1,5 dBTP) a
  `assets/radio/talk.json` (`cities.<city> = {lang, intros: [cesty], jokes: [cesty]}`, pořadí =
  pořadí v YAML). Klipy šesti měst namluvené ve v1 zůstávají ve složce jazyka
  (`assets/radio/<lang>/`, v YAML `dir: <lang>`); klienti berou cesty jen z `talk.json`.
  `voiced: false` = město zatím bez nahrávek, v `talk.json` chybí a hraje bez vstupů. Klienti
  dostanou soubory přes `metro sync` jako ostatní assety; za běhu se nic nesyntetizuje (R9).
  Licence hlasů v `assets/LICENSES.md`.

### Hongkong (M11, `plans/M11_HONGKONG.md` X12)

`content/radio/jokes.hongkong.yaml` (`lang: zh`): 3 úvody a 10 starých čínských anekdot a bajek (zajíc u pařezu,
značka na lodi, had s nohama, kopí a štít, …) vlastními slovy, mandarínsky, zjednodušené znaky
jen pro TTS (klienti text nezobrazují). Kantonsky na SPARKu neumí žádný model, proto mandarínština.
**Zatím bez nahrávek**, Hongkong v `talk.json` chybí a hraje bez vstupů (pravidlo výše).
Zkouška 7. 12. 2026, kontrola Whisperem large-v3-turbo (podobnost znaků přepisu se zdrojem):
- Chatterbox Multilingual `zh`: useknuté klipy 1–3 s místo 15 s, přepis nesouvisí s textem.
- XTTS v2 `zh-cn`: služba hlásí chybějící balíček `pypinyin`.
- Kokoro (espeak `cmn`, hlasy `zm_*`, `zf_*`, i vstup v pinyinu): srozumitelné jen místy,
  podobnost 0,44–0,90 (průměr ≈ 0,6), špatné tóny a slabiky („蛇“ zní jako „suo“).
**Rozhodnutí Ol1na 2026-12-09:** mandarínština (`zh`) přes XTTS v2 `zh-cn` s doplněným
`pypinyin` (závislost v AiStacku). Po namluvení `zh` do `tools/radio/voice.py`, licence do
`assets/LICENSES.md` a do testů klientů jako u Istanbulu.

### Osm měst M13–M20 (v2)

Každé město 3 úvody a 10 vtipů. Hlasy na SPARKu (namluveno 11. 12. 2026, kontrola Whisperem
large-v3-turbo):
- Havana `es`: Chatterbox Multilingual `es`. Buenos Aires `es`: Kokoro `em_alex` – jiný hlas než
  Havana; porteño přízvuk žádný model neumí, argentinskou příchuť nese voseo v textu.
- Paříž `fr`, Berlín `de`, Řím `it`: Chatterbox Multilingual. Londýn `en`: Kokoro `bm_george`
  (britská angličtina, `en-gb`), jiná sada i hlas než New York.
- Jakarta `id`: indonéštinu žádný model na SPARKu nemá; Chatterbox čte indonéský text
  malajským hlasem (`ms`, jazyky jsou si blízké), přijato podle přepisu Whisperem v `id`.
- Whisper large-v3-turbo (podobnost znaků přepisu se zdrojem): Londýn 1,00, Havana 0,99, Paříž 0,99,
  Berlín 0,99, Řím 0,99, Buenos Aires 0,98, Jakarta 0,95 (min. 0,92; „Kancil“ zní jako „kansil“).
  Přenamluveno: Paříž j03, j05 (seed 11; pointa j05 byla zkomolená), Berlín j03 (seed 23 a „legt …
  weg“ místo „räumt … weg“, které model komolil).
- Teherán `fa`: perštinu žádný model na SPARKu neumí (Kokoro, Piper jen `cs`, Chatterbox, XTTS
  v2), proto podle `plans/M18_TEHERAN.md` bez nahrávek (`voiced: false`); text je v perském
  písmu pro budoucí model.

## Stav (P0, modul `radiotalk`)

```
config: {jokes, intros, every}        // počty v talk.json města, every = radio.talk.every_songs
state:  {songs, order[], pos, last, play, rng}
```

- `songs` – skladeb od posledního vstupu; `order` – pořadí indexů vtipů aktuálního kola, `pos` –
  kolik z něj už zaznělo; `last` – index posledního vtipu (`-1` na začátku); `play` – `null` nebo
  `{intro, joke}` (indexy) vstupu, který má zaznít teď; `rng` – PRNG (`specs/prng.md`).
- `init(config, seed)`: `songs = 0`, `order = []`, `pos = 0`, `last = -1`, `play = null`,
  `rng = Prng(seed)`. `jokes ≥ 1`, `intros ≥ 1`, `every ≥ 1`, jinak chyba.

## Akce

`{by: "player", op: "song"}` – skončila skladba (`specs/radio.md`: začíná nový díl s
`sec mod len(form) = 0`; první takt po naladění se nepočítá):

1. `songs += 1`. Když `songs < every`: `play = null`, konec.
2. `songs = 0`. Když `pos ≥ len(order)` (nové kolo): `order = shuffle([0 … jokes−1])`; když
   `jokes > 1` a `order[0] = last`, prohoď `order[0]` a `order[jokes−1]`; `pos = 0`.
3. `joke = order[pos]`, `pos += 1`, `last = joke`, `intro = rng.nextInt(intros)`,
   `play = {intro, joke}`.

Nelegální: jiné `op`, `by ≠ "player"`. `legalActions`: `[song]`. `result` je vždy `null`.

## Ve hře (P2)

- Modul běží jen při zapnutém rádiu; nové `init` (náhodný seed) při startu rádia a při přepnutí
  města (jiný jazyk a sada). Město bez záznamu v `talk.json` nebo `radio.talk.enabled = false` =
  bez vstupů.
- Když `play ≠ null` a rádio hraje (`radioOutput` = `play`, ne `duck` ani `pause`): hudba se během
  `radio.talk.fade_s` ztiší na `radio.talk.duck` × hlasitost, zazní úvod, pauza
  `radio.talk.gap_s`, vtip, pak se hudba za `fade_s` vrátí. Řeč má hlasitost rádia ×
  `radio.talk.gain`. Hudba hraje dál (sekvencer neuvízne), jen tišeji.
- Pauza (`pause`) během vstupu řeč zastaví a zahodí; ztlumení (`duck`) ji ztiší jako hudbu.
  Přepnutí stanice vstup nepřeruší. Vypnutí rádia ho ukončí.
- W: soubory dekóduje `AudioContext.decodeAudioData` (načtení až při prvním vstupu, pak v paměti),
  řeč jde mimo worklet přes `GainNode`. F: `flutter_soloud` `loadAsset` a druhý hlas.
- Bez souboru (chyba sítě) vstup tiše odpadne, hudba se neztlumí.

## Hraniční případy

- `jokes = 1`: pořád týž vtip (prohození se neprovádí).
- `every = 1`: vstup po každé skladbě.
- Vstup se nespustí, dokud předchozí nedohrál (další `song` během řeči se jen započítá).
