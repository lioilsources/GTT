# METROPOLE_GAMEPAD_PLAN.md

**Stav:** inkrement. Starší plány se nemění, tento dokument je doplňuje. Zásadu „hra na výšku“ z plánu 00 mění jen v rozsahu rozhodnutí O1 níže.
**Datum:** 2026-12-09
**Pro:** kódovací model (Opus, střední effort). **OVĚŘ** = ověř v dokumentaci, ve zdrojích knihovny nebo v kódu, než na tom postavíš kód. Kapitola 12 = rozhoduje Ol1n, do té doby platí default. Na zařízení s ovladačem zkouší jen Ol1n: co nejde ověřit bez něj, dostane záznam v `plans/verify.yaml` a ladicí výpis (kap. 7).

---

## 1. Cíl

Ol1n má k iPhonu ovladač Backbone: dvě analogové páčky (jdou i zmáčknout, L3 a R3), kříž, tlačítka A/B/X/Y, L1/R1, analogové L2/R2, Menu (≡) a Options (⋯). Telefon v něm drží jen na šířku, takže hra stavěná na výšku se s ním dnes hrát nedá.

- Aplikace (F) se s připojeným ovladačem sama otočí na šířku a po odpojení zpět na výšku.
- Jízda jde celá ovladačem: řízení levou páčkou, pohled pravou páčkou, boost, brzda, ruční brzda, skok a kontextové akce na tlačítkách.
- Kříž nahoru a dolů přepíná pohled kamery, doleva a doprava stanice rádia. Jedno tlačítko skryje a ukáže HUD.
- Telefon ve hře, karty, garáž a ostatní překryvy jdou ovladačem aspoň potvrdit, zavřít a projít. Dotyk funguje pořád.
- Minihry jdou na šířku hrát.
- Web (W) umí totéž kromě vynucení orientace: Safari na iPhonu s Backbone, počítač s ovladačem.
- Bez ovladače se nemění nic.

## 2. Co do hry nejde

| Věc | Do hry? | Důvod |
|---|---|---|
| Plyn na páčce nebo na L2/R2 | **ne** | Auto jede samo (`specs/drive.md`). Vstup zůstává `steer`, `brake`, `handbrake`, `boost`. |
| Přemapování tlačítek hráčem | později | Mapování je v `content/tuning.yaml`, jedno pro všechny. Nejdřív zjistit, jestli sedí. |
| Vibrace a gyroskop | **ne** | Backbone vibrace nemá, pohybové řízení nikdo nechtěl. |
| Vynucení orientace ve W | **ne** | Safari na iPhonu ji zamknout neumí. W na šířku už běží (`specs/controls.md` v4). |
| Loga a tvary značek ovladačů v HUD | **ne** | R10. Popisky jsou písmena podle polohy tlačítka. |
| Psaní textu ovladačem | **ne** | Textová pole zůstávají na dotyk. |
| Druhý hráč na jednom zařízení | **ne** | Mimo rozsah. |
| Tlačítka Backbone a Capture | **ne** | Patří aplikaci Backbone a systému. Nemapovat. |
| Na šířku bez ovladače (F na telefonu) | **ne** | Hra je navržená na výšku jedním palcem. Viz O1. |

## 3. Rozhodnutí

