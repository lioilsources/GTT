#!/usr/bin/env python3
"""Creates the city products in App Store Connect (docs/city-purchases.md).

Run locally with an App Store Connect API key of role App Manager; the release key (Developer)
can create products but not their localizations, prices or availability (403).
Idempotent: what exists is kept, what is missing is added. --dry-run only reads.
Needs API_KEY_ID, API_ISSUER_ID and API_KEY_FILE (the .p8) in the environment.
"""
import argparse, base64, json, os, re, subprocess, sys, time, urllib.error, urllib.parse, urllib.request

API = "https://api.appstoreconnect.apple.com"
BUNDLE = "com.ol1n.metropole"
PRICE_USD = "0.99"
# Store names per city (localization name max 30 chars, description max 45).
NAMES = {
    "tokyo": ("Tokyo", "Tokio"), "moscow": ("Moscow", "Moskva"), "istanbul": ("Istanbul", "Istanbul"),
    "rio": ("Rio de Janeiro", "Rio de Janeiro"), "hongkong": ("Hong Kong", "Hongkong"), "havana": ("Havana", "Havana"),
    "paris": ("Paris", "Paříž"), "london": ("London", "Londýn"), "berlin": ("Berlin", "Berlín"),
    "rome": ("Rome", "Řím"), "tehran": ("Tehran", "Teherán"), "jakarta": ("Jakarta", "Jakarta"),
    "buenosaires": ("Buenos Aires", "Buenos Aires"),
    "mumbai": ("Mumbai", "Bombaj"), "mexicocity": ("Mexico City", "Mexico City"), "miami": ("Miami", "Miami"),
    "sydney": ("Sydney", "Sydney"), "seoul": ("Seoul", "Soul"), "cairo": ("Cairo", "Káhira"),
    "bangkok": ("Bangkok", "Bangkok"),
}


def token():
    kid, iss, key = os.environ["API_KEY_ID"], os.environ["API_ISSUER_ID"], os.environ["API_KEY_FILE"]
    b = lambda x: base64.urlsafe_b64encode(x).rstrip(b"=")
    h = b(json.dumps({"alg": "ES256", "kid": kid, "typ": "JWT"}).encode())
    now = int(time.time())
    c = b(json.dumps({"iss": iss, "iat": now, "exp": now + 1200, "aud": "appstoreconnect-v1"}).encode())
    der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key], input=h + b"." + c, capture_output=True, check=True).stdout
    i, sig = (2 if der[1] < 0x80 else 3), b""
    for _ in range(2):  # DER ECDSA signature -> raw r||s
        n = der[i + 1]
        sig += der[i + 2:i + 2 + n].lstrip(b"\0").rjust(32, b"\0")
        i += 2 + n
    return (h + b"." + c + b"." + b(sig)).decode()


TOKEN = None


