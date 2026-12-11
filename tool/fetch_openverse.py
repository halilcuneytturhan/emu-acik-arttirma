"""Openverse'ten (api.openverse.org) ticari kullanıma açık fotoğrafları indirir.

Girdi: tool/openverse_queries.json  {"<öğe kimliği>": "english query"}
Yalnızca CC0, PDM, CC BY, CC BY-SA kabul edilir (license_type=commercial; NC/ND hariç).
Çıktı: assets/items/<öğe>.jpg (384x384) + assets/items/credits.json; diğer adaylar
tool/openverse_alts.json'a yazılır (yanlış görsel elle reddedilince sıradaki denenir:
  python3 tool/fetch_openverse.py --reject <öğe kimliği> ...).
"""
import io, json, sys, time, urllib.parse, urllib.request
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
UA = "EmuAcikArtirmaPhotoFetcher/1.0 (educational game asset pipeline)"
API = "https://api.openverse.org/v1/images/"
OK = {"cc0", "pdm", "by", "by-sa"}
NAMES = {"cc0": "CC0", "pdm": "Kamu malı", "by": "CC BY", "by-sa": "CC BY-SA"}


def get(url, raw=False):
    for i in range(4):
        try:
            r = urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": UA}), timeout=60).read()
            return r if raw else json.loads(r)
        except urllib.error.HTTPError as e:
            if e.code == 429:
                print("  sınır (429), 60 sn bekleniyor")
                time.sleep(60)
            else:
                print("  hata:", e)
                time.sleep(5)
        except Exception as e:  # noqa: BLE001
            print("  hata:", e)
            time.sleep(5)
    return None


def square(data):
    im = Image.open(io.BytesIO(data)).convert("RGB")
    w, h = im.size
    s = min(w, h)
    im = im.crop(((w - s) // 2, (h - s) // 2, (w - s) // 2 + s, (h - s) // 2 + s))
    return im.resize((384, 384), Image.LANCZOS)


def main():
    queries = json.loads((ROOT / "tool/openverse_queries.json").read_text(encoding="utf-8"))
    cpath = ROOT / "assets/items/credits.json"
    apath = ROOT / "tool/openverse_alts.json"
    credits = json.loads(cpath.read_text(encoding="utf-8"))
    alts = json.loads(apath.read_text(encoding="utf-8")) if apath.exists() else {}
    reject = set(sys.argv[sys.argv.index("--reject") + 1:]) if "--reject" in sys.argv else set()
    for iid in reject:
        credits.pop(iid, None)
        if alts.get(iid):
            alts[iid].pop(0)
    rp = ROOT / "tool/openverse_replace.json"
    replace = set(json.loads(rp.read_text(encoding="utf-8"))) if rp.exists() else set()
    for iid, q in queries.items():
        cr = credits.get(iid)
        have = cr and ((ROOT / cr["asset"]).exists() or (ROOT / cr["asset"]).with_suffix(".webp").exists())
        if have and (iid not in replace or "Openverse" in cr.get("attribution", "")):
            continue
        if iid not in alts:
            res = get(API + "?" + urllib.parse.urlencode(dict(q=q, license_type="commercial", page_size=12, mature="false")))
            if res is None:
                continue
            alts[iid] = [r for r in res.get("results", []) if r.get("license") in OK
                         and (r.get("width") or 999) >= 400 and (r.get("height") or 999) >= 300]
            apath.write_text(json.dumps(alts, ensure_ascii=False, indent=1), encoding="utf-8")
            time.sleep(1.5)
        for r in list(alts[iid]):
            data = get(API + r["id"] + "/thumb/?full_size=true", raw=True)
            time.sleep(1.5)
            if not data:
                alts[iid].remove(r)
                continue
            try:
                img = square(data)
            except Exception:  # noqa: BLE001
                alts[iid].remove(r)
                continue
            out = f"assets/items/{iid.split('.', 1)[1]}.jpg"
            if (ROOT / out).exists() and any(c.get("asset") == out and k != iid for k, c in credits.items()):
                out = f"assets/items/{iid.replace('.', '__')}.jpg"
            img.save(ROOT / out, quality=86)
            lic = NAMES[r["license"]] + (" " + r["license_version"] if r["license"] in ("by", "by-sa") else "")
            author = r.get("creator") or "bilinmiyor"
            credits[iid] = dict(asset=out, source=r.get("foreign_landing_url", ""), author=author, license=lic,
                                attribution=f"{r.get('title') or 'Fotoğraf'} — {author}, {lic}"
                                            f"{' (' + r['license_url'] + ')' if r.get('license_url') else ''}, "
                                            f"{r.get('provider', '')} (Openverse) üzerinden. Kırpılıp yeniden boyutlandırıldı.")
            print(f"[{iid}] {lic} · {r.get('title', '')[:40]}")
            break
        cpath.write_text(json.dumps(credits, ensure_ascii=False, indent=1), encoding="utf-8")
        apath.write_text(json.dumps(alts, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
