#!/usr/bin/env python3
"""Creates the city products in Google Play (docs/city-purchases.md).

One-time products through the Play Developer API (monetization.onetimeproducts): listings
en-US and cs-CZ, one buy option (legacy compatible, so Billing Library purchases see it)
priced from 0.99 USD in every region Play converts to, new regions included, then activated.
Idempotent: an existing product keeps its prices and listings; only an inactive buy option
is activated. --dry-run only reads.

Needs PLAY_KEY_FILE (service account JSON with access to the app in Play Console) in the
environment. Run locally, not in CI. Play accepts products only once the merchant profile
is set up and an AAB with the billing library has been uploaded.
"""
import argparse, base64, json, os, subprocess, sys, tempfile, time, urllib.error, urllib.parse, urllib.request

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asc_city_products import NAMES, PRICE_USD, config  # noqa: E402  (same cities, names, price)

API = "https://androidpublisher.googleapis.com/androidpublisher/v3/applications"
PACKAGE = "com.ol1n.metropole"
OPTION = "buy"
TOKEN = None


def token():
    sa = json.load(open(os.environ["PLAY_KEY_FILE"]))
    b = lambda x: base64.urlsafe_b64encode(x).rstrip(b"=")
    now = int(time.time())
    h = b(json.dumps({"alg": "RS256", "typ": "JWT"}).encode())
    c = b(json.dumps({"iss": sa["client_email"], "scope": "https://www.googleapis.com/auth/androidpublisher",
                      "aud": sa["token_uri"], "iat": now, "exp": now + 1800}).encode())
    with tempfile.NamedTemporaryFile("w", suffix=".pem") as f:  # mode 600, removed on close
        f.write(sa["private_key"])
        f.flush()
        sig = subprocess.run(["openssl", "dgst", "-sha256", "-sign", f.name], input=h + b"." + c,
                             capture_output=True, check=True).stdout
    jwt = (h + b"." + c + b"." + b(sig)).decode()
    body = urllib.parse.urlencode({"grant_type": "urn:ietf:params:oauth:grant-type:jwt-bearer", "assertion": jwt}).encode()
    with urllib.request.urlopen(urllib.request.Request(sa["token_uri"], data=body)) as r:
        return json.load(r)["access_token"]


def call(method, path, body=None, ok404=False):
    req = urllib.request.Request(API + path, method=method, data=None if body is None else json.dumps(body).encode(),
                                 headers={"Authorization": "Bearer " + TOKEN, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        if ok404 and e.code == 404:
            return None
        sys.exit(f"::error::{method} {path}: {e.code} {e.read().decode()[:2000]}")


def money(currency, amount):
    units, _, frac = amount.partition(".")
    return {"currencyCode": currency, "units": units or "0", "nanos": int((frac + "000000000")[:9])}


def existing():
    out, page = {}, ""
    while True:
        r = call("GET", f"/{PACKAGE}/oneTimeProducts?pageSize=100" + (f"&pageToken={page}" if page else ""))
        for p in r.get("oneTimeProducts", []):
            out[p["productId"]] = p
        page = r.get("nextPageToken")
        if not page:
            return out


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
    have = existing()

    conv = call("POST", f"/{PACKAGE}/pricing:convertRegionPrices", {"price": money("USD", PRICE_USD)})
    version = conv["regionVersion"]["version"]
    other = conv["convertedOtherRegionsPrice"]
    regions = [{"regionCode": code, "price": p["price"], "availability": "AVAILABLE"}
               for code, p in sorted(conv["convertedRegionPrices"].items())]

    activate = []
    for city in cities:
        pid, (en, cs) = prefix + city, NAMES[city]
        p = have.get(pid)
        if p is None:
            print(f"{pid}: create, {PRICE_USD} USD in {len(regions)} regions and new ones")
            print(f"  en-US: {en} / Drive the streets of {en}.")
            print(f"  cs-CZ: {cs} / Město {cs} ke stažení do hry.")
            if dry:
                continue
            p = call("PATCH", f"/{PACKAGE}/oneTimeProducts/{pid}?allowMissing=true&updateMask=listings,purchaseOptions"
                     f"&regionsVersion.version={urllib.parse.quote(version, safe='')}", {
                "packageName": PACKAGE, "productId": pid,
                "listings": [
                    {"languageCode": "en-US", "title": en, "description": f"Drive the streets of {en}."},
                    {"languageCode": "cs-CZ", "title": cs, "description": f"Město {cs} ke stažení do hry."},
                ],
                "purchaseOptions": [{
                    "purchaseOptionId": OPTION,
                    "buyOption": {"legacyCompatible": True},
                    "regionalPricingAndAvailabilityConfigs": regions,
                    "newRegionsConfig": {"usdPrice": other["usdPrice"], "eurPrice": other["eurPrice"],
                                         "availability": "AVAILABLE"},
                }],
            })
        states = {o["purchaseOptionId"]: o.get("state") for o in p.get("purchaseOptions", [])}
        if p is have.get(pid):
            print(f"{pid}: exists, options {states}")
        if states.get(OPTION) != "ACTIVE":
            activate.append(pid)

    if activate:
        print(f"activate {OPTION} of {len(activate)} products")
        if not dry:
            call("POST", f"/{PACKAGE}/oneTimeProducts/-/purchaseOptions:batchUpdateStates", {"requests": [
                {"activatePurchaseOptionRequest": {"packageName": PACKAGE, "productId": pid, "purchaseOptionId": OPTION}}
                for pid in activate]})
    print("done")


if __name__ == "__main__":
    main()
