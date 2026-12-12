# Města a přepínání mezi nimi

**version: 6** · P2 (UI, kdy se přepíná, poslední město) · plán: METROPOLE_PLAN 15 (M3 „přepínání
měst“), `plans/M3_PRAHA.md` bod 3, `plans/M4_TOKIO.md` · parita F-028, levostranný provoz F-046, města ke stažení F-207

## Účel

Od M3 má hra víc měst (New York, Praha, od M4 Tokio). Hráč se mezi nimi přesouvá z telefonu; každé město má
vlastní postup (`specs/save.md`: jedno uložení na `cityId`) a hra si pamatuje, kde hráč skončil.

## Seznam měst

- Města jsou složky `content/cities/<id>/` s `city.yaml`; `metro gen` z nich dělá `CityId`
  (pořadí podle id) a jméno z `city.yaml` `name` (`CityId.<id>.name`, TS `cityIdNames`).
- Balíček města nese `manifest.pb`; klient ho načte stejně pro každé město. Aplikace má od v5
  v sobě jen města z `metro.yaml` `free_cities` (New York a Praha), ostatní se stahují jednotlivě
  („Města ke stažení“). Web čte všechna města z `packs/<id>/<verze>/`.
- Pořadí `CityId` (`bundle_cities`) se tím nemění: používá ho Spolu a uložení.

## Výchozí město

Při startu hry (pořadí, první platné vyhrává):

1. W: parametr `?city=<id>`, pokud je to známé `CityId`.
2. Poslední město: W `localStorage` klíč `metropole:city`; F soubor `city.json`
   (`{"city": "<id>"}`) v adresáři dokumentů aplikace. Neznámé id nebo nečitelný soubor = bez
   posledního města.
3. První město z `bundle_cities` (`nyc`).

F (v5): platí jen nainstalované město. Když poslední město v telefonu není (po aktualizaci ze
starší verze, po smazání), začne se v prvním městě; uložení chybějícího města zůstává.

Poslední město se zapíše při každém startu města (po načtení balíčku), ne až při odchodu.

## Aplikace Cesty

- Telefon má aplikaci **Cesty** (id `travel`, `specs/phone.md` v2) mezi Peněženkou a Nastavením.
- Obrazovka: seznam měst v pořadí `CityId`. Řádek = jméno města, pod ním „Pas N %“ (procento
  dokončení Pasu z uložení toho města, `specs/passport.md`; město bez uložení = 0 %). Aktuální
  město má štítek „Tady jsi“ a nejde vybrat.
- v3 (Spolu, `specs/coop.md` v4): se zapnutým Spolu ukáže řádek i počet lidí, kteří ve městě
  právě jezdí (`coopCitiesOnline` z `GET /v1/cities`), a město dne štítkem `coopCityOfDay`.
  Bez serveru řádky zůstanou bez počtu.
- v4 (Spolu, `specs/coop.md` v7 „Srazy“): z téže odpovědi i sraz města: `meetPhase` `on` →
  `coopCitiesMeetNow`, jinak `coopCitiesMeet` (`time` = `meetStartS` v místním čase HH:MM, `landmark`
  = `lm_<meet>_title`, chybí-li, `meet` s mezerami místo `_`); sraz `on` nebo `soon` je zvýrazněný
  barvou `color.coop.meet`.
- Klepnutí na jiné město: telefon se zavře, aktuální město se uloží (stejně jako při pozastavení,
  `specs/save.md`), pak se načte vybrané město od svého startu (`city.yaml` `start`) s jeho
  uložením. Rozehraná smyčka (minihra, taxi, cesta GPS) se zahodí bez výsledku.
- W přepíná znovunačtením stránky s `?city=<id>` (zachová ostatní parametry kromě `city`).
  F nahradí obrazovku hry novou pro vybrané město (`Navigator.pushReplacement`); stará uvolní
  svět, fyziku a ovladače.

## Města ke stažení (v5, jen F)

Aplikace se 15 městy by měla přes 300 MB a každé nové přidá asi 20 MB. Proto má v sobě jen
`free_cities` a ostatní jsou samostatné balíčky.

