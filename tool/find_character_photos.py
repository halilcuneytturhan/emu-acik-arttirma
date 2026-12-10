"""Fotoğrafı olmayan kurgu karakter seçenekleri için Wikidata'dan görsel bulur.

  python tool/find_character_photos.py [kategori ...]

Ad (parantez içi eser adı atılarak; tr/en etiket ya da diğer ad) eşleşen,
kurgusal karakter (Q95074 alt sınıfları) olan varlıklardan görseli (P18)
olup en çok vikide maddesi bulunan seçilir. Canlı çekim kategorilerinde
karakterin görseli yoksa onu canlandıran oyuncunun (P175) görseli alınır.
Bulunanlar tool/character_candidates.json'a yazılır; elle gözden geçirildikten
sonra tool/item_photos.json'a eklenir.
"""
import json
import re
import sys
import time
import urllib.parse
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from find_athlete_photos import sparql, clean  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "tool" / "character_candidates.json"
CATS = ["tr_series", "foreign_series", "movie_characters", "anime_characters",
        "cartoon_characters", "game_characters", "horror_characters", "superheroes", "supervillains"]
LIVE = {"tr_series", "foreign_series", "movie_characters", "horror_characters"}


def main():
    cat = json.loads((ROOT / "assets/data/catalog.json").read_text(encoding="utf-8"))
    only = set(sys.argv[1:]) or set(CATS)
    out = {}
    for c in cat["categories"]:
        if c["id"] not in only:
            continue
        its = [it for it in c["items"] if "image" not in it]
        for j in range(0, len(its), 25):
            batch = its[j:j + 25]
            labels = {}
            for it in batch:
                labels.setdefault(clean(it["name"]), []).append(it)
            vals = " ".join(f'"{n.replace(chr(34), "")}"@{lang}' for n in labels for lang in ("tr", "en"))
            actor = "OPTIONAL { ?item wdt:P175 ?p . ?p wdt:P18 ?pimg ; rdfs:label ?pl FILTER(lang(?pl)='en') }" \
                if c["id"] in LIVE else ""
            q = f"""SELECT ?l ?item ?img ?pimg ?pl ?links ?d WHERE {{
  VALUES ?l {{ {vals} }}
  {{ ?item rdfs:label ?l }} UNION {{ ?item skos:altLabel ?l }}
  ?item wdt:P31/wdt:P279* wd:Q95074 ; wikibase:sitelinks ?links .
  OPTIONAL {{ ?item wdt:P18 ?img }}
  {actor}
  OPTIONAL {{ ?item schema:description ?d FILTER(lang(?d)="en") }}
}}"""
            best = {}
            for r in sparql(q):
                n = r["l"]["value"]
                img = r.get("img") or r.get("pimg")
                if not img:
                    continue
                links = int(r["links"]["value"]) + (1000 if "img" in r else 0)
                if n not in best or links > best[n][0]:
                    f = urllib.parse.unquote(img["value"].rsplit("/", 1)[1])
                    best[n] = (links, dict(file="File:" + f, desc=r.get("d", {}).get("value", ""),
                                           via=("karakter" if "img" in r else "oyuncu: " + r["pl"]["value"])))
            for n, items in labels.items():
                if n in best:
                    for it in items:
                        out[it["id"]] = dict(name=it["name"], **best[n][1])
            OUT.write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
            print(f"{c['id']}: {len(out)} aday", flush=True)
            time.sleep(5)


if __name__ == "__main__":
    main()