| # | Rozhodnutí | Proč |
|---|---|---|
| O1 | F na telefonu je na šířku **jen s připojeným ovladačem**. Bez něj zůstává na výšku jako dnes. | Zadání Ol1na 2026-12-09. Plán 00 jinak platí. |
| O2 | Pravidla jízdy se nemění. Ovladač je čtvrtý zdroj téhož vstupu `ControlInput` vedle schémat A/B/C a klávesnice. | Žádné nové vektory jízdy, žádný zásah do `drive_core`. |
| O3 | Převod surového stavu ovladače na vstup a akce je čistý sdílený modul `gamepad`: jen celá čísla (osy a tlačítka v promile, čas v ms), zlaté vektory `vectors/gamepad.json`. | Stejné chování v obou klientech, jako modul `audio` (`specs/audio.md`). |
| O4 | Zdroje vstupu se skládají: `steer` = hodnota s největší absolutní hodnotou, `brake` = maximum, `boost` a `handbrake` = logický součet. | Dotyk a klávesnice fungují i s připojeným ovladačem. |
| O5 | „Aktivní zařízení“ je to, ze kterého přišel poslední vstup (dotyk, klávesnice, ovladač). Řídí jen prezentaci: nápovědy, popisky tlačítek, kreslení dotykových prvků. | Rozšíření pravidla z `specs/controls.md` v4 (dotykové prvky se na zařízení s klávesnicí kreslí až po dotyku). |
| O6 | Čtení ovladače: F přes balíček `gamepads` (tým Flame, verze 0.1.15 uvádí iOS, Android, macOS, web), když fáze J0 potvrdí, že umí vše z kap. 6.1. Jinak vlastní tenký platform channel nad `GCController`. W přes Gamepad API, jen ovladače s `mapping === "standard"`. | Nepsat nativní kód, pokud nemusíme. |
| O7 | Mapování a pohled vede W (jde hned zkusit v Safari s Backbone přes Pages). Orientaci a rozvržení na šířku vede F. | W na šířku už umí, F ne. |
| O8 | Překryvy: A = potvrdit, B = zpět, pohyb fokusem. Žádné předělávání obrazovek, jen aby se na šířku vešly a daly projít. | Nejmenší zásah s největším užitkem. |
| O9 | Minihry: nejdřív výřez na výšku zmenšený do středu obrazovky a virtuální kurzor. Přestavba miniher na šířku až po bráně K2. | 45 miniher krát dva klienti. Nejdřív zjistit, jestli zmenšení stačí. |
| O10 | Skrytý HUD se neukládá. Po startu a po odpojení ovladače je HUD vidět. | Hráč nesmí zůstat bez HUD a nevědět proč. |
| O11 | Nejdřív iOS. Android má stejný kód, ale ověří se až ve fázi J7. | Ol1n zkouší na iPhonu. |
| O12 | Žádná čísla ani mapování natvrdo: mrtvé zóny, křivky, rychlosti pohledu a přiřazení tlačítek jsou v `content/tuning.yaml` → `gamepad`, texty v `i18n/` (`gamepad*`), barvy fokusu a kurzoru v `design/tokens.json`. | Invarianty repa. |

## 4. Ovládání

### 4.1 Tabulka (default, K1)

Tlačítka se jmenují podle polohy: A dole, B vpravo, X vlevo, Y nahoře.

| Prvek | Za jízdy | V překryvu (telefon, karta, garáž, Pas…) | V minihře |
|---|---|---|---|
| Levá páčka | řízení (osa X) | pohyb fokusem | virtuální kurzor |
| Pravá páčka | pohled (kap. 4.3) | posun seznamu | – |
| A | boost (držet) | potvrdit | ťuk, držet = tah |
| B | brzda (držet) | zpět / zavřít | pauza minihry |
| X | první kontextové tlačítko (Zvednout, Foťák, Koupit, Hrát, Přesednout, Metro, Na silnici…) | – | – |
| Y | druhé kontextové tlačítko, když je vidět; jinak telefon rovnou v aplikaci Mapa | – | – |
| L1 | ruční brzda (držet) | předchozí záložka | – |
| R1 | Skok (`specs/hop.md`) | další záložka | – |
| L2 (analog) | brzda plynule | – | – |
| R2 (analog) | boost | – | – |
| Kříž ↑ / ↓ | další / předchozí pohled kamery | pohyb fokusem | kurzor po krocích |
| Kříž ← / → | předchozí / další stanice rádia | pohyb fokusem | kurzor po krocích |
| L3 | klakson (jen se Spolu, `specs/coop.md`) | – | – |
| R3 | pohled dozadu (držet) | – | – |
| Menu (≡) | telefon = pauza | zavřít telefon | pauza minihry |
| Options (⋯) | HUD skrýt / ukázat | – | – |

