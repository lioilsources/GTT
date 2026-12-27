# Stránka v obchodech a dotazníky (Google Play)

Podklady pro první vydání do produkce v Google Play (firemní vývojářský účet, balíček
`com.ol1n.metropole`). Vyplňuje se v Play Console ručně; odpovědi tady odpovídají
zásadám soukromí (`web/public/privacy.html`) a pravidlům hry. Když se změní hra nebo zásady,
změní se i tenhle soubor. Nákupy měst: [city-purchases.md](city-purchases.md).

## Hlavní stránka v obchodě

| Pole | en-US (výchozí) | cs-CZ |
|---|---|---|
| Název (max 30) | Metropole | Metropole |
| Krátký popis (max 80) | Cruise real cities, play 56 minigames and meet other drivers. No ads. | Jezdi skutečnými metropolemi, hraj 56 miniher a potkávej řidiče. Bez reklam. |

Dlouhý popis, en-US:

```
Drive freely through real cities: New York, Prague, Tokyo, Moscow, Istanbul, Rio de Janeiro,
Hong Kong, Havana, Paris, London, Berlin, Rome, Tehran, Jakarta and Buenos Aires. Streets,
hills and 387 landmarks come from open map data.

Stop anywhere and play one of 56 minigames from the feed: card and board games from around the
world, darts, a fairground shooting gallery, taxi shifts and more. Earn cash, buy and tune
80 fictional cars in the garage and collect stamps in your Passport.

Spolu: see other players driving in the same city, greet them, start a crew, beat the record
of the day or leave a sign for others. No chat and no free text, names are drawn from a word
list. Turn it off any time in Settings.

- No guns, no killing: pedestrians always jump aside, the police only chase and fine you.
- No ads, no account, no analytics.
- Gamepad support (for example Backbone).
- New York and Prague are included. Every other city is a one-time purchase.
```

Dlouhý popis, cs-CZ:

```
Jezdi volně skutečnými městy: New York, Praha, Tokio, Moskva, Istanbul, Rio de Janeiro,
Hongkong, Havana, Paříž, Londýn, Berlín, Řím, Teherán, Jakarta a Buenos Aires. Ulice, kopce
a 387 památek pocházejí z otevřených mapových dat.

Zastav kdekoli a zahraj si jednu z 56 miniher z feedu: karetní a deskové hry z celého světa,
šipky, pouťovou střelnici, směny v taxíku a další. Vydělávej, kupuj a uprav si 80 smyšlených
aut v garáži a sbírej razítka do Pasu.

Spolu: uvidíš další hráče jezdit ve stejném městě, pozdravíš je, založíš partu, překonáš rekord
dne nebo necháš ostatním cedulku. Žádný chat ani volný text, jména jsou ze seznamu slov.
Vypnout to jde kdykoli v Nastavení.

- Bez zbraní a bez zabíjení: chodci vždy uskočí, policie jen honí a pokutuje.
- Bez reklam, bez účtu, bez analytiky.
- Ovládání gamepadem (například Backbone).
- New York a Praha jsou v ceně. Každé další město je jednorázový nákup.
```

Grafika (připraví Claude, `run/store/`, mimo git):

| Co | Rozměr | Zdroj |
|---|---|---|
| Ikona | 512 × 512 PNG | `specs/appicon.md`, stejná jako v appce |
| Hlavní obrázek | 1024 × 500 | výřez z `web/public/og.png` |
| Snímky telefonu | 4–8 kusů, 9:16 | demo záběr a minihry z buildu 0.8.0 |

## Nastavení obchodu

| Pole | Hodnota |
|---|---|
| Typ / kategorie | Hra → Závodní (doporučeno; jinak Ležérní) |
| Štítky | Jízda, Otevřený svět, Simulace |
| Kontaktní e-mail | firemní kontakt, stejný jako v zásadách soukromí |
| Web | `https://olin.now/metropole` |
| Zásady soukromí | `https://lioilsources.github.io/GTT/privacy.html` |

## Obsah aplikace (Zásady → Obsah aplikace)

| Dotaz | Odpověď | Proč |
|---|---|---|
| Přístup k aplikaci | Všechny funkce bez omezení | Bez účtu a přihlášení |
| Reklamy | Ne | |
| Cílová skupina | 13–15, 16–17, 18+ | Pod 13 by spadla pod program Rodiny (přísnější pravidla pro Spolu a nákupy) |
| Přitažlivost pro děti | Ne | |
| Zpravodajská aplikace | Ne | |
| Vládní aplikace | Ne | |
| Finanční funkce | Žádné | |
| Zdravotní aplikace | Ne | |
| ID reklamy | Nepoužívá | |

### Hodnocení obsahu (dotazník IARC)

Kategorie: Hry. E-mail pro certifikát: firemní kontakt.

| Otázka | Odpověď | Proč |
|---|---|---|
| Násilí | Ne | R7: žádné zbraně ani zranění; střelnice míří jen na pouťové terče, honička končí kartou „Dopaden“ |
| Strach / hororové prvky | Ne | |
| Sexualita, nahota | Ne | |
| Hrubé výrazy | Ne | Texty jsou v `i18n/` a `content/npc/`, bez vulgarit |
| Kontrolované látky | **Ano: zmínka o alkoholu** | Skity NPC v barech zmiňují pivo a víno (`content/npc/skits/*bar*`); nikdo nepije na obrazovce |
| Hazard (skutečné peníze) | Ne | |
| Simulovaný hazard | Ne | Karetní hry (oko, truco, okey) se hrají bez sázek a herní hotovost se nevkládá; odměna je za výsledek |
| Uživatelé spolu komunikují | **Ano, omezeně** | Spolu: hotové signály a cedulky, bez chatu a volného textu, blokování hráčů |
| Sdílí polohu uživatele | Ne | Posílá se jen poloha auta ve hře |
| Digitální nákupy | **Ano** | Města po 0,99 USD |
| Neomezený přístup k internetu (prohlížeč) | Ne | |

