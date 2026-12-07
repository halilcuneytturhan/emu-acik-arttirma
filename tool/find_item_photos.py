"""Seçeneklere Wikimedia Commons görseli önerir (tool/item_photos.json'a ekler).

  python tool/find_item_photos.py            # güvenli kategorilerde eksikleri ara
  python tool/fetch_item_photos.py           # lisansı doğrula ve indir
  python tool/build_catalog.py               # kataloğa bağla

Her seçenek için önce Türkçe, bulunamazsa İngilizce Vikipedi'de arar ve
maddenin *serbest lisanslı* ana görselini (pageimages, pilicense=free) alır.
Bulunan madde adı tool/photo_matches.json'a yazılır: yanlış eşleşmeler elle
gözden geçirilip item_photos.json'dan çıkarılır.

Yalnızca telif / kişilik hakkı / marka riski düşük kategoriler aranır
(hayvanlar, yemekler, yerler, icatlar). Kurgusal karakterler, gerçek kişiler
ve markalar bilerek dışarıda bırakılır.
"""
import json
import re
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIST = ROOT / "tool" / "item_photos.json"
MATCHES = ROOT / "tool" / "photo_matches.json"
UA = "EmuAcikArtirmaPhotoFetcher/1.0 (educational game asset pipeline)"

SAFE = [
    "strongest_animals", "dangerous_animals", "fastest_animals", "sea_rulers", "sky_rulers",
    "cute_animals", "dinosaurs", "turkish_cuisine", "world_cuisine", "desserts", "street_food",
    "breakfast", "world_tour", "turkey_tour", "iconic_places", "inventions",
    "island_bag", "medieval_army", "city_building", "dream_house", "game_room", "tech_basket", "holiday_plan",
]


def get(url, tries=6):
    for i in range(tries):
        try:
            return json.loads(urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": UA}), timeout=40).read())
        except urllib.error.HTTPError as e:
            if e.code != 429 or i == tries - 1:
                raise
            time.sleep(10 * (i + 1))


def lookup(lang, name):
    api = f"https://{lang}.wikipedia.org/w/api.php?"
    q = urllib.parse.urlencode(dict(
        action="query", format="json", formatversion="2", generator="search", gsrsearch=name,
        gsrlimit="1", gsrnamespace="0", prop="pageimages", piprop="name", pilicense="free", redirects="1"))
    pages = get(api + q).get("query", {}).get("pages", [])
    if not pages:
        return None
    p = pages[0]
    img = p.get("pageimage")
    if not img or not re.search(r"\.(jpe?g|png)$", img, re.I):
        return None
    return {"wiki": f"{lang}:{p['title']}", "file": "File:" + img}


def main():
    cat = json.loads((ROOT / "assets" / "data" / "catalog.json").read_text(encoding="utf-8"))
    wanted = json.loads(LIST.read_text(encoding="utf-8"))
    have = {w["item"] for w in wanted}
    matches = json.loads(MATCHES.read_text(encoding="utf-8")) if MATCHES.exists() else {}
    for c in cat["categories"]:
        if c["id"] not in SAFE:
            continue
        for it in c["items"]:
            iid = it["id"]
            if iid in have or iid in matches:
                continue
            name = re.sub(r"\s*\(.*?\)", "", it["name"]).strip()
            hit = None
            try:
                hit = lookup("tr", name) or lookup("en", name)
            except Exception as e:
                print(f"[{iid}] HATA {e}")
            matches[iid] = hit or {}
            if hit:
                wanted.append({"item": iid, "file": hit["file"]})
                have.add(iid)
            print(f"[{iid}] {name} -> {hit['wiki'] + ' | ' + hit['file'] if hit else 'yok'}")
            MATCHES.write_text(json.dumps(matches, ensure_ascii=False, indent=1), encoding="utf-8")
            LIST.write_text(json.dumps(wanted, ensure_ascii=False, indent=1), encoding="utf-8")
            time.sleep(0.4)


if __name__ == "__main__":
    main()