**Proč takhle horní tlačítka (odpověď na „na co shoulders“):**
- Pravý palec má na starosti A, B i pravou páčku. Když se hráč rozhlíží, na A a B nedosáhne. Proto je boost i na R2 a brzda i na L2, a L2 navíc brzdí plynule (`brake ∈ [0, 1]`).
- Ruční brzda se kombinuje s řízením i s boostem (otočka, donut, driftová minihra), takže nesmí být pod stejným palcem jako boost: L1.
- Skok je na načasování uprostřed provozu, často při boostu: R1.

Pořadí kontextových tlačítek se nemění (`specs/photo.md`, `specs/shops.md`: Zvednout > Foťák > Bar / Koupit > Hrát > Přesednout, Metro zvlášť). **OVĚŘ** v obou klientech, kolik jich může být vidět naráz; X je první podle tohoto pořadí, Y druhé.

### 4.2 Modul `gamepad` (P0, `specs/gamepad.md`)

Vstup jednoho kroku: `dt_ms`, osy `lx, ly, rx, ry` v promile (−1000 … 1000, nahoru je kladné), tlačítka v promile (digitální 0 nebo 1000, L2 a R2 plynule), režim `drive | overlay | minigame` (dodá klient z registru překryvů, `specs/pause.md`). Výstup: vstup jízdy, vektor pohledu a seznam akcí.

- **Mrtvá zóna páček** je kruhová: délka vektoru do `stick_dead_pm` je nula, zbytek se roztáhne na 0 … 1000. Odmocnina celočíselně.
- **Řízení:** `steer` z osy X po mrtvé zóně a křivce `steer_expo_pm` (0 = lineárně, 1000 = kvadraticky), aby šlo jemně korigovat kolem středu. Osa Y levé páčky za jízdy nedělá nic (K5).
- **Brzda:** maximum z B (1000) a L2 po mrtvé zóně `trigger_dead_pm`.
- **Boost:** A, nebo R2 nad `boost_on_pm`; pustí pod `boost_off_pm` (hystereze).
- **Akce na hranu stisku:** skok, kontext 1 a 2, pohled další / předchozí, rádio další / předchozí, telefon, HUD. **Držené stavy:** ruční brzda, klakson, pohled dozadu.
- **Pojistka po překryvu:** tlačítko držené ve chvíli, kdy se změní režim, se nepočítá, dokud ho hráč nepustí. Jinak by A, které zavřelo kartu, hned zapnulo boost. Osy platí hned.
- **Pohyb fokusem:** kříž nebo levá páčka nad `nav_on_pm` udělá jeden krok, při držení další po `nav_repeat_first_ms` a pak každých `nav_repeat_ms`.
- V režimu `overlay` a `minigame` je vstup jízdy nulový (shodně s `specs/pause.md`).

Přesné vzorce a zaokrouhlení stanoví spec; vektory jsou posloupnosti kroků (klid, plný rejd, diagonála na hraně mrtvé zóny, hystereze boostu, opakování fokusu, pojistka po změně režimu). Modul patří vedle modulu `audio` (F `packages/drive_core`, W obdobně; **OVĚŘ** umístění).

### 4.3 Pohled pravou páčkou (`specs/camera.md` v4, P2)

Pohled je jen prezentace. Po puštění páčky se sám vrátí (K6).

| Pohled | Osa X | Osa Y | R3 (držet) |
|---|---|---|---|
| `chase` | natočení kamery kolem auta do ± `look.yaw_max_deg.chase` | sklon o ± `look.pitch_max_deg` | pohled dozadu (180°) |
| `cockpit` | natočení do ± `look.yaw_max_deg.cockpit` | posun horizontu o ± `look.horizon_shift` (promítání mimo osu, svislé hrany zůstanou svislé) | pohled dozadu |
| `topdown`, `high` | posun výřezu do stran | posun výřezu dopředu a dozadu, obojí nejvýš `look.pan_frac` šířky pohledu | výřez za auto |

