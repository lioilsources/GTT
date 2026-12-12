# M12 – Ovladač (pod-plán)

Zadání: `Prompts/08-METROPOLE_GAMEPAD_PLAN.md` (pokyn Ol1na 2026-12-09: Backbone k iPhonu, s ovladačem
na šířku). Spec `specs/gamepad.md` v1, parita **F-160…F-166**, vektory `vectors/gamepad.json`.
Fáze J0–J7 podle kap. 9 plánu; po J3 **brána K1** (Ol1n zkouší s Backbone), po J5 brána K2.
Kap. 12 (K1–K10) zatím nerozhodnutá, platí defaulty.

## Stav fází

| Fáze | Stav | PR |
|---|---|---|
| J0 ověření | hotovo (nálezy níže) | #605 |
| J1 sdílená vrstva | hotovo: spec, tuning `gamepad`, i18n `gamepad*`, tokeny `color.gamepad`, vektory, parita, postup | #605 |
| J2 W jízda ovladačem | hotovo, čeká na K1 | #606 |
| J3 F jízda a na šířku | hotovo, čeká na K1 | #607 |
| J4 překryvy (= plán 09 G3) | hotovo, čeká na Ol1na | #620, #622 |
| J5–J7 | nezačaté | – |
| G1 HUD a kokpit | hotovo, čeká na Ol1na | #612, #621, #623 |
| G2 mapování v2 | hotovo, čeká na Ol1na | #616, #618, #619 |
| G4 tank | hotovo, čeká na Ol1na | #613, #614, #617, #624 |

## J0 – nálezy (ověřeno ve zdrojích a dokumentaci, bez zařízení)

### Balíček `gamepads` (F, O6)

Zdroje `gamepads` 0.1.15, `gamepads_darwin` 0.1.4 (iOS i macOS, ne samostatný `gamepads_ios`),
`gamepads_platform_interface` 0.1.4, `gamepads_android` 0.1.12 z pub.dev:

- **Připojení a odpojení:** nativní strana poslouchá `GCControllerDidConnect` / `DidDisconnect` a
  posílá `onGamepadConnectionEvent` (Dart `Gamepads.connectionEvents`). Ovladače připojené už před
  registrací pluginu se přidají v konstruktoru, ale **událost připojení nepošlou** (posluchač ještě
  není nastavený) → při startu a po návratu z pozadí volat `Gamepads.list()`.
- **Události:** `valueChangedHandler` rozšířeného profilu (`GCExtendedGamepad`) → jedna zpráva
  kanálu na změněný prvek, typ `analog` podle `element.isAnalog`, jinak `button`. Klíč je jméno SF
  Symbolu prvku (`a.circle`, `l1.rectangle.roundedbottom`, `lt.rectangle.roundedtop`,
  `l.joystick.press.down`, …), páčky a kříž `"<symbol> - xAxis"` / `"- yAxis"`; Menu, Options, Home
  mají pevné klíče `buttonMenu`, `buttonOptions`, `buttonHome`. Bez dotazování, jen události; stav
  si drží adaptér. Hodnoty os −1 … 1, nahoru kladně; spouště 0 … 1 plynule (L2/R2 jsou analogové
  `GCControllerButtonInput`).
- **L3, R3** chodí (symbol `l.joystick.press.down` / `r.joystick.press.down`, mapování balíčku je
  zná jako `leftStick` / `rightStick`). **Menu, Options** chodí pod pevnými klíči.
- **Časová značka** je `Int(lastEventTimestamp)` v sekundách (nepoužitelná) → adaptér bere vlastní
  hodiny; zpoždění = jeden skok kanálu na hlavním vlákně, stav se čte ve snímku hry.
- **Normalizace balíčku** (`Gamepads.normalizedEvents`, `AppleMapping`) hledá podle podřetězců, ale
  analogová tlačítka (`isAnalog` = true, u některých ovladačů i A/B/X/Y) posílá jen do os, kde je
  nenajde, a zahodí je. Proto **F používá surové `Gamepads.events` a vlastní převod** podle
  podřetězců (stejné vzory jako `AppleMapping` + pevné klíče), který bere `analog` i `button` u
  tlačítek stejně. Ladicí řádek ukazuje surové klíče, takže neznámé jméno Backbone jde doplnit bez
  dalšího buildu ovladače.
