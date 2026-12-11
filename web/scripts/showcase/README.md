# Ukázková videa (showcase)

Nástroj na ukázková videa z klienta W: průjezdy měst (TikTok 9 : 16 na město, YouTube 16 : 9 sestřih)
a „stroboskop“ miniher. Hra se nemění; nahrávač používá ladicí build (`?debug`, `window.metro`)
a ladicí prvky HUD skryje. Videa, snímky ani zvuk nepatří do gitu.

## Jak to funguje
- **Nahrávání po snímcích** (`web/scripts/showcase.ts`): headless Chromium s falešnými hodinami
  Playwrightu. Každý snímek videa posune hru přesně o 1/fps s (`clock.runFor`), pak se pořídí
  screenshot a pošle rovnou do ffmpeg (H.264). Video má herní čas, i když stroj nestíhá.
- **Pilot**: krátký skript ve stránce obalí `drive.update` a jede po silničním grafu (Dijkstra,
  jednosměrky když to jde) k cíli: památka, spot, bod nebo konec pojmenované silnice (most).
  Umí smyk v zatáčkách (ruční brzda + protivolant) a „koblihu“ (`donut`). Provoz a tramvaje nejsou
  pro auto pevné, stejně jako u autopilota benchmarku.
- **Záběr** = město, orientace (portrait 1080 × 1920, landscape 1920 × 1080, telefon s DPR 3),
  pohled kamery a časované akce (`camera`, `drive`, `donut`, `drift`, `radio`, `phone`, `hop`, …).
  Pohlednice z Pasu se po `postcardS` s odklepne (hra by ji držela 6 s). `tune` mění jen
  prezentační čísla záběru (např. výšku horizontu kokpitu), pravidla ne. Kokpit už žádné ladění
  nepotřebuje (`specs/camera.md` v3).
- Ke každému záběru vznikne `<id>.json`: rychlost a poloha auta po snímcích, snímky, kdy hra
  přidala smyk (podle nich se do zvuku kladou pneumatiky), a události (rádio, pohlednice).
- **Minihry**: `?mg=<id>` z Galerie, „opička“ kliká na živé ovládací prvky, ťuká na desku
  (deskové a karetní hry, dvojité ťuknutí kvůli potvrzení tahu) nebo švihá po plátně (hody, sport).
  Snímky s listem výsledku nebo pauzy (`.mg-sheet`, „Prohra“) zapíše do `sheets` v `<id>.json`
  a stroboskop z nich nikdy nevybere okno.
- **Střih** (`edit.py`, Python + ffmpeg + numpy + Pillow): vybere okna záběrů (smyky, pohlednice,
  rychlost), titulky a karty v barvách `design/tokens.json`, text `appTitle`, `introTitle`,
  `gallery`, `mg_<id>` z `i18n/cs.json`, jména měst z `content/cities/<id>/city.yaml`.
  Rádio: offline render stanice (`web/scripts/radioRender.ts`), úvod a vtip z `assets/radio/`
  se ztlumením hudby podle `radio.talk` a českými titulky (u cizích jazyků z komentářů `# cs:`
  v `content/radio/jokes.<city>.yaml`, cesty klipů z `assets/radio/talk.json`). Hongkong nemá
  namluvené vtipy, hraje jen rádio.
  Pneumatiky: syntetické kvílení vrstvené s efektem ze SPARKu, na snímcích se smykem.
  Hlasitost −14 LUFS (dvouprůchodový `loudnorm`). Záblesky ve stroboskopu jen bílé, nejvýš
  60 % na jeden snímek a nejvýš 2 za sekundu.

## Postup
```
run/bin/metro sync && cd web && npm ci && npm run build
npx vite preview --port 4600 &
W=<pracovní složka mimo repo>
python3 scripts/showcase/shots.py portrait  > $W/shots_p.json
python3 scripts/showcase/shots.py landscape > $W/shots_l.json
python3 scripts/showcase/shots.py minigames .. > $W/mg.json
npm run showcase -- --shots $W/shots_p.json --out $W/city --url http://localhost:4600/ --skip-existing
npm run showcase -- --shots $W/shots_l.json --out $W/city --url http://localhost:4600/ --skip-existing
npm run showcase -- --shots $W/mg.json --out $W/mg --url http://localhost:4600/
npx tsx scripts/radioRender.ts $W/radio 40
python3 scripts/showcase/edit.py --repo .. --work $W --out <výstup>
```
Hudba (`$W/music/<city>_N.wav`, `montage_N.wav`, `strobe_N.wav`, `squeal_*.wav`) se generuje na
SPARKu přes `sparkctl` (služby `audio-music`, `audio-sfx`, ACE-Step 1.5 a MOSS-SoundEffect);
skladby jsou instrumentální a vlastní, žádná cizí hudba.

Nahrání jednoho záběru trvá zhruba 3–5× jeho délky (Apple M2, Metal). Dlouhé dávky pouštěj přes
`nohup` s logem.
