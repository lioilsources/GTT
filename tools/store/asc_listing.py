"""App Store listing of Metropole from store/appstore.json (docs/store-listing.md "App Store").

    python3 -I tools/store/asc_listing.py 0.8.0            # print what would change
    python3 -I tools/store/asc_listing.py 0.8.0 --apply    # write it

Sets the version in preparation to <version> with the build of that version, its texts (cs and
en-US), subtitle and privacy URL, categories, age rating, copyright, content rights and the review
notes. The review contact is private and comes only from the environment (REVIEW_FIRST_NAME,
REVIEW_LAST_NAME, REVIEW_EMAIL, REVIEW_PHONE); without it the contact is left as it is.
Screenshots and App Privacy are not here. Nothing is submitted for review.

Needs a key with the App Manager role, same environment as asc_city_products.py.
"""
import argparse
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asc_city_products as a  # noqa: E402

DRY = True


def write(method, path, body, what):
    print(("would " if DRY else "") + what)
    if not DRY:
        return a.call(method, path, body)


def main():
    global DRY
    ap = argparse.ArgumentParser()
    ap.add_argument("version")
    ap.add_argument("--apply", action="store_true")
    args = ap.parse_args()
    DRY = not args.apply
    cfg = json.load(open("store/appstore.json", encoding="utf-8"))
    a.TOKEN = a.token()
    app = a.call("GET", f"/v1/apps?filter[bundleId]={a.BUNDLE}")["data"][0]

    versions = a.call("GET", f"/v1/apps/{app['id']}/appStoreVersions?filter[platform]=IOS"
                             "&filter[appStoreState]=PREPARE_FOR_SUBMISSION,DEVELOPER_REJECTED,REJECTED")["data"]
    if not versions:
        sys.exit("no version in preparation")
    ver = versions[0]
    builds = a.call("GET", f"/v1/builds?filter[app]={app['id']}&filter[preReleaseVersion.version]={args.version}"
                           "&filter[processingState]=VALID&sort=-uploadedDate&limit=1")["data"]
    if not builds:
        sys.exit(f"no valid build {args.version}")
    write("PATCH", f"/v1/appStoreVersions/{ver['id']}", {"data": {
        "type": "appStoreVersions", "id": ver["id"],
        "attributes": {"versionString": args.version, "copyright": cfg["copyright"]},
        "relationships": {"build": {"data": {"type": "builds", "id": builds[0]["id"]}}}}},
        f"version {ver['attributes']['versionString']} -> {args.version}, build {builds[0]['attributes']['version']}")

    info = next(i for i in a.call("GET", f"/v1/apps/{app['id']}/appInfos")["data"]
                if i["attributes"]["state"] != "READY_FOR_DISTRIBUTION")
    have = {l["attributes"]["locale"]: l for l in
            a.call("GET", f"/v1/appInfos/{info['id']}/appInfoLocalizations")["data"]}
    for loc, t in cfg["locales"].items():
        attrs = {"subtitle": t["subtitle"], "privacyPolicyUrl": cfg["privacyPolicyUrl"]}
        if "name" in t:
            attrs["name"] = t["name"]
        if loc in have:
            write("PATCH", f"/v1/appInfoLocalizations/{have[loc]['id']}", {"data": {
                "type": "appInfoLocalizations", "id": have[loc]["id"], "attributes": attrs}}, f"subtitle {loc}")
        else:
            write("POST", "/v1/appInfoLocalizations", {"data": {
                "type": "appInfoLocalizations", "attributes": {"locale": loc, "name": t.get("name", app["attributes"]["name"]), **attrs},
                "relationships": {"appInfo": {"data": {"type": "appInfos", "id": info["id"]}}}}}, f"name and subtitle {loc}")
    have = {l["attributes"]["locale"]: l for l in
            a.call("GET", f"/v1/appStoreVersions/{ver['id']}/appStoreVersionLocalizations")["data"]}
    for loc, t in cfg["locales"].items():
        attrs = {"description": t["description"], "keywords": t["keywords"], "promotionalText": t["promotionalText"],
                 "supportUrl": cfg["supportUrl"], "marketingUrl": cfg["marketingUrl"]}
        if loc in have:
            write("PATCH", f"/v1/appStoreVersionLocalizations/{have[loc]['id']}", {"data": {
                "type": "appStoreVersionLocalizations", "id": have[loc]["id"], "attributes": attrs}}, f"texts {loc}")
        else:
            write("POST", "/v1/appStoreVersionLocalizations", {"data": {
                "type": "appStoreVersionLocalizations", "attributes": {"locale": loc, **attrs},
                "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": ver["id"]}}}}},
                f"new locale {loc} with texts")

    cat = lambda c: {"data": {"type": "appCategories", "id": c}}
    write("PATCH", f"/v1/appInfos/{info['id']}", {"data": {"type": "appInfos", "id": info["id"], "relationships": {
        "primaryCategory": cat(cfg["category"]), "primarySubcategoryOne": cat(cfg["subcategories"][0]),
        "primarySubcategoryTwo": cat(cfg["subcategories"][1])}}},
        f"category {cfg['category']} ({', '.join(cfg['subcategories'])})")
    age = a.call("GET", f"/v1/appInfos/{info['id']}/ageRatingDeclaration")["data"]
    write("PATCH", f"/v1/ageRatingDeclarations/{age['id']}", {"data": {
        "type": "ageRatingDeclarations", "id": age["id"], "attributes": cfg["ageRating"]}}, "age rating")
    write("PATCH", f"/v1/apps/{app['id']}", {"data": {"type": "apps", "id": app["id"], "attributes": {
        "contentRightsDeclaration": "USES_THIRD_PARTY_CONTENT"}}}, "content rights: third-party content (OpenStreetMap)")

    review = {"notes": cfg["reviewNotes"], "demoAccountRequired": False}
    contact = {k: os.environ.get(e) for k, e in [("contactFirstName", "REVIEW_FIRST_NAME"),
               ("contactLastName", "REVIEW_LAST_NAME"), ("contactEmail", "REVIEW_EMAIL"), ("contactPhone", "REVIEW_PHONE")]}
    if all(contact.values()):
        review.update(contact)
    else:
        print("review contact not in the environment, left as it is")
    cur = a.call("GET", f"/v1/appStoreVersions/{ver['id']}/appStoreReviewDetail", ok404=True)
    if cur and cur.get("data"):
        write("PATCH", f"/v1/appStoreReviewDetails/{cur['data']['id']}", {"data": {
            "type": "appStoreReviewDetails", "id": cur["data"]["id"], "attributes": review}}, "review notes")
    else:
        write("POST", "/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": review,
              "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": ver["id"]}}}}},
              "review notes (new)")


if __name__ == "__main__":
    main()