- **Android:** `MainActivity` musí implementovat `GamepadsCompatibleActivity` (přeposlat
  `dispatchKeyEvent` / `dispatchGenericMotionEvent`); pak plugin herní klávesy spotřebuje a Flutter
  klávesnice je nevidí. Fáze J7 (K10).
- **Rozhodnutí O6:** balíček `gamepads` stačí na vše z kap. 6.1. Doplněk: ~20 řádků Swiftu v
  `AppDelegate` (vedle kanálu ikony), viz systémová gesta. Vlastní platform channel nad
  `GCController` není potřeba.

### Systémová gesta (iOS)

- `GCControllerElement.preferredSystemGestureState` (iOS 14+): systém si smí vzít prvky svázané se
  systémovým gestem (Home, Share/Capture, u některých ovladačů dlouhý stisk Options); výchozí stav
  gesto zpracuje a aplikace vstup nedostane. Systém volbu nemusí respektovat.
- WebKit (`GameControllerGamepad.mm`) nastavuje Home, Options a Menu na `disabled`, takže Safari je
  stránce předá. `gamepads_darwin` stav nemění.
- **F:** `AppDelegate` při připojení ovladače nastaví `buttonMenu` a `buttonOptions` na
  `.alwaysReceive` (systém může gesto provést, aplikace vstup dostane vždy). Home / Backbone a
  Capture se nemění (patří systému a aplikaci Backbone, R10 a plán kap. 2).
- **Na zařízení ověřit:** že Menu a Options s Backbone do aplikace dojdou (ladicí řádek). Když ne,
  Options → HUD přesunout na dlouhý stisk R3 a zapsat sem (kap. 6.1 plánu).

### Orientace za běhu (F)

- Flutter engine na iOS 16+ při `SystemChrome.setPreferredOrientations` volá
  `setNeedsUpdateOfSupportedInterfaceOrientations` a, když aktuální orientace v nové masce není,
  `requestGeometryUpdate` scény → rozhraní se otočí bez fyzického otočení telefonu (telefon v
  Backbone už leží na šířku). **Na zařízení ověřit** (K1).
- `Info.plist`: iPhone povoluje portrait + obě landscape; iPad všechny čtyři a **nemá
  `UIRequiresFullScreen`** → iPad podporuje multitasking a systém mu zámek orientace z aplikace
  ignoruje: iPad se dnes otáčí volně i přes `portraitUp` v `main.dart`. K9 (iPad beze změny) tím
  platí samo; `orientations()` pro tablet nic nemění.
- Stavový řádek a indikátor domovské obrazovky: `SystemChrome.setEnabledSystemUIMode(
  SystemUiMode.immersiveSticky)` skryje stavový řádek a engine nastaví `prefersHomeIndicatorAutoHidden`
  (indikátor se schová po chvíli bez dotyku); návrat `SystemUiMode.edgeToEdge`.
- Start s připojeným ovladačem: `Gamepads.list()` před `runApp` (plugin je zaregistrovaný v
  `didInitializeImplicitFlutterEngine`) a podle výsledku nastavit orientaci před prvním snímkem.

### Dvojí vstup z kříže (F)

- `KeyEvent.deviceType` plní Flutter **jen na Androidu** (z `RawKeyEventDataAndroid.eventSource`)
  a jen při přesné shodě zdroje (`0x401` gamepad, `0x201` dpad, `0x01000010` joystick); složený
  zdroj (např. `0x501`) vyjde jako `keyboard`. Na iOS a jinde je vždy `keyboard`.
- iOS: embedder předává do `HardwareKeyboard` jen `UIPress` s `UIKey` (klávesnice); stisky ovladače
  `UIKey` nemají, takže kříž Backbone do klávesnice nechodí. **Na zařízení ověřit** ladicím řádkem
  (ukazuje i poslední klávesu).
- Android (J7): s `GamepadsCompatibleActivity` plugin herní klávesy spotřebuje sám. F přesto
  ignoruje klávesy s `deviceType ≠ keyboard`.

### Safari a Gamepad API (W)

- WebKit mapuje rozšířený profil na `mapping = "standard"`: A, B, X, Y = 0 … 3, L1 / R1 = 4 / 5,
  L2 / R2 = 6 / 7 (analogová `value`), **Options = 8, Menu = 9**, L3 / R3 = 10 / 11, kříž 12 … 15,
  Home 16. Osy 0 … 3, Y obráceně (nahoru záporně).
