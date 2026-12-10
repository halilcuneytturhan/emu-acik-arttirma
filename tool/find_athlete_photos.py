"""Fotoğrafı olmayan sporcu / teknik direktör seçenekleri için Wikidata'dan görsel bulur.

  python tool/find_athlete_photos.py [kategori ...]

Yalnızca "Futbol ve Spor" grubundaki kategorilere bakar. Ad (tr/en etiket ya da
diğer ad) eşleşen, insan (Q5) olan ve mesleği sporcu alt sınıfı olan
varlıklardan görseli (P18) olup en çok vikide maddesi bulunan seçilir.
Bulunanlar doğrudan tool/item_photos.json'a eklenir; lisans indirme sırasında
tool/fetch_item_photos.py tarafından ayrıca doğrulanır.
"""
import json
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
UA = "EmuAcikArtirmaPhotoFetcher/1.0 (educational game asset pipeline)"
LIST = ROOT / "tool" / "item_photos.json"
# sporcu (Q2066131) ya da teknik direktör / antrenör (Q41583)
OCC = "wd:Q2066131 wd:Q41583"
FB = "Q2736"
COMBAT = "Q32112 Q114466 Q42486 Q11420 Q36389 Q216048 Q11419 Q38559"
# kategori -> spor dalı kökleri (P641, alt sınıflar dahil). Eşleşmeyen aday alınmaz.
SPORT = {
    "superlig_best": FB, "superlig_legends": FB, "world_best": FB, "football_legends": FB,
    "future_stars": FB, "top_scorers": FB, "goalkeepers": FB, "coaches": FB,
    "basketball_stars": "Q5372", "tennis_stars": "Q847",
    "motorsport_stars": "Q5367 Q1968 Q186471 Q3301003 Q2367210",
    "combat_stars": COMBAT, "boxing_stars": "Q32112", "mma_stars": "Q114466 Q32112 Q42486 Q11420",
    "wrestling_stars": "Q42486", "judo_stars": "Q11420", "taekwondo_stars": "Q36389",
    "athletics_stars": "Q542", "swimming_stars": "Q31920", "volleyball_stars": "Q1734 Q4543",
    "fencing_stars": "Q12100", "weightlifting_stars": "Q83368 Q1336316", "gymnastics_stars": "Q43450",
    "hockey_stars": "Q41466 Q1455", "handball_stars": "Q8418", "waterpolo_stars": "Q7707",
    "ski_stars": "Q7718 Q191051 Q203236 Q186222 Q216613 Q1080003", "skating_stars": "Q192431 Q38108 Q1069220 Q64519",
    "archery_stars": "Q108429", "cycling_stars": "Q53121 Q3609 Q520611 Q215184", "rowing_stars": "Q159354",
    "curling_stars": "Q136851",
}


def sparql(q):
    url = "https://query.wikidata.org/sparql"
    data = urllib.parse.urlencode({"query": q, "format": "json"}).encode()
    for i in range(6):
        try:
            req = urllib.request.Request(url, data=data, headers={
                "User-Agent": UA, "Accept": "application/sparql-results+json"})
            return json.loads(urllib.request.urlopen(req, timeout=90).read())["results"]["bindings"]
        except Exception as e:  # noqa: BLE001
            print("  tekrar:", e)
            time.sleep(30 * (i + 1))
    return []


def clean(name):
    return re.sub(r"\s*\(.*?\)", "", name).strip()


def main():
    cat = json.loads((ROOT / "assets/data/catalog.json").read_text(encoding="utf-8"))
    only = set(sys.argv[1:])
    wanted = json.loads(LIST.read_text(encoding="utf-8"))
    have = {w["item"] for w in wanted}
    todo = [(c["id"], it) for c in cat["categories"] if c["group"] == "Futbol ve Spor" and (not only or c["id"] in only)
            for it in c["items"] if "image" not in it and it["id"] not in have]
    print(len(todo), "seçenek aranacak")
    found = 0
    groups = {}
    for cid, it in todo:
        groups.setdefault(cid, []).append(it)
    work = [(cid, its[j:j + 30]) for cid, its in groups.items() for j in range(0, len(its), 30)]
    n_done = 0
    for cid, batch in work:
        roots = " ".join("wd:" + x for x in SPORT.get(cid, FB).split())
        labels = {}
        for it in batch:
            labels.setdefault(clean(it["name"]), []).append(it["id"])
        vals = " ".join(f'"{n.replace(chr(34), "")}"@{lang}' for n in labels for lang in ("tr", "en"))
        q = f"""SELECT ?l ?item ?img ?links WHERE {{
  VALUES ?l {{ {vals} }}
  {{ ?item rdfs:label ?l }} UNION {{ ?item skos:altLabel ?l }}
  ?item wdt:P31 wd:Q5 ; wdt:P18 ?img ; wikibase:sitelinks ?links .
  FILTER EXISTS {{ ?item wdt:P106/wdt:P279* ?o . VALUES ?o {{ {OCC} }} }}
  FILTER EXISTS {{ ?item wdt:P641/wdt:P279* ?sp . VALUES ?sp {{ {roots} }} }}
}}"""
        best = {}
        for r in sparql(q):
            n = r["l"]["value"]
            links = int(r["links"]["value"])
            if n not in best or links > best[n][0]:
                f = urllib.parse.unquote(r["img"]["value"].rsplit("/", 1)[1])
                best[n] = (links, "File:" + f)
        for n, ids in labels.items():
            if n in best:
                for iid in ids:
                    wanted.append({"item": iid, "file": best[n][1]})
                    found += 1
        LIST.write_text(json.dumps(wanted, ensure_ascii=False, indent=1), encoding="utf-8")
        n_done += len(batch)
        print(f"{cid}: {n_done}/{len(todo)} · bulunan: {found}", flush=True)
        time.sleep(5)


if __name__ == "__main__":
    main()