- Cíl se sleduje rychlostí `look.follow_rate`, návrat `look.return_rate`. Při otevření překryvu, teleportu a přepnutí pohledu se pohled srovná.
- Nastavení „Obrátit osu Y pohledu“ (default vypnuto, K7).
- **OVĚŘ** v obou klientech, že při pohledu dozadu a při posunu výřezu není vidět okraj načtených chunků (`streaming`: 3 chunky vpřed, 1 vzad a do stran). Když je, omez posun nebo při aktivním pohledu rozšiř okno; rozpočet snímku se nesmí zhoršit.
- Popisky, šipky a jmenovky se promítají přes stávající kameru (`CameraRig.toScreen` ve F), takže natočení přeberou samy. **OVĚŘ.**
- Kříž ↓ přidává akci „předchozí pohled“ (stejný cyklus pozpátku). Přepnutí ovladačem ukáže krátký toast se jménem pohledu, protože HUD může být skrytý.

### 4.4 Rádio

Kříž → dělá totéž co kulaté tlačítko v HUD (`specs/radio.md` „UI“): vypnuté → poslední stanice, hrající → další, po poslední → vypnout. Kříž ← je totéž pozpátku. Toasty `radioToast` a `radioOff` zůstávají. Pravidla P0 se nemění (`tune` už existuje).

### 4.5 HUD

- **Options** přepíná HUD. Skryté: kulatá tlačítka, štítky (rychlost, hotovost, ulice, auto) a dotykové prvky řízení. Zůstává (K3): toasty a karty, kontextová výzva jako malý popisek s písmenem tlačítka, hledanost policie a navigační pokyn, když jsou aktivní.
- Když je aktivní zařízení ovladač: dotykové prvky řízení se nekreslí, kulatá tlačítka zůstávají (jdou zmáčknout prstem) a ta, která mají tlačítko na ovladači, dostanou malý popisek s jeho písmenem.
- Nápovědy boostu a otočky (`specs/controls.md`, `specs/drive.md`) dostanou texty pro ovladač (`boostHintPad`, `uturnHintPad`).
- Po připojení toast `gamepadConnected` („Ovladač připojen · ≡ telefon · ⋯ HUD“), po odpojení `gamepadDisconnected`.
- Aplikace **Nastavení** v telefonu dostane oddíl Ovladač: tabulka ovládání (texty z `i18n/`), přepínač „S ovladačem otočit na šířku“ (default zapnuto, K8) a „Obrátit osu Y pohledu“. Volby jsou nastavení zařízení jako pohled kamery (F soubor `gamepad.json`, W `localStorage` `metro:gamepad`); uložení hry (`specs/save.md`) se nemění.

## 5. Na šířku (F)

### 5.1 Přepínání orientace

- Čistá funkce `orientations(platform, connected, rotateSetting)`: telefon s ovladačem a zapnutým přepínačem → obě orientace na šířku; jinak jen na výšku jako dnes (`app/lib/main.dart`). Desktop a iPad beze změny (K9; **OVĚŘ**, jak se dnes iPad chová: `Info.plist` mu povoluje všechny orientace a `UIRequiresFullScreen` chybí).
- `Info.plist` už pro iPhone obě orientace na šířku povoluje. **OVĚŘ**, že `SystemChrome.setPreferredOrientations` za běhu na iOS 16+ rozhraní otočí bez fyzického otočení (telefon v Backbone už na šířku je).
- **Start s připojeným ovladačem:** orientace se nastaví před prvním snímkem, aby obrazovka neproblikla z výšky na šířku.
- **Připojení za jízdy:** otočit hned, toast, hra běží dál.
- **Odpojení za jízdy:** počkat `gamepad.disconnect_grace_s` (krátké výpadky Bluetooth ovladačů), pak otevřít telefon (pauza, auto nesmí jet bez řidiče), otočit na výšku a ukázat HUD (K4).
- Po návratu z pozadí znovu zjistit, jestli je ovladač připojený.
- Otáčí se celá aplikace, tedy i úvodní karta, načítání města, přesun mezi městy a výsledek benchmarku. Všechny musí otočení přežít.