- Ovladač připojený už před načtením stránky je pro stránku **neviditelný, dokud hráč nezmáčkne
  tlačítko nebo nepohne páčkou** (ochrana proti fingerprintingu); teprve pak `gamepadconnected`.
- `navigator.getGamepads()` vrací snímek stavu → číst jednou za snímek herní smyčky.
- Stisk tlačítka ovladače není gesto uživatele (autoplay): `AudioContext` se odemkne až dotykem
  nebo klávesou → toast `gamepadAudioHint`.
- Vyžaduje zabezpečený kontext (Pages je HTTPS). Safari zámek orientace neumí → toast
  `gamepadRotateHint`, když je ovladač aktivní a okno na výšku.

### Hra (oba klienti)

- **Kontextová tlačítka:** každá vrstva má vlastní tlačítko a vlastní podmínku (W `booth-answer`,
  `photo-open`, obchod / bar, Hrát, akce auta Přesednout / Garáž, `travel-metro`, Na silnici z
  `flowHud`; F `booths_layer`, `photo_layer`, `shops`, `hud.dart`, `fast_travel_layer`, …). Řetěz
  Zvednout > Foťák > Bar / Koupit > Hrát > Přesednout ukazuje podle specs/photo.md a shops.md jedno
  tlačítko, Metro / Trajekt a Na silnici jsou nezávislé → naráz nejvýš ~3. X = první viditelné v
  pořadí z `specs/gamepad.md`, Y = druhé, jinak Mapa.
- **Umístění modulu:** F `packages/drive_core/lib/src/gamepad.dart` (vedle `engine_audio.dart`),
  W `web/src/gamepad/rules.ts` (vedle `web/src/audio/rules.ts`), oba v registru vektorů.
- **Pohled a streamování:** okno `streaming` (3 vpřed, 1 vzad, 1 do stran, `keep` 3, chunk 256 m).
  Pohled dozadu za jízdy kreslí projeté, ještě držené chunky; okraj hrozí jen těsně po startu nebo
  teleportu a kryje ho prstenec `lod/` a mlha. Posun výřezu shora ≤ 0,35 · 221 m ≈ 77 m nepřekročí
  boční chunk. Okno se nemění (`specs/camera.md` v4); klienti ověří snímkem.
- **Popisky a šipky** se promítají přes kameru (F `CameraRig.toScreen` v `metropole_game.dart`,
  `nature_labels.dart`, `scene3d.dart`), natočení přeberou samy.
- **`Info.plist` klíče:** `GCSupportsControllerUserInteraction = YES` spolu s profilem
  `GCSupportedGameControllers` → `ExtendedGamepad` dává odznak podpory ovladače v App Store a
  uživatel si může mapování upravit v Nastavení systému (pak chodí přemapované prvky). Doplní se
  ve fázi J7 spolu s popisem v obchodě.

## Na zařízení zbývá ověřit (brána K1, `plans/verify.yaml` M12-J2, M12-J3)

1. Jména prvků Backbone v ladicím řádku F (surové klíče) a že A/B/X/Y, L1/R1, L2/R2 plynule, L3/R3,
   kříž, Menu, Options do aplikace dojdou; ve W totéž v Safari (indexy 0 … 15).
2. Otočení na šířku za běhu bez fyzického otočení, start s ovladačem bez probliknutí, odpojení →
   pauza a na výšku.
3. Kříž neřídí auto (žádné klávesy z ovladače v ladicím řádku).
4. Mapování a citlivost (K1): mrtvá zóna, křivka řízení, rychlost pohledu, hystereze R2.
5. Rozpočet snímku na šířku (p99 ≤ 8,3 ms) na iPhonu a iPadu 6.

## Po J2 a J3 (známá omezení do J4)

- V překryvu funguje jen Menu (zavře telefon) a ve F B v telefonu (zpět); karty budky, obchodu a další
  se ovladačem zatím nezavřou – fáze J4.
- F: popisek s písmenem mají kulatá tlačítka a Skok, kontextová tlačítka (X/Y) zatím ne; W je
  ukazuje zmenšená s písmenem.
- F: klíče ovladače na Androidu se nemapují (J7). Rozhodnutí telefon / tablet: kratší strana < 600
  logických px, jen iOS a Android.
- W: zámek zvuku se pozná z `navigator.userActivation`; toast otočení se ukáže na každém okně na
  výšku s aktivním ovladačem (i mimo telefon).

## Plán 09 (dogfooding 2026-12-09) – fáze G1–G3

