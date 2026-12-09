# Diagnostika chyb v release buildu

**version: 2** · P2 (ladicí nástroj, klient F) · iOS „jízda stojí po 1 s“ 2026-12-05 · v2 iPad 6. gen.
„10 fps i na Q0“ 2026-12-05 · čísla `content/tuning.yaml` (`diag`)

## Účel

Release build z TestFlightu nemá konzoli. Když hra spadne do výjimky, Ol1n musí chybu i se
stack trace jednoduše zkopírovat z appky, bez Xcode a bez kabelu. Nic se nikam neposílá.

## Co se zachytává

| Zdroj | Kde |
|---|---|
| `flutter` | `FlutterError.onError` (build, layout, paint, callbacky frameworku) |
| `platform` | `PlatformDispatcher.instance.onError` (nezachycené asynchronní chyby) |
| `update` | výjimka z kroku herní smyčky (`update`) |
| `render` | výjimka z kreslení herní smyčky (`render`) |

Původní handlery běží dál (výpis do logu zařízení).

## Herní smyčka

- Výjimka z `update` ani `render` nesmí uniknout ze smyčky. Ticker Flutteru po výjimce
  v callbacku už další snímek nenaplánuje a jízda by stála natrvalo, i když zbytek appky
  (HUD, telefon, rádio) žije dál. Smyčka chybu zapíše a pokračuje dalším snímkem.
- Po výjimce v `render` se plátno vrátí na počet uložení (`save`) z doby před kreslením.
- Dokud poslední snímek `update` nebo `render` skončil výjimkou, nad hrou je nenápadný banner
  (`loopErrorBanner`). Zmizí po prvním snímku bez chyby.

## Uložení

- Poslední chyba: zdroj, čas (ISO 8601), zpráva, stack trace. Soubor `last_error.txt`
  v adresáři app support, formát:

  ```
  [<zdroj>] <čas>
  <zpráva>

  <stack trace>
  ```

- Stejná chyba opakovaná každý snímek (stejný zdroj, zpráva a začátek stacku) se zapíše jednou.
- Po startu appky se načte chyba z minulého běhu, dokud nepřijde nová.

## Ladicí panel

Sekce „Poslední chyba“ (`lastError`): první řádek zprávy, zdroj a čas, prvních pár řádků
stacku; tlačítko Kopírovat (`lastErrorCopy`) dá do schránky celý text souboru, Smazat
(`lastErrorClear`) chybu zapomene i se souborem. Bez chyby text `lastErrorNone`.

Pod tím `pausedBy` se seznamem překryvů (`specs/pause.md`), které držely pauzu hry ve chvíli
otevření panelu (bez panelu samotného); prázdný seznam se nezobrazuje. Odhalí „jízda stojí“
kvůli překryvu, který se nezavřel.

## Rozpis snímku (v2)

Release build nejde profilovat přes Xcode, proto appka měří čas hlavního isolate sama
(`Stopwatch`, mikrosekundy) po částech herní smyčky. Měří se vždy, i bez otevřeného panelu;
měření samo nesmí alokovat (pole podle částí).

| část | co měří |
|---|---|
| `input` | ovládání, klávesnice, háček vstupu |
| `box2d` | `world.step` fyziky Box2D (všechny kroky snímku) |
| `traffic` | provoz před krokem a po kroku (`preStep`, `postStep`) |
| `trams` | tramvaje před krokem a po kroku |
| `drive` | zbytek kroku jízdy (vrstvy, svah, zdi, stromy, voda, vyproštění, smyky) |
| `police` | policie, nápovědy, testovací jízda |
| `hooks` | háčky modulů po kroku (`afterUpdate`: telefon, minihry, počasí, …) bez Spolu |
| `coop` | Spolu (klient, moduly, duchové) |
| `camera` | kamera a reliéf |
| `stream` | streamování chunků (plánování; dekódování běží asynchronně) |
| `peds` | chodci |
| `hud` | stav HUD a pasu (10× za s) |
| `world2d` | kreslení shora (`WorldRenderer.render` s dynamickou vrstvou) |
| `world3d` | kreslení 3D pohledů (stavba sítí a nahrání) |
| `overlays` | popisky, ovládání, bubliny chodců, háčky přes obraz |

