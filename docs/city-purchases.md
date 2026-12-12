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

## App Store Connect

1. Business → Agreements: platná smlouva **Paid Apps** (banka a daně). Bez ní obchod produkty nevrátí.
2. Aplikace → Monetization → In-App Purchases → `+` → **Non-Consumable**, id a název z tabulky.
3. U každého cena 0,99 USD, dostupnost, jazyková verze (název, popis) a snímek obrazovky pro
   kontrolu (aplikace Cesty).
4. První nákupy se posílají ke kontrole spolu s verzí aplikace. V TestFlightu se platí jen
   v testovacím režimu, nic se nestrhne.

## Google Play

1. Platební profil obchodníka a nahraný AAB se zásuvným modulem plateb v libovolné testovací stopě.
2. Monetizace → Jednorázové produkty → vytvořit, id a název z tabulky, cena 0,99 USD, **aktivovat**.
3. Testeři plateb: Nastavení → Testování licencí. Platí jen testovací kartou.

APK z Firebase App Distribution není z obchodu: platby v něm fungují jen testerům licencí,
když má stejný balíček a podpis jako verze v Google Play.

## Zapnutí

Až budou produkty v obou obchodech: `metro.yaml` `sell_cities: true` a nová verze aplikace.
Města stažená předtím zůstanou hratelná.
