"""Fotoğrafı olmayan gerçek seçenekler (sporcular, hayvanlar, yemekler, yerler...)
için Wikidata'da P18 görseli arar ve tool/item_photos.json'a ekler.
Kurgusal karakterler, oyunlar ve soyut seçenekler atlanır.
  python3 tool/find_missing_photos.py && python3 tool/fetch_item_photos.py
"""
import json, re, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
UA = "EmuAcikArtirmaPhotoFetcher/1.0 (educational game asset pipeline)"
API = "https://www.wikidata.org/w/api.php?"
PEOPLE_GROUPS = {"Futbol ve Spor"}
PEOPLE = {"scientists", "concert_lineup"}
THINGS = {"strongest_animals", "dangerous_animals", "fastest_animals", "sea_rulers", "sky_rulers", "cute_animals",
          "dinosaurs", "insect_army", "pets", "turkish_cuisine", "world_cuisine", "desserts", "street_food",
          "breakfast", "fruits", "drinks", "world_tour", "turkey_tour", "iconic_places", "turkey_cities",
          "solar_system", "inventions", "dream_garage", "classic_cars", "all_terrain", "home_appliances",
          "recipe_burger", "recipe_durum", "recipe_pasta", "recipe_toast", "recipe_waffle"}
BAD = re.compile(r"film|album|song|single|band|video game|novel|episode|television|series|magazine|company|"
                 r"brand|family name|given name|disambiguation|asteroid|ship|book|painting|play by|character", re.I)


def get(params):
    url = API + urllib.parse.urlencode({**params, "format": "json"})
    for i in range(10):
        try:
            return json.loads(urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": UA}), timeout=60).read())
        except urllib.error.HTTPError as e:
            if e.code != 429:
                return {}
            time.sleep(int(e.headers.get("Retry-After") or 30) + 2)
        except Exception:  # noqa: BLE001
            time.sleep(20)
    return {}


def main():
    cat = json.loads((ROOT / "assets/data/catalog.json").read_text(encoding="utf-8"))
    en = json.loads((ROOT / "assets/data/catalog_en.json").read_text(encoding="utf-8"))
    lst_path = ROOT / "tool/item_photos.json"
    lst = json.loads(lst_path.read_text(encoding="utf-8"))
    have = {w["item"] for w in lst}
    for c in cat["categories"]:
        person = c["group"] in PEOPLE_GROUPS or c["id"] in PEOPLE
        if c["group"] in PEOPLE_GROUPS and c["id"] in {"olympic_sports", "football_clubs", "national_teams"}:
            person = False
        if not person and c["id"] not in THINGS and c["id"] not in {"olympic_sports"}:
            continue
        for it in c["items"]:
            iid = it["id"]
            if "image" in it or iid in have:
                continue
            name = (en.get(iid) or [""])[0] or it["name"]
            q = re.sub(r"\s*\(.*?\)", "", name).strip()
            hits = get(dict(action="wbsearchentities", search=q, language="en", limit=6, type="item")).get("search", [])
            ids = [h["id"] for h in hits]
            if not ids:
                print("yok:", iid, q); continue
            ents = get(dict(action="wbgetentities", ids="|".join(ids), props="claims|descriptions", languages="en")).get("entities", {})
            pick = None
            for qid in ids:
                e = ents.get(qid, {})
                cl = e.get("claims", {})
                if "P18" not in cl:
                    continue
                human = any(s["mainsnak"].get("datavalue", {}).get("value", {}).get("id") == "Q5" for s in cl.get("P31", []))
                desc = e.get("descriptions", {}).get("en", {}).get("value", "")
                if person != human or (not person and BAD.search(desc)):
                    continue
                pick = (cl["P18"][0]["mainsnak"]["datavalue"]["value"], desc); break
            if not pick:
                print("bulunamadı:", iid, q); continue
            lst.append({"item": iid, "file": "File:" + pick[0]})
            have.add(iid)
            lst_path.write_text(json.dumps(lst, ensure_ascii=False, indent=1), encoding="utf-8")
            print("OK", iid, "|", pick[1][:60])
            time.sleep(1.5)


if __name__ == "__main__":
    main()
