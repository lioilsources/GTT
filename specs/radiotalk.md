# Rádio: mluvené slovo mezi skladbami

**version: 1** · P0 výběr vtipu (`vectors/radiotalk.json`) · P2 přehrávání, ztlumení hudby ·
dogfooding Ol1na 2026-12 · parita F-099 · navazuje na `specs/radio.md`

## Účel

Rádio (`specs/radio.md`) po každých `radio.talk.every_songs` skladbách vloží krátký vstup
moderátora: úvodní větu („A teď vtip…“) a jeden lidový vtip v jazyce města, ve kterém hráč jede
(Praha česky, New York anglicky, Tokio japonsky – dadžare, Moskva rusky – anekdoty, Istanbul turecky – fíkry o Nasreddinu Hodžovi, Rio portugalsky – příhody o Pedru Malasartesovi). Hudba se pod
řečí ztlumí. Vtipy se v jednom městě neopakují, dokud nezazní všechny.

## Obsah

- `content/radio/jokes.<lang>.yaml`: `lang`, `city`, `voice` (stroj a hlas pro nahrávání),
  `intros` a `jokes` (pole `{id, text}`). Jsou to texty obsahu jako dialogy NPC
  (`docs/metro.md`), ne texty UI, proto nejsou v `i18n/`; u cizích jazyků je ke každé položce
  komentář `# cs:` s českým překladem pro revizi.
- Jen lidové anonymní vtipy převyprávěné vlastními slovy; bez urážek skupin, politiky a sprostot.
- Řeč se namlouvá offline (`tools/radio/voice.py`, služby TTS na SPARKu) do
  `assets/radio/<lang>/<id>.mp3` (mono 24 kHz, 40 kbit/s, −16 LUFS, true peak −1,5 dBTP) a
  `assets/radio/talk.json` (`cities.<city> = {lang, intros: [cesty], jokes: [cesty]}`, pořadí =
  pořadí v YAML). Klienti dostanou soubory přes `metro sync` jako ostatní assety; za běhu se nic
  nesyntetizuje (R9). Licence hlasů v `assets/LICENSES.md`.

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