### 5.2 Rozvržení

Referenční velikosti v logických pixelech: 852 × 393, 932 × 430 a 667 × 375 (nejmenší podporovaný iPhone na šířku). Na každé z nich widgetový test bez přetečení.

- **Herní pohled:** W na šířku už umí a je vzor. F musí kreslit stejně: `specs/controls.md` v4 (kratší strana `u`), `specs/camera.md` v3 (`fov_landscape_deg`), kotva auta a šířka pohledu shora (`specs/terrain.md`, DUALSTACK 6.2). **OVĚŘ** porovnáním snímků F a W ve stejné velikosti ve všech čtyřech pohledech.
- **Textura 3D pohledů** (Flutter GPU) se při otočení musí vytvořit znovu ve správné velikosti. Rozpočet snímku platí i na šířku (p99 ≤ 8,3 ms v profile buildu); širší zorný úhel kreslí víc. Změř na iPhonu a na iPadu 6. generace (`specs/quality.md`) a případně zkrať dohled jen na šířku.
- **HUD:** bezpečné okraje s výřezem displeje na boku, sloupec kulatých tlačítek se na 375 px výšky nevejde (**OVĚŘ**) a zalomí se do dvou sloupců nebo do řady.
- **Překryvy:** projít všechny z tabulky ve `specs/pause.md` (telefon a jeho aplikace, garáž, Pas, pohlednice, dialog s NPC, karty spotu a výsledku, Galerie, budka, metro a taxi, Foťák, obchod a bar, ladicí panel) a navíc Spolu a úvodní kartu. Pravidlo: nic nepřetéká, každé tlačítko je dosažitelné, delší obsah se posouvá. Telefon má dnes `phone.height_pct` 88 a šířku nejvýš 460 px; na šířku smí zabrat celou výšku.
- **Systém:** na šířku skrýt stavový řádek a nechat schovat indikátor domovské obrazovky (**OVĚŘ** `SystemChrome.setEnabledSystemUIMode`), na výšku vrátit.

### 5.3 Minihry na šířku (fáze J5)

- **Minihry v autě** (drift, sprint, taxi) jsou jízda a fungují už od J2 a J3.
- **Ostatní:** když je pro tělo minihry míň než `gamepad.minigame.min_height_px` výšky, rozvrhne se do virtuálního okna na výšku (`virtual_w × virtual_h`) a celé se zmenší do středu obrazovky. Řeší to shell jednou pro všechny (F `packages/mg_api` `MinigameShell`, W `web/src/minigames/shell.ts`), jednotlivé hry se nemění.
- **Virtuální kurzor:** levá páčka hýbe kurzorem (`cursor.speed_px_s`), kříž po krocích, A je stisk a puštění ukazatele v místě kurzoru (držet = tah), B pauza. Kurzor posílá do těla minihry syntetické události ukazatele (**OVĚŘ**: F `GestureBinding.handlePointerEvent`, W `PointerEvent` a `click` na prvek pod kurzorem). Po dotyku prstem kurzor zmizí.
- **Hry s klávesnicí:** ty, které už ve W klávesy mají (had, dragonboat, kendama, doubledutch; **OVĚŘ** seznam i ve F), dostanou přímé mapování: kříž a levá páčka = šipky, A = akce.
- Po J5 **brána K2**: Ol1n si zahraje pět různých miniher a rozhodne, jestli zmenšení stačí.

## 6. Klienti

### 6.1 F

