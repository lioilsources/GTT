# Spolu v appkách (M8-S6)

Klient F hraje Spolu od fáze S6 (`Prompts/07-METROPOLE_COOP_PLAN.md` kap. 7, `specs/coop.md` v7). Tady je,
co appka potřebuje mimo repo a co musí Ol1n udělat ručně. Adresy, tunely, klíče a tokeny do repa nepatří.

## Adresa serveru (C12)

- Build bez adresy má Spolu vypnuté. Adresa jde do appky jako `--dart-define=COOP_SERVER=https://…`
  (`app/lib/coop/coop_env.dart`), stejně jako `VITE_COOP_SERVER` webu.
- Release workflowy (`release-ios.yml`, `release-android.yml`) berou proměnnou repa `COOP_SERVER`,
  a když není, `VITE_COOP_SERVER` (tu už má web). **Ručně:** nic, pokud má appka používat stejný server
  jako web; jinak GitHub → Settings → Secrets and variables → Actions → Variables → `COOP_SERVER`.
- Lokálně: `(cd app && flutter run --profile --dart-define=COOP_SERVER=https://<server>)`.
- Server pouští WebSocket bez hlavičky `Origin` (appka ji neposílá); `COOP_ORIGINS` se appky netýká.
- Coopboty za Cloudflare: `-ip-header ""` (vlastní hlavička `CF-Connecting-IP` dostane od Cloudflare 403).

## Odkaz pozvánky do appky (K4)

Odkaz party je `https://<links host>/m/<kód>`. Kdo má appku, tomu ji otevře (Universal Links / App Links),
ostatním otevře webovou hru s `?party=<kód>`. Appka bere kód z obou tvarů (`app/lib/coop/coop_links.dart`).
Bez nastaveného hostitele appka sdílí webový odkaz `…/GTT/?party=<kód>` (funguje dnes, appku neotevře).

GitHub Pages projektu (`lioilsources.github.io/GTT/`) nestačí: soubory `/.well-known/…` musí být v kořeni
domény. **Ručně (Ol1n):**

1. Doména odkazů, např. poddoména `olin.now` (K4). Na ní:
   - `https://<host>/.well-known/apple-app-site-association` (JSON, bez přípony, `Content-Type: application/json`):
     ```json
     {"applinks": {"details": [{"appIDs": ["<TEAMID>.com.ol1n.metropole"], "components": [{"/": "/m/*"}]}]}}
     ```
   - `https://<host>/.well-known/assetlinks.json`:
     ```json
     [{"relation": ["delegate_permission/common.handle_all_urls"],
       "target": {"namespace": "android_app", "package_name": "com.ol1n.metropole",
                  "sha256_cert_fingerprints": ["<SHA-256 podpisového klíče Google Play App Signing>",
                                               "<SHA-256 upload klíče pro Firebase App Distribution>"]}}]
     ```
   - `https://<host>/m/<kód>` bez appky: přesměrování na `https://lioilsources.github.io/GTT/?party=<kód>`
     (Cloudflare Redirect Rule nebo Worker; cesta `/m/` se zachová jako dotaz).
2. Apple: developer.apple.com → Identifiers → `com.ol1n.metropole` → zapnout **Associated Domains**,
   přegenerovat App Store profil do `Distribution/Apple/Metropole/`. Pak do `app/ios/Runner/Runner.entitlements`
   (Release) přidat `com.apple.developer.associated-domains` = `applinks:<host>` (dřív ne: bez capability
   v profilu by podpis releasu selhal). `FlutterDeepLinkingEnabled` v `Info.plist` už je.
3. Android: filtr App Links je v manifestu, hostitel jde z Gradle vlastnosti `COOP_LINK_HOST`
   (bez ní `links.invalid`, filtr nic nechytí). Workflow ji předá z proměnné repa `COOP_LINK_HOST`.
4. Proměnná repa `COOP_LINK_HOST` (jen hostitel, bez `https://`): appka pak sdílí `https://<host>/m/<kód>`.

## Oznámení (K10)

Jen pozvánky a výsledky výzev, jen se souhlasem. Kód je připravený za přepínačem: `--dart-define=COOP_PUSH=true`
zapne souhlas (`metropole:coopPush`) a volání poskytovatele (`app/lib/coop/coop_notify.dart`, výchozí poskytovatel
nedělá nic). Skutečné doručení, když appka neběží, potřebuje věci mimo repo, proto zatím vypnuto:

- APNs klíč (.p8) v Apple Developer, capability **Push Notifications** u App ID (a nový profil).
- Firebase Cloud Messaging v projektu pro appky (`google-services.json` / `GoogleService-Info.plist` už
  nejen pro App Distribution) a plugin `firebase_messaging` v appce.
- Odesílatel na serveru `server/coop` (token zařízení v novém poli protokolu, specs/coop.md v8) – změna
  sdílené vrstvy, kterou S6 zatím nedělá.

Pozvánka v popředí se ukazuje jako karta ve hře; s `COOP_PUSH` a souhlasem jde poskytovateli i pozvánka,
která přijde, když je appka na pozadí (spojení ještě běží).

## Dotazníky storů

Text pro App Store Connect a Google Play Console, podle zásad `web/public/privacy.html` (stav po S6).

### App Store – App Privacy („nutrition labels“)

- **Data Used to Track You:** žádná.
- **Data Linked to You:** žádná (účty nejsou; ID je náhodné a k osobě se nedá připojit).
- **Data Not Linked to You:**
  - *Identifiers → User ID*: náhodné anonymní ID zařízení (App Functionality).
  - *User Content → Other User Content*: vylosované jméno ze seznamu slov, šablony signálů a cedulek,
    výsledky miniher (App Functionality). Volný text ani fotky na server nejdou.
  - *Usage Data → Product Interaction*: poloha auta **ve hře** a stav (jede, stojí, hraje) pro ostatní
    hráče, stopy jízdy ve hře 72 h (App Functionality). Skutečná poloha zařízení se nesbírá.
- *Location*: **ne** (poloha ve hře není poloha zařízení).
- *Contact Info, Health, Financial, Contacts, Browsing History, Search History, Diagnostics*: ne.

### Google Play – Data safety

- Sbírá appka data? **Ano**. Sdílí je s třetími stranami? **Ne** (Cloudflare jen přenáší spojení).
- Šifrováno při přenosu: **ano** (wss). Lze požádat o smazání: **ano** (vypnout Spolu; profil zmizí rok po
  posledním připojení; výmaz na žádost e-mailem ze zásad).
- Typy: *App info and performance*: ne. *App activity → Other actions*: poloha auta ve hře, signály ze
  šablon, výsledky miniher, cedulky (funkce aplikace, volitelné – vypínač Spolu). *Device or other IDs*:
  náhodné ID (funkce aplikace). *Location*: ne. *Personal info*: ne.

### Hodnocení obsahu (IARC / Apple Age Rating)

- Interakce mezi uživateli: **ano, omezená** – hráči se vidí a posílají si hotové šablony; žádný volný
  chat, hlas, fotky ani vlastní jména. Blokování a ztlumení jsou ve hře (karta hráče, Nastavení).
- Sdílení polohy uživatele: **ne** (poloha ve hře). Nákupy: ne. Hra není pro děti (K7).
- Apple 1.2 (User-Generated Content): obsah od hráčů jsou jen šablony; blokování je; nahlášení: e-mail
  v zásadách. Pokud recenze bude chtít tlačítko „Nahlásit“, patří do karty hráče (nová šablona, sdílená vrstva).
