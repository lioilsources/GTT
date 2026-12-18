# Nákup měst v obchodech

Pravidla hry: `specs/cities.md` „Nákup měst“. Tady je, co musí existovat v App Store Connect
a Google Play, než se nákupy zapnou.

## Produkty

Třináct jednorázových (nespotřebních) produktů, každý za 0,99 USD, ostatní měny podle obchodu.
Id = `city_product_prefix` z `metro.yaml` + id města; po založení se nedá změnit.

| Id produktu | Název |
|---|---|
| `com.ol1n.metropole.city.tokyo` | Tokyo |
| `com.ol1n.metropole.city.moscow` | Moscow |
| `com.ol1n.metropole.city.istanbul` | Istanbul |
| `com.ol1n.metropole.city.rio` | Rio de Janeiro |
| `com.ol1n.metropole.city.hongkong` | Hong Kong |
| `com.ol1n.metropole.city.havana` | Havana |
| `com.ol1n.metropole.city.paris` | Paris |
| `com.ol1n.metropole.city.london` | London |
| `com.ol1n.metropole.city.berlin` | Berlin |
| `com.ol1n.metropole.city.rome` | Rome |
| `com.ol1n.metropole.city.tehran` | Tehran |
| `com.ol1n.metropole.city.jakarta` | Jakarta |
| `com.ol1n.metropole.city.buenosaires` | Buenos Aires |

Plánovaná města M21–M27 (pokyn Ol1na 2026-12-17, `plans/M21_BOMBAJ.md` až `plans/M27_BANGKOK.md`)
budou další placené balíčky po 0,99 USD se stejným tvarem id: `com.ol1n.metropole.city.mumbai`,
`.mexicocity`, `.miami`, `.sydney`, `.seoul`, `.cairo` a `.bangkok`. V obchodech se založí až
s balíčkem města (bod 2 každého plánu), teď ne; skripty výše je pak doplní.
Od bodu 2 jsou tato města v `bundle_cities` a v aplikaci Cesty jako placený balíček (cena
z obchodu, mechanismus `specs/cities.md` v6): Mexico City, Bangkok, Bombaj, Sydney, Miami, Káhira, Soul. Dokud produkt v obchodě není,
ukazuje řádek `travelNoStore`; produkty se zakládají samostatným krokem.

## App Store Connect

1. Business → Agreements: platná smlouva **Paid Apps** (banka a daně). Bez ní obchod produkty nevrátí.
2. Produkty, cenu 0,99 USD, dostupnost a jazykové verze (en-US, cs) založí skript
   `tools/store/asc_city_products.py`. Pouští se lokálně s klíčem App Store Connect s rolí
   **App Manager** (který to je: `docs/ucty.md` v repu Distribution). Klíč z vydání má roli
   Developer: produkt založí, ale texty, cenu a dostupnost odmítne (403). Napřed `--dry-run`
   (jen vypíše plán), pak bez něj. Spustit znovu je bezpečné, doplní jen chybějící.
   ```
   API_KEY_ID=<key id> API_ISSUER_ID=<issuer id> API_KEY_FILE=<cesta k .p8> python3 -I tools/store/asc_city_products.py --dry-run
   ```
   Stav 2026-12-14: všech 13 produktů založeno s texty, cenou a dostupností.
   Stav 2026-12-18: dalších 7 (Mexico City, Bangkok, Bombaj, Sydney, Miami, Káhira, Soul) založeno,
   snímek pro kontrolu převzatý z ostatních produktů (seznam měst s cenou), stav READY_TO_SUBMIT.
3. Ručně v App Store Connect: snímek obrazovky pro kontrolu u každého produktu (aplikace Cesty
   s cenou), až budou nákupy zapnuté v sestavení.
4. První nákupy se posílají ke kontrole spolu s verzí aplikace. V TestFlightu se platí jen
   v testovacím režimu, nic se nestrhne.

## Google Play

1. Platební profil obchodníka a nahraný AAB se zásuvným modulem plateb v libovolné testovací stopě.
2. Produkty založí a aktivuje skript `tools/store/play_city_products.py` (Play Developer API,
   jednorázové produkty, en-US a cs-CZ, cena z 0,99 USD převedená do všech regionů i nových).
   Pouští se lokálně se servisním účtem pro publikování v Play (`docs/ucty.md` v repu
   Distribution), napřed `--dry-run`. Spustit znovu je bezpečné.
   ```
   PLAY_KEY_FILE=<cesta k JSON> python3 -I tools/store/play_city_products.py --dry-run
   ```
   Stav 2026-12-18: všech 20 placených měst založeno a aktivní (0,99 USD, 174 regionů a nové).
   Ručně: Monetizace → Jednorázové produkty → vytvořit, id a název z tabulky, cena 0,99 USD, **aktivovat**.
3. Testeři plateb: Nastavení → Testování licencí. Platí jen testovací kartou.

APK z Firebase App Distribution není z obchodu: platby v něm fungují jen testerům licencí,
když má stejný balíček a podpis jako verze v Google Play.

## Zapnutí

`metro.yaml` `sell_cities: true` od verze 0.8.0 (první verze do kontroly v obchodech).
Města stažená předtím zůstanou hratelná. Dokud nejsou produkty v Google Play, ukazuje Android
u placených měst `travelNoStore`. Stav 2026-12-15: v Google Play chybí platební profil, převod cen
(`pricing:convertRegionPrices`) proto vrací 403.
