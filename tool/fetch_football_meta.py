"""Futbolcuların uyruk ve kulüp bilgisini Wikidata'dan TOPLU sorguyla çeker.

Kullanım: python3 tool/fetch_football_meta.py  ->  tool/football_meta.json
- Eşleşme: adın birebir etiketi (en/tr/mul) + meslek futbolcu (P106=Q937857).
  Birden fazla futbolcu aynı adı taşıyorsa en çok site bağlantısı olan
  (en tanınmış) seçilir ve "ambiguous" işaretlenir.
- Uyruk: P1532 (spor için ülke), tek değilse tek P27; değilse boş.
- Kulüp: yalnız güncel kategorilerde, 2025-03-01'de geçerli P54 (milli takım
  hariç); tek değilse boş. Tahmin yapılmaz.
"""
import json, re, sys, time, urllib.parse, urllib.request

UA = {"User-Agent": "emu-catalog-check/1.0 (catalog data validation)", "Accept": "application/sparql-results+json"}
CURRENT = {"superlig_best", "world_best", "future_stars"}
DATE = "2025-03-01T00:00:00Z"


def sparql(q):
    for k in range(6):
        try:
            data = urllib.parse.urlencode({"query": q}).encode()
            req = urllib.request.Request("https://query.wikidata.org/sparql", data=data, headers=UA)
            with urllib.request.urlopen(req, timeout=120) as r:
                return json.load(r)["results"]["bindings"]
        except Exception as e:  # noqa
            print("bekleniyor:", e, file=sys.stderr)
            time.sleep(20 * (k + 1))
    raise RuntimeError("sparql")


def esc(s):
    return s.replace("\\", "\\\\").replace('"', '\\"')


def main():
    cat = json.load(open("assets/data/catalog.json"))
    cats = cat if isinstance(cat, list) else cat["categories"]
    items = [(c["id"], it) for c in cats if c["arena"] == "pitch" for it in c["items"]]
    names = {}
    for cid, it in items:
        n = re.sub(r"\s*\(.*?\)", "", it["name"]).strip()
        names.setdefault(n, []).append((cid, it))
    vals = " ".join(f'"{esc(n)}"@{l}' for n in names for l in ("en", "tr", "mul"))
    rows = sparql(f"""SELECT ?label ?p ?links WHERE {{
      VALUES ?label {{ {vals} }}
      ?p rdfs:label ?label ; wdt:P106 wd:Q937857 ; wikibase:sitelinks ?links . }}""")
    best = {}
    for r in rows:
        n = r["label"]["value"]
        q = r["p"]["value"].rsplit("/", 1)[1]
        links = int(r["links"]["value"])
        best.setdefault(n, {})[q] = links
    qids = {}
    for n, d in best.items():
        top = sorted(d.items(), key=lambda x: -x[1])
        # Belirgin bir tanınmışlık farkı yoksa belirsiz say.
        amb = len(top) > 1 and top[1][1] * 2 > top[0][1]
        qids[n] = (top[0][0], amb)
    allq = " ".join("wd:" + q for q, _ in qids.values())
    nat = sparql(f"""SELECT ?p ?sLabel ?cLabel WHERE {{ VALUES ?p {{ {allq} }}
      OPTIONAL {{ ?p wdt:P1532 ?s }} OPTIONAL {{ ?p wdt:P27 ?c }}
      SERVICE wikibase:label {{ bd:serviceParam wikibase:language "tr,en". }} }}""")
    sport, cit = {}, {}
    for r in nat:
        q = r["p"]["value"].rsplit("/", 1)[1]
        if "sLabel" in r: sport.setdefault(q, set()).add(r["sLabel"]["value"])
        if "cLabel" in r: cit.setdefault(q, set()).add(r["cLabel"]["value"])
    clubs = sparql(f"""SELECT ?p ?tLabel WHERE {{ VALUES ?p {{ {allq} }}
      ?p p:P54 ?s . ?s ps:P54 ?t . ?s pq:P580 ?a . OPTIONAL {{ ?s pq:P582 ?b }}
      FILTER NOT EXISTS {{ ?t wdt:P31/wdt:P279* wd:Q6979593 }}
      FILTER(?a <= "{DATE}"^^xsd:dateTime && (!BOUND(?b) || ?b >= "{DATE}"^^xsd:dateTime))
      SERVICE wikibase:label {{ bd:serviceParam wikibase:language "tr,en". }} }}""")
    club = {}
    for r in clubs:
        club.setdefault(r["p"]["value"].rsplit("/", 1)[1], set()).add(r["tLabel"]["value"])
    out = {}
    for n, lst in names.items():
        q, amb = qids.get(n, (None, False))
        sp, ci = sorted(sport.get(q, [])), sorted(cit.get(q, []))
        nationality = sp[0] if len(sp) == 1 else (ci[0] if not sp and len(ci) == 1 else None)
        cl = sorted(club.get(q, []))
        for cid, it in lst:
            out[it["id"]] = {
                "name": it["name"], "category": cid, "qid": q, "ambiguous": amb,
                "nationality": nationality, "nat_candidates": sp or ci,
                "club": (cl[0] if len(cl) == 1 else None) if cid in CURRENT else None,
                "club_candidates": cl if cid in CURRENT else [],
            }
    json.dump(out, open("tool/football_meta.json", "w"), ensure_ascii=False, indent=1)
    miss = [v["name"] for v in out.values() if not v["qid"]]
    print(len(out), "oyuncu;", len(miss), "eşleşmedi:", ", ".join(miss), file=sys.stderr)


main()