- **Balíček** = jeden `tar.gz` se vším, co patří jen tomu městu: mapa (`packs/<id>/`), portréty
  (`assets/npc/<id>/`), pohlednice (`assets/postcards/<id>/`), povrchy (`assets/cities/<id>/surface/`)
  a vstupy rádia podle `talk.json`. Jména jsou relativní k `app/assets/shared/`. Texty, kvízy,
  auta a minihry zůstávají v aplikaci.
- **Verze:** `metro bundles publish` nahraje změněné balíčky jako přílohy GitHub Release
  `city-<id>-<verze>` a zapíše je do `city_bundles.lock`. Verze = prvních 12 znaků otisku obsahu.
  `metro sync` dá seznam aplikaci (`content/city_bundles.json`: `free`, u měst `version`, `url`,
  `sha256`, `bytes`). Aplikace stahuje jen přesně tu verzi, se kterou byla sestavená; vydání
  s neaktuálním zámkem neprojde (`metro bundles check`).
- **Stavy města:** v aplikaci · ke stažení · stahuje se · nainstalované · ke stažení nová verze.
  Starší verze se po aktualizaci aplikace nehraje (formát mapy se mohl změnit); smaže se, až je
  nová nainstalovaná.
- **Cesty:** nenainstalované město má místo Pasu řádek `travelGet` (`{mb}` zaokrouhleno nahoru),
  starší verze `travelUpdate`. Klepnutí stáhne, ukazuje `travelDownloading` (celé procento, neklesá)
  a pak `travelInstalling`; křížek stažení zruší. Hraje se dál, stahuje se i po zavření telefonu
  ve hře. Po dokončení se nikam samo necestuje, řádek je běžné město. Stahuje se jedno město
  naráz, další čekají ve frontě.
- **Chyba:** `travelFailed`, u plného úložiště `travelNoSpace`; klepnutí zkusí znovu. Spojení bez
  dat déle než `city_bundles.stall_timeout_s` je chyba. Přerušené stažení začíná znovu.
- **Instalace:** soubor se po stažení ověří proti `sha256`, rozbalí do dočasné složky a přejmenuje
  na `cities/<id>/<verze>/`; napůl rozbalené město tedy nikdy neexistuje. Jméno souboru mimo
  složku (`..`, absolutní) instalaci zruší. Zbytky dočasných složek se při startu smažou.
- **Místo:** adresář podpory aplikace, vyloučený ze zálohy iCloud (dá se stáhnout znovu).
- **Smazání:** dlouhé podržení nainstalovaného města nabídne `travelRemove` s `travelRemoveHint`;
  město, ve kterém hráč je, a města v aplikaci smazat nejde. Uložení zůstane.
- **Grafika:** soubory nenainstalovaného města se chovají, jako by nebyly v `index.json`
  (`specs/art.md`).
- **Úvodní karta** (`specs/firstrun.md`) nabízí jen nainstalovaná města.

## Nákup měst (v6, jen F)

Města mimo `free_cities` jsou jednorázový nákup, každé zvlášť (0,99 USD). Web hraje všechna města
zdarma. Zapíná to `metro.yaml` `sell_cities`; vypnuté = všechna města se stahují zdarma jako ve v5.

- **Produkt** v App Store i Google Play: nespotřební, id `city_product_prefix` + `<cityId>`.
  Aplikace ho dostane v `content/city_bundles.json` (`sell`, `productPrefix`). Cenu ukazuje
  vždy ze storu (místní měna), nikdy ne z dat hry. Založení produktů: `docs/city-purchases.md`.
- **Nárok:** koupené město se smí stáhnout kdykoli znovu, i nová verze balíčku a po smazání.
  Seznam koupených měst si aplikace pamatuje v telefonu a doplní ho ze storu při startu, takže
  funguje i bez sítě. Nákup se z telefonu neodebírá.
- **Nainstalované město se hraje vždy**, i bez nákupu (stažené v době, kdy byla města zdarma).
  Nákup se chce jen před stažením.
