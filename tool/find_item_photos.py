"""Fotoğrafı olmayan seçenekler için Wikidata'dan aday görsel bulur.

  python3 tool/find_item_photos.py [kategori ...]
Çıktı: tool/item_photo_candidates.json  ({"<öğe kimliği>": {"file": "File:...", "qid": "Q..", "desc": ".."}})

Aynı ada (tr/en etiket ya da diğer ad) sahip varlıklardan görseli (P18) olan
ve en çok vikide maddesi bulunan seçilir. Adaylar elle (temas sayfasıyla)
gözden geçirilip tool/item_photos.json'a eklenir; lisans indirirken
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
OUT = ROOT / "tool" / "item_photo_candidates.json"


def sparql(q):
    url = "https://query.wikidata.org/sparql?" + urllib.parse.urlencode({"query": q, "format": "json"})
    for i in range(6):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA, "Accept": "application/sparql-results+json"})
            return json.loads(urllib.request.urlopen(req, timeout=90).read())["results"]["bindings"]
        except Exception as e:  # noqa: BLE001
            print("  tekrar:", e)
            time.sleep(10 * (i + 1))
    return []


def clean(name):
    return re.sub(r"\s*\(.*?\)", "", name).strip()


def main():
    cat = json.loads((ROOT / "assets/data/catalog.json").read_text(encoding="utf-8"))
    only = set(sys.argv[1:])
    cands = json.loads(OUT.read_text(encoding="utf-8")) if OUT.exists() else {}
    todo = [(c["id"], it) for c in cat["categories"] if not only or c["id"] in only
            for it in c["items"] if "image" not in it and it["id"] not in cands]
    print(len(todo), "seçenek aranacak")
    for i in range(0, len(todo), 40):
        batch = todo[i:i + 40]
        labels = {}
        for _, it in batch:
            labels.setdefault(clean(it["name"]), []).append(it["id"])
        vals = " ".join(f'"{n.replace(chr(34), "")}"@{lang}' for n in labels for lang in ("tr", "en"))
        q = f"""SELECT ?l ?item ?img ?links ?d WHERE {{
  VALUES ?l {{ {vals} }}
  {{ ?item rdfs:label ?l }} UNION {{ ?item skos:altLabel ?l }}
  ?item wdt:P18 ?img ; wikibase:sitelinks ?links .
  OPTIONAL {{ ?item schema:description ?d FILTER(lang(?d)="en") }}
}}"""
        best = {}
        for r in sparql(q):
            n = r["l"]["value"]
            links = int(r["links"]["value"])
            if n not in best or links > best[n][0]:
                f = urllib.parse.unquote(r["img"]["value"].rsplit("/", 1)[1])
                best[n] = (links, dict(file="File:" + f, qid=r["item"]["value"].rsplit("/", 1)[1],
                                       desc=r.get("d", {}).get("value", "")))
        for n, ids in labels.items():
            for iid in ids:
                if n in best:
                    cands[iid] = best[n][1]
        OUT.write_text(json.dumps(cands, ensure_ascii=False, indent=1), encoding="utf-8")
        print(f"{i + len(batch)}/{len(todo)} · aday: {len(cands)}")
        time.sleep(2)


if __name__ == "__main__":
    main()