- **Zdroj:** adaptér nad `gamepads` převede události na stav podle polohy tlačítek. J0 ověří ve zdrojích `gamepads_ios` / `gamepads_darwin`: jména os a tlačítek, analogové hodnoty L2 a R2, L3 a R3, Menu a Options, událost připojení a odpojení (nebo jen dotazování `list()`), zpoždění. Co chybí, rozhodne mezi balíčkem a vlastním kanálem (O6).
- **Systémová gesta:** iOS si může Menu, Options a Home brát pro sebe (`GCControllerElement.preferredSystemGestureState`). **OVĚŘ**; když některé tlačítko do aplikace nedojde, přesuň akci a zapiš to do `plans/M12_GAMEPAD.md`.
- **Dvojí vstup:** na Androidu chodí kříž i jako šipky klávesnice a šipky dnes řídí (`MetropoleGame._keyboard`). **OVĚŘ** `KeyEvent.deviceType` a události z ovladače v klávesnici ignoruj. Ověř i iOS.
- **Skládání vstupu:** `_keyboard` nahradí jedno místo, které složí dotyk, klávesnici a ovladač podle O4.
- **Fokus:** `FocusTraversalGroup` a `DirectionalFocusIntent` pro pohyb, `ActivateIntent` pro A, zavření překryvu pro B. Viditelný rámeček fokusu jen když je aktivní zařízení ovladač nebo klávesnice. Výchozí fokus je hlavní tlačítko karty.
- **`Info.plist`:** `GCSupportedGameControllers` (ExtendedGamepad) a `GCSupportsControllerUserInteraction`, aby App Store a aplikace Backbone ukazovaly podporu ovladače. **OVĚŘ** význam obou klíčů v dokumentaci Applu.

### 6.2 W

- `navigator.getGamepads()` jednou za snímek herní smyčky (Safari vrací snímek stavu, ne živý objekt), první připojený ovladač se standardním mapováním; události `gamepadconnected` a `gamepaddisconnected`.
- Orientace se nevynucuje. Telefon s ovladačem držený na výšku (zámek otáčení) dostane toast `gamepadRotateHint`.
- Stisk tlačítka ovladače není pro prohlížeč gesto uživatele: zvuk se odemkne až dotykem nebo klávesou jako dnes (`specs/audio.md`, `specs/radio.md`). Toast to řekne.
- Fokus: prostorová navigace mezi `button` a `[tabindex]` v nejvyšším překryvu, rámeček přes `:focus-visible`.
- `?bench`, `?demo` a autopilot ovladač ignorují.

### 6.3 Ladění

Oba klienti: řádek „Ovladač“ v ladicím panelu se surovým stavem (jméno zařízení, osy, tlačítka, režim, aktivní zařízení). Ol1n podle něj nahlásí, co Backbone posílá, bez dalšího buildu.

## 7. Sdílená vrstva

- Nový `specs/gamepad.md` v1: P0 modul (kap. 4.2), P1 skládání vstupu, aktivní zařízení, pojistka a pauza při odpojení, P2 pohled, HUD, orientace.
- Vyšší verze: `specs/controls.md` (čtvrtý zdroj vstupu, aktivní zařízení, nápovědy), `specs/camera.md` (pohled páčkou, předchozí pohled), `specs/radio.md` (akce předchozí stanice), `specs/pause.md` (odpojení ovladače, pojistka), `specs/phone.md` (oddíl Ovladač, otevření rovnou v Mapě), `specs/minigames/README.md` (virtuální okno a kurzor).
- `content/tuning.yaml` → `gamepad` (výchozí hodnoty k doladění na zařízení):

```yaml
gamepad:
  stick_dead_pm: 150          # radial dead zone of both sticks, per mille
  steer_expo_pm: 500          # 0 = linear, 1000 = quadratic
  trigger_dead_pm: 50
  boost_on_pm: 300            # R2 above this = boost
  boost_off_pm: 200
  nav_on_pm: 500              # stick deflection that counts as one focus step
  nav_repeat_first_ms: 400
  nav_repeat_ms: 120
  disconnect_grace_s: 1.0
  look:
    yaw_max_deg: {chase: 120.0, cockpit: 100.0}
    pitch_max_deg: 12.0
    horizon_shift: 0.12       # cockpit, fraction of screen height
    pan_frac: 0.35            # topdown / high, fraction of view width
    follow_rate: 10.0
    return_rate: 6.0
  cursor: {speed_px_s: 700.0, step_px: 24}
  minigame: {min_height_px: 560, virtual_w: 400, virtual_h: 640}
  map: {}                     # button → action, one line per row of the table in 4.1
```