- **Cesty:** nekoupené město má řádek `travelBuy` (`{price}`, `{mb}`). Klepnutí otevře platbu storu,
  řádek ukazuje `travelBuying`; po zaplacení se město samo začne stahovat. Zrušená platba vrátí
  `travelBuy` bez hlášky. Nákup čekající na schválení (rodič, hotovost) ukazuje `travelPending`
  a město se odemkne, až ho store potvrdí. Chyba: `travelBuyFailed`, klepnutí zkusí znovu.
- **Bez storu** (bez sítě, produkt neexistuje): `travelNoStore`; klepnutí se zeptá storu znovu.
  Město se kvůli tomu zdarma nestáhne.
- **Obnovení:** pod seznamem je tlačítko `travelRestore` (App Store ho vyžaduje). Doplní nákupy
  stejného účtu; samo nic nestahuje. Výsledek: `travelRestored` (`{n}` koupených měst) nebo
  `travelNoStore`.
- Store dostane potvrzení nákupu až po zápisu nároku do telefonu. Nedokončený nákup (pád, výpadek)
  store pošle při dalším startu.

## Co je po městech

| Věc | Kde | Poznámka |
|---|---|---|
| uložení | `save:<cityId>` / `save-<cityId>.json` | hotovost, auta, Pas, feed, NPC, nastavení |
| Galerie miniher | `cityId` aktuálního města | Galerie bez hry (W `?gallery`) bere výchozí město |
| dialogy NPC | `city` v `DialogueSession` | skity podle města (`specs/dialogue.md`) |
| benchmark | `content/bench/<cityId>.json` | město bez souboru má tlačítko benchmarku vypnuté |
| minihry podle měst | `content/minigames/catalog.yaml` `cities` | ve Feedu a na spotech jen hry pro město |

## Levostranný provoz (v2)

Město s `drive_side: left` (manifest `driveSide`, Tokio) jezdí vlevo. Všechno, co v pravidlech
stojí „vpravo od směru jízdy“, se pro něj zrcadlí:
- Provoz: pruhy a návěstidla (`specs/traffic.md`, už platí od v1 pravidel provozu).
- Zaparkovaná auta (`specs/cars.md`): strana úseku se nemění (losuje se obě), ale natočení je
  zrcadlené – vlevo od směru úseku směr úseku, vpravo +π (auto stojí po směru svého pruhu).
- Taxi směna (`specs/minigames/taxi.md`): zákazník čeká na chodníku **vlevo** od směru hrany.
- Hlídky, zátarasy a tramvaje používají pruhy provozu, tím jsou zrcadlené samy.
- Ovládání, HUD a mapa se nemění (volant zůstává, jen se jezdí vlevo).

Klient zrcadlí podle `manifest.driveSide`, nikde podle id města. Test v obou klientech: na
syntetickém grafu s `driveSide = left` stojí zaparkované auto a zákazník taxi na levé straně.

## Texty

`i18n/`: `app_travel`, `travelTitle`, `travelHere`, `travelPassport` (`{pct}`).

## Edge cases

- Jediné město v `CityId` (starší build): Cesty ukazují jen ho, nic nejde vybrat.
- Přepnutí během honičky policie: hledanost se zahodí (nová hra v jiném městě), pokuta nepadne.
- Balíček vybraného města se nepodaří načíst (W bez sítě): chybová obrazovka s tlačítkem zpět
  do předchozího města (W odkaz s jeho `?city=`, F návrat na předchozí obrazovku).

## Testy

- F (v6): zaplacení spustí stažení, zrušení, čekání na schválení, chyba, obnovení, start bez storu,
  koupené město po restartu bez sítě, `sell_cities: false` nic neprodává.
- F (v5): stažení proti místnímu serveru (průběh, zrušení, špatný otisk, výpadek, cesta mimo
  složku), náhrada staré verze, smazání, výběr města při startu bez posledního města, seznam
  `free_cities` odpovídá `app/pubspec.yaml`.

- W i F: výběr výchozího města podle pořadí výše (čistá funkce `pickStartCity(param, last, bundled)`).
- W i F: přepnutí NYC → Praha → NYC zachová obě uložení (hotovost a razítka každého města).
- Soak (M3-A3): přepnutí měst 10× za sebou bez pádu a bez úniku paměti (F: počet živých těles
  fyziky po návratu je stejný).