Čekaný výsledek: PEGI 7 až 12 (zmínka o alkoholu), ESRB Everyone / Everyone 10+.

### Zabezpečení dat

| Otázka | Odpověď |
|---|---|
| Sbírá nebo sdílí aplikace data? | Ano (Spolu a anonymní statistiky) |
| Šifrování při přenosu | Ano (Spolu `wss://` přes Cloudflare Tunnel, statistiky `https://`) |
| Způsob, jak požádat o smazání | Ano: vypnutím Spolu a stop v Nastavení, jinak e-mailem (kontakt v zásadách); bez účtu, takže bez URL pro smazání účtu. Anonymní statistiky smazat nejde (bez ID je nejde přiřadit); vypínač v Nastavení smaže neodeslanou frontu |
| Sdílení se třetími stranami | Ne (Cloudflare je zpracovatel, ne příjemce) |

Sbírané typy dat (všechny: **nepovinné** – Spolu jde vypnout; účel **funkce aplikace**;
nesdílí se; nejsou dočasné):

| Typ v Play Console | Co to je |
|---|---|
| ID zařízení nebo jiná ID | náhodné anonymní ID Spolu (ne ID reklamy ani zařízení) |
| Aktivita v aplikaci → Interakce s aplikací | poloha a stav auta ve hře, signály, party a kontakty |
| Aktivita v aplikaci → Jiný obsah vytvořený uživatelem | cedulky (hotové šablony) a stopy jízdy |
| Aktivita v aplikaci → Jiné akce | výsledky miniher (rekordy a výzvy) |

Anonymní statistiky ([telemetry.md](telemetry.md), `ol1n_telemetry`) navíc: **nepovinné** (vypínač
v Nastavení), účel **analytika**, nesdílí se, nejsou propojené s identitou, bez sledování:

| Typ v Play Console | Co to je |
|---|---|
| Aktivita v aplikaci → Interakce s aplikací | obrazovky, minihry, města, otevření obchodu měst a výsledek nákupu (výčty a čísla) |
| Informace o aplikaci a výkonu → Diagnostika | verze appky, platforma, jazyk, pásma relací a dnů, chyby obchodu |

Nesbírá se: poloha zařízení, osobní údaje, finanční údaje (platby řeší Google Play), kontakty,
fotky (skupinová fotka zůstává v zařízení), zprávy, soubory, hlášení pádů.

Štítek se statistikami (společná pravidla formulářů ol1n: Usage Data + Diagnostics,
nepropojené s identitou, bez sledování, šifrováno při přenosu, nejde smazat) se v obou obchodech
mění **ve stejném vydání**, které statistiky poprvé pošle (první build se secretem `TELEMETRY_KEY`).
Do té doby konzole zůstávají na odpovědích jen pro Spolu.

## Vydání do produkce

Firemní účet: rovnou produkce, bez uzavřeného testu. Země: všechny. Postup a kontrola sestavení:
[release.md](release.md).

## App Store

Stránku verze (texty cs a en-US, podtitul, klíčová slova, kategorie Hry → Závodní a Ležérní,
věkové hodnocení, copyright, práva k obsahu, poznámka pro kontrolu, build) zapisuje
`tools/store/asc_listing.py` z `store/appstore.json`. Klíč s rolí App Manager jako u produktů
(`docs/city-purchases.md`); napřed bez `--apply`. Kontakt pro kontrolu je soukromý a jde jen
z prostředí (`REVIEW_FIRST_NAME`, `REVIEW_LAST_NAME`, `REVIEW_EMAIL`, `REVIEW_PHONE`).

```
API_KEY_ID=<key id> API_ISSUER_ID=<issuer id> API_KEY_FILE=<cesta k .p8> python3 -I tools/store/asc_listing.py 0.8.0
```

- Anglický název „Metropole“ má v App Store jiný vývojář, en-US proto „Metropole: City Drive“.
- Věkové hodnocení: zmínka o alkoholu a zbraně (pouťová střelnice) „zřídka / mírně“, jinak nic.
- Ručně v App Store Connect: snímky obrazovky (iPhone 6,9″ a iPad 13″) a App Privacy
  (stejné odpovědi jako „Zabezpečení dat“ výše: anonymní ID a herní aktivita pro funkci Spolu,
  nepropojené s identitou, bez sledování). S vydáním, které poprvé pošle anonymní statistiky,
  přibude Usage Data → Product Interaction a Diagnostics → Other Diagnostic Data, účel Analytics,
  nepropojené s identitou, bez sledování.
- Cena appky zdarma; dostupnost appky i 13 produktů: všechny země kromě pevninské Číny (hry tam
  potřebují státní licenci). Status v EU (Digital Services Act): obchodník, nastavuje Olin v Business.
- Snímky obrazovky jsou z webové verze na šířku (iPhone 2868 × 1320, iPad 2752 × 2064, cs a en-US).
- Stav 2026-12-16: 0.8.0 (build 30) má vyplněnou stránku, snímky, App Privacy a kontakt pro kontrolu;
  13 produktů má snímek pro kontrolu. Produkty se k verzi přidávají ručně na stránce verze.