- `i18n/cs.json`, `i18n/en.json`: `gamepad*`, `boostHintPad`, `uturnHintPad`, jména akcí pro tabulku v Nastavení.
- `design/tokens.json`: barva rámečku fokusu, kurzor.
- `vectors/gamepad.json`, `run/bin/metro vectors check`.
- `parity.yaml`: nová id od prvního volného (**OVĚŘ**; dnes končí F-152 a M11 má vyhrazeno do F-159). Aspoň: modul (P0, vede W), jízda ovladačem a skládání vstupu (P1), pohled (P2), HUD a Nastavení (P2), překryvy (P2), minihry (P2), orientace (P2, vede F; ve W se nevynucuje a hotovo znamená toast `gamepadRotateHint`).
- `plans/progress.yaml`: milník **M12**, pod-plán `plans/M12_GAMEPAD.md`, položky J0–J7; `plans/verify.yaml` pro všechno, co zkouší Ol1n s ovladačem.

## 8. Rozpočty a rizika

| Co | Limit nebo riziko | Řešení |
|---|---|---|
| Zpoždění vstupu | stisk se projeví nejpozději v příštím kroku simulace | Stav se čte v herní smyčce, žádná fronta přes víc snímků. Test s falešným zdrojem. |
| Výkon na šířku | p99 ≤ 8,3 ms ve všech pohledech | Měření na iPhonu a iPadu 6, případně kratší dohled jen na šířku. |
| Balíček `gamepads` na iOS | neznámá jména tlačítek, připojení, systémová gesta | J0 ve zdrojích, ladicí řádek, záloha vlastní kanál (O6). |
| Otočení za běhu | probliknutí, velikost Flame a 3D textury | Test změny velikosti za jízdy v obou směrech, ve všech čtyřech pohledech. |
| Kříž jako šipky klávesnice | auto by zatáčelo místo přepnutí rádia | Filtr podle zdroje události (kap. 6.1), test. |
| Čitelnost zmenšených miniher | na 393 px výšky vychází měřítko kolem 0,55 | Brána K2, pak případně J6. |
| Překryvy na 375 px výšky | přetečení | Widgetové testy na třech velikostech. |
| Zvuk ve W | ovladač ho neodemkne | Toast, kap. 6.2. |
| Spolu | protokol se nemění | Příznaky polohy (skok, klakson, brzda) plní stejný vstup jako dnes. |

## 9. Fáze

| Fáze | Obsah | Kdy | Akceptace |
|---|---|---|---|
| **J0 – Ověření** | Všechna OVĚŘ z kap. 4–6, která jdou bez zařízení: zdroje `gamepads`, dokumentace `GCController`, orientace za běhu, `KeyEvent.deviceType`, Gamepad API v Safari. Volba O6. | hned, session SHARED, klienty nemění | `plans/M12_GAMEPAD.md` s nálezy a s tím, co zbývá ověřit na zařízení. |
| **J1 – Sdílená vrstva** | Kap. 7 celá: spec, čísla, texty, barvy, vektory, parita, postup. | po J0 | `metro validate`, `metro vectors check`, `metro gen --check` projdou. |
| **J2 – W: jízda ovladačem** | Modul, čtení, skládání vstupu, pohled, předchozí pohled, rádio, HUD, nápovědy, oddíl v Nastavení, ladicí řádek. | po J1 | Vektory; Vitest s podvrženým `getGamepads`; headless jízda 200 m podvrženým ovladačem; záznam ve `verify.yaml` (Safari s Backbone). |
| **J3 – F: jízda a na šířku** | Zdroj, skládání vstupu, orientace (5.1), rozvržení hry a HUD (5.2), pohled, rádio, HUD, Nastavení, ladicí řádek. | po J1, souběžně s J2 | Vektory; testy orientace s falešným zdrojem; widgetové testy na třech velikostech; rozpočet snímku. Build na TestFlight až na pokyn. **Brána K1.** |
| **J4 – Překryvy** | A, B, fokus a záložky v obou klientech; všechny překryvy z 5.2 na šířku. | po K1 | Každý překryv jde otevřít, projít a zavřít jen ovladačem; testy bez přetečení. |
| **J5 – Minihry** | Virtuální okno, kurzor, přímé mapování her s klávesnicí (5.3). | po J4 | Každá minihra jde na šířku spustit a dohrát kurzorem nebo dotykem (automatický průchod Galerií). **Brána K2.** |
| **J6 – Minihry na šířku** | Jen po K2: společné rozvržení v shellu (hrací plocha na výšku obrazovky, stav a tlačítka do stran), hry po vlnách 8–10 kusů; agenti testy píšou, spustí se jednou po vlně. | po K2 | Každá hra má rozvržení na šířku nebo zapsaný důvod, proč zůstává zmenšená. |
| **J7 – Android a obchod** | Ověření na Androidu, klíče v `Info.plist`, zmínka o ovladači v popisu aplikace. | po J5 | Záznam ve `verify.yaml`. |