Ke každé části klouzavý průměr (EMA s `diag.perf_ema`) a maximum za posledních
`diag.perf_window_s` sekund. Dále:

- **snímek**: skutečný interval mezi snímky (`dt` před ořezem `drive.max_frame_dt_s`), průměr
  a maximum; FPS overlay ukazuje tento čas, ne oříznutý.
- **kroky fyziky**: počet pevných kroků za snímek (průměr, max) a použité `substeps`.
- **těla Box2D**: hráč, statická těla chunků, zóny, provoz, tramvaje, zaparkovaná auta.
- **UI a raster**: `FrameTiming` Flutteru (build/layout/paint hlavního vlákna, raster vlákno).
- **rádio**: podíl jednoho jádra, který bere syntéza v isolate rádia (čas syntézy / délka zvuku).

FPS overlay pod FPS přidá řádek s `diag.perf_top` nejdražšími částmi (průměr v ms) a řádek
`kroky · těla`. Ladicí panel má sekci „Výkon“ (`perfSection`) se všemi řádky tabulky
(průměr / max ms), seřazenými podle průměru, a tlačítkem Kopírovat (`perfCopy`), které dá rozpis
do schránky jako text.

Benchmark bez obrazovky: `app/test/bench/frame_cost_bench.dart` (spustí se ručně, viz soubor).

## Přepínače výkonu (v2)

Pro půlení příčiny přímo na zařízení má sekce „Výkon“ přepínače, které vypnou celý systém:

| klíč | vypnuto znamená |
|---|---|
| `radio` | rádio se zastaví i s isolate syntézy (ne jen ztlumí) |
| `coop` | Spolu se odpojí a nekreslí (jako vypnutí v Nastavení, ale bez uložení volby Spolu) |
| `traffic` | auta provozu zmizí a nevznikají (semafory zůstanou) |
| `peds` | chodci zmizí a nevznikají |
| `trams` | tramvaje zmizí a nevznikají (koleje zůstanou) |
| `trees` | stromy se nekreslí (shora ani ve 3D); kmeny dál brzdí auto |
| `audio` | zvuk motoru a pneumatik stojí i se syntézou (`specs/audio.md` „Výkon“) |

- Panel pauzuje hru (`specs/pause.md`), proto jde ovládat i při nízkém FPS.
- Stav se uloží do `perf_switches.json` (app support, `{"off": ["traffic", …]}`) a platí od dalšího
  startu, dokud ho hráč nezmění. Ladicí build to samé umí parametrem
  `--dart-define=PERF_OFF=radio,traffic` (sjednocení s uloženým stavem, neukládá se).
- Vypnutý systém neovlivní pravidla ani uložení hry; minihry, které provoz potřebují, běží bez něj.

## Hraniční případy

- Bez adresáře app support (testy) zůstane chyba jen v paměti.
- Klient W má jen v2 (rozpis snímku a přepínače, „Klient W“ níže); poslední chybu ne (konzole
  prohlížeče stačí).
- Části, které ve snímku neběžely (pauza, 2D v 3D pohledu), mají 0 a jejich průměr klesá.

## Klient W (v2)
- Čas se měří `performance.now()` (ms) po stejných částech; `box2d` je `world.step` planck.js,
  kreslení světa Babylonem (`view.render`) je `world3d` ve 3D pohledu a `world2d` shora, `overlays`
  je 2D vrstva popisků a ovládání.
- Řádek „UI a raster“ W nemá (prohlížeč `FrameTiming` nedává).
- Těla: počet těl světa planck.js.
- Rádio: syntéza v AudioWorkletu měří svůj čas sama a hlásí podíl jednou za sekundu zvuku.
- Sekce „Výkon“ je v panelu „Ladění“ (`?debug`); otevřený panel pauzuje hru.
- Přepínače: `localStorage` klíč `metropole:perf_off` (`{"off": [...]}`); parametr adresy
  `?perf_off=radio,traffic` je obdoba `PERF_OFF` (sjednocení, neukládá se). Rádio vypnuté přepínačem
  zavře svůj `AudioContext` i s worklet; Spolu se odpojí bez změny volby Spolu v Nastavení.

## Změny verzí
- v1: poslední chyba, banner smyčky, `pausedBy`.
- v2: rozpis snímku (části, kroky fyziky, těla, rádio), sekce „Výkon“, přepínače výkonu.