def call(method, path, body=None, ok404=False, retry=True):
    global TOKEN
    url = path if path.startswith("http") else API + path
    req = urllib.request.Request(url, method=method, data=None if body is None else json.dumps(body).encode(),
                                 headers={"Authorization": "Bearer " + TOKEN, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        if ok404 and e.code == 404:
            return None
        if e.code == 401 and retry:  # App Store Connect now and then refuses a fresh token
            time.sleep(2)
            TOKEN = token()
            return call(method, path, body, ok404, False)
        sys.exit(f"::error::{method} {path}: {e.code} {e.read().decode()[:2000]}")


def all_pages(path):
    out, nxt = [], path
    while nxt:
        r = call("GET", nxt)
        out += r["data"]
        nxt = r.get("links", {}).get("next")
    return out


def config():
    text = open("metro.yaml").read()
    grab = lambda k: re.search(rf"^{k}:\s*(.+)$", text, re.M).group(1).strip()
    lst = lambda k: [s.strip() for s in grab(k).strip("[]").split(",")]
    free = set(lst("free_cities"))
    return grab("city_product_prefix"), [c for c in lst("bundle_cities") if c not in free]


def main():
    global TOKEN
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    dry = ap.parse_args().dry_run
    prefix, cities = config()
    missing = [c for c in cities if c not in NAMES]
    if missing:
        sys.exit(f"::error::no store names for {missing}")
    TOKEN = token()
    app = call("GET", "/v1/apps?filter[bundleId]=" + urllib.parse.quote(BUNDLE))["data"][0]["id"]
    have = {p["attributes"]["productId"]: p for p in all_pages(f"/v1/apps/{app}/inAppPurchasesV2?limit=200")}
    territories = None
    for city in cities:
        pid, (en, cs) = prefix + city, NAMES[city]
        p = have.get(pid)
        if p is None:
            print(f"{pid}: create")
            if dry:
                continue
            p = call("POST", "/v2/inAppPurchases", {"data": {"type": "inAppPurchases", "attributes": {
                "name": f"City {en}", "productId": pid, "inAppPurchaseType": "NON_CONSUMABLE",
            }, "relationships": {"app": {"data": {"type": "apps", "id": app}}}}})["data"]
        else:
            print(f"{pid}: exists ({p['attributes'].get('state')})")
        iid = p["id"]

        locs = {l["attributes"]["locale"] for l in call("GET", f"/v2/inAppPurchases/{iid}/inAppPurchaseLocalizations")["data"]}
        for locale, name, desc in (("en-US", en, f"Drive the streets of {en}."), ("cs", cs, f"Město {cs} ke stažení do hry.")):
            if locale in locs:
                continue
            print(f"  localization {locale}: {name} / {desc}")
            if not dry:
                call("POST", "/v1/inAppPurchaseLocalizations", {"data": {"type": "inAppPurchaseLocalizations",
                     "attributes": {"locale": locale, "name": name, "description": desc},
                     "relationships": {"inAppPurchaseV2": {"data": {"type": "inAppPurchases", "id": iid}}}}})

        prices = call("GET", f"/v1/inAppPurchasePriceSchedules/{iid}/manualPrices?limit=5", ok404=True)
        if not prices or not prices["data"]:
            point = next((pp for pp in all_pages(f"/v2/inAppPurchases/{iid}/pricePoints?filter[territory]=USA&limit=200")
                          if pp["attributes"]["customerPrice"] == PRICE_USD), None)
            if point is None:
                sys.exit(f"::error::{pid}: no USD {PRICE_USD} price point")
            print(f"  price {PRICE_USD} USD (other territories follow the US price)")
            if not dry:
                call("POST", "/v1/inAppPurchasePriceSchedules", {"data": {"type": "inAppPurchasePriceSchedules", "relationships": {
                    "inAppPurchase": {"data": {"type": "inAppPurchases", "id": iid}},
                    "baseTerritory": {"data": {"type": "territories", "id": "USA"}},
                    "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${price}"}]}}},
                    "included": [{"type": "inAppPurchasePrices", "id": "${price}", "attributes": {"startDate": None},
                                  "relationships": {"inAppPurchasePricePoint": {"data": {"type": "inAppPurchasePricePoints", "id": point["id"]}}}}]})

        if call("GET", f"/v2/inAppPurchases/{iid}/inAppPurchaseAvailability", ok404=True) is None:
            territories = territories or [t["id"] for t in all_pages("/v1/territories?limit=200")]
            print(f"  available in {len(territories)} territories and new ones")
            if not dry:
                call("POST", "/v1/inAppPurchaseAvailabilities", {"data": {"type": "inAppPurchaseAvailabilities",
                     "attributes": {"availableInNewTerritories": True}, "relationships": {
                         "inAppPurchase": {"data": {"type": "inAppPurchases", "id": iid}},
                         "availableTerritories": {"data": [{"type": "territories", "id": t} for t in territories]}}}})
    print("dry run, nothing changed" if dry else "done")


if __name__ == "__main__":
    main()