Větve podle `metro.yaml`: J0 a J1 `shared/…`, J2 `web/…`, J3 `flutter/…`; párové PR mergovat hned po sobě.

## 10. Parita

- P0 je jen modul `gamepad`. Pravidla jízdy, miniher ani uložení hry se nemění, žádné jiné nové vektory.
- Orientace je věc F. W na šířku už běží a nic nevynucuje.
- Všechno ostatní (pohled, HUD, překryvy, kurzor) je P1 a P2 v obou klientech.

## 11. Testy

- Oba klienti přehrají `vectors/gamepad.json`.
- F: orientace s falešným zdrojem (start s ovladačem, připojení, krátký výpadek, odpojení → pauza a na výšku); klávesnice neřídí z událostí ovladače; pojistka po zavření karty; widgetové testy rozvržení.
- W: podvržené `getGamepads` (standardní i nestandardní mapování, odpojení uprostřed snímku), headless snímky HUD s popisky tlačítek a se skrytým HUD.
- Pohled: po puštění páčky se vrátí na nulu; při otevření překryvu, teleportu a přepnutí pohledu je nulový hned.

## 12. Otevřené otázky pro Ol1na

| # | Otázka | Default |
|---|---|---|
| K1 | Po J3: sedí mapování z kap. 4.1 a citlivost? | Tabulka 4.1, čísla z kap. 7. |
| K2 | Po J5: stačí zmenšené minihry, nebo je přestavět na šířku (J6)? | Rozhodne se po zahrání. |
| K3 | Co zůstane vidět při skrytém HUD | Toasty a karty, kontextová výzva, hledanost, navigační pokyn. |
| K4 | Odpojení ovladače za jízdy | Pauza (otevře telefon) a zpět na výšku. |
| K5 | Levá páčka nahoru a dolů za jízdy | Nic. Druhá možnost: jako schéma A (dolů brzda, nahoru boost). |
| K6 | Pohled po puštění pravé páčky | Sám se vrátí. |
| K7 | Osa Y pohledu | Neobrácená, přepínač v Nastavení. |
| K8 | Přepínač „S ovladačem otočit na šířku“ | Ano, default zapnuto. |
| K9 | iPad s ovladačem | Orientace jako dnes, jen ovládání. |
| K10 | Android | Až ve fázi J7. |

## 13. Zdroje

- Apple, Game Controller: https://developer.apple.com/documentation/gamecontroller
- Flutter, `SystemChrome.setPreferredOrientations`: https://api.flutter.dev/flutter/services/SystemChrome/setPreferredOrientations.html
- Flutter, `KeyEvent.deviceType`: https://api.flutter.dev/flutter/services/KeyEvent/deviceType.html
- Balíček `gamepads`: https://pub.dev/packages/gamepads
- W3C Gamepad, standardní mapování: https://w3c.github.io/gamepad/#remapping
- MDN, Gamepad API: https://developer.mozilla.org/en-US/docs/Web/API/Gamepad_API