### G1 – příčiny

- **D1 (F, spodní sada ikon na šířku):** tlačítka HUD zůstávají v bezpečné oblasti (změřeno s výřezem
  i indikátorem domovské obrazovky). Ořezávala se **domovská obrazovka telefonu**: `_Home` kreslil vždy
  4 sloupce po 80 px, list telefonu má na šířku jen ~240–255 px výšky, takže třetí řada ikon a „Na
  silnici“ vyjely pod list (852 × 393: y 318–458 při viditelném okraji ~364). Test z plánu 08 padding
  nastavoval, ale hlídal jen výjimky přetečení; `Wrap` v `ClipRRect` tiše ořízne. Oprava
  `phoneHomeLayout()` (na šířku 6–7 sloupců ve 2 řadách), test `app/test/hud_safe_area_test.dart`
  (iPhone na šířku, výřez vlevo i vpravo, spodní okraj 21 px, všechny vrstvy HUD). W je v pořádku
  (jedna řada tlačítek nahoře, `env(safe-area-inset-*)`). Snímek ze zařízení chybí (verify M12-G1).
- **D4 W (auta v kokpitu nejsou vidět):** W kreslil auta provozu, policii, tramvaje i zaparkovaná auta
  jako ploché obdélníky 0,3 m nad vozovkou; oko kokpitu je 1,2 m nad vozovkou, takže je vidělo skoro z
  boku (auto 6 m před hráčem = značka na silnici, dál pod 1 px). Oprava `web/src/render/cockpitBodies.ts`:
  v kokpitu každé kolizní těleso do `near_world_m` jako kvádr (#612). Zápis póz odstrčených
  zaparkovaných aut po každém kroku fyziky přijde s G3 (#620). F: #621.
- **D4 F:** výběr a promítání kokpitu nic neztrácí (ověřeno proti maskám Box2D, `near_m` neořezává).
  Opraveno zpoždění pózy odstrčeného zaparkovaného auta (až 1 m, zápis jen v HUD tiku → `syncPoses()` po
  kroku fyziky). Zbytek je **geometrie**: oko je 0,4 m před středem auta 11,25 m dlouhého (`car_scale`
  2,5), boky a záď jsou mimo zorné pole; ~25 % nárazů na autopilotu bylo mimo záběr (z boku a zezadu,
  hlavně autobusy na křižovatkách). Posun oka k nárazníku nepomohl. **Rozhodnutí pro Ol1na:** širší
  `fov_landscape_deg`, nebo výška oka a FOV podle `car_scale` (camera spec, obě klienti).

### G3 – známá omezení

- F: listy Spolu nejsou v registru překryvů (`specs/pause.md`), Foťák nemá rámování ovladačem (J5), Pas
  a Galerie nemají přepínání záložek L1/R1.
- W na šířku: štítek ulice zasahuje pod pravá horní tlačítka.

### Dogfooding 0.4.0 (2026-12-12)

- Ol1n: ovladač je v pořádku. Kamera za autem na šířku potřebovala držet pravou páčku nahoře → camera v5
  (F-206, #681, #683, #684).
- Portrét ve feedu na šířku chyběl, když se telefon otočil s otevřeným feedem: karty se skládaly jen podle
  stavu balíčku, ne podle velikosti. Opraveno v #680 spolu s přetékající kartou budky.

## G4 – Tank (plán 09 kap. 5, `specs/ram.md`)

- **Uvolnění předem ověřeno 2026-12-10** v obou enginech (syntetická trať, 20–28 m/s): kinematické
  auto provozu hráče odrazí (planck −4,2 m/s, forge2d −4,9 m/s po nárazu); auto přepnuté na dynamické
  ještě před dotykem hráče nezastaví (54 % rychlosti při stejné hmotnosti, 84 % při čtvrtinové). Zbytek
  dorovnává `ram.mass_ratio` a pravidlo `keep` po kroku fyziky. Test v `web/test/ram.test.ts`
  a `packages/drive_core/test/ram_test.dart`.
- PR #613 (sdílená vrstva), #617 (W), #614 (F) a tento sdílený PR (hodnoty scénářů, upřesnění).
- Autobus ve hře není; `ram.class_factor.bus` je rezerva. Scénář „autobus a policie“ ověřuje hlídku.
- Na Ol1novi: vyzkoušet a doladit K10 (`plans/verify.yaml` M12-G4W, M12-G4F).

