"""Seçenek -> İngilizce arama terimi eşlemesiyle Wikidata'da (wbsearchentities) P18 görseli arar.

Girdi: tool/photo_queries.json  {"<öğe kimliği>": "english term"}
Çıktı: tool/item_photo_candidates.json'a eklenir (desc ile; elle gözden geçirilir).
"""
import json, time, urllib.parse, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
UA = "EmuAcikArtirmaPhotoFetcher/1.0 (educational game asset pipeline)"
API = "https://www.wikidata.org/w/api.php?"


def get(params):
    for i in range(5):
        try:
            req = urllib.request.Request(API + urllib.parse.urlencode({**params, "format": "json"}), headers={"User-Agent": UA})
            return json.loads(urllib.request.urlopen(req, timeout=60).read())
        except Exception as e:  # noqa: BLE001
            print("  tekrar:", e)
            time.sleep(60 * (i + 1))
    return {}


def main():
    queries = json.loads((ROOT / "tool/photo_queries.json").read_text(encoding="utf-8"))
    out = ROOT / "tool/item_photo_candidates.json"
    cands = json.loads(out.read_text(encoding="utf-8")) if out.exists() else {}
    have = {w["item"] for w in json.loads((ROOT / "tool/item_photos.json").read_text(encoding="utf-8"))}
    for iid, q in queries.items():
        if iid in have:
            continue
        hits = get(dict(action="wbsearchentities", search=q, language="en", limit=5, type="item")).get("search", [])
        ids = [h["id"] for h in hits]
        if not ids:
            continue
        ents = get(dict(action="wbgetentities", ids="|".join(ids), props="claims|descriptions", languages="en")).get("entities", {})
        for qid in ids:
            e = ents.get(qid, {})
            p18 = e.get("claims", {}).get("P18")
            if p18:
                f = p18[0]["mainsnak"]["datavalue"]["value"]
                cands[iid] = dict(file="File:" + f, qid=qid, desc=e.get("descriptions", {}).get("en", {}).get("value", ""), q=q)
                print(iid, "|", cands[iid]["desc"][:50], "|", f[:40])
                break
        out.write_text(json.dumps(cands, ensure_ascii=False, indent=1), encoding="utf-8")
        time.sleep(6)


if __name__ == "__main__":
    main()
