"""Ürün fotoğraflarını Wikimedia Commons'tan lisansı doğrulayarak indirir.

  python3 tool/fetch_item_photos.py      # eksik ürün fotoğraflarını indir
  python3 tool/build_catalog.py          # fotoğrafları kataloğa bağla

Liste: tool/item_photos.json  ([{"item": "<kategori>.<öğe>", "file": "File:..."}])
Çıktı: assets/items/<öğe kimliği>.jpg (512x512) ve assets/items/credits.json

Lisans her dosya için Commons API'den (extmetadata) yeniden okunur; yalnızca
CC0, kamu malı, CC BY, CC BY-SA ve kaynak belirtme şartlı izin kabul edilir.
Commons'ın kişilik hakkı / ticari marka uyarıları (Restrictions) credits'e
kaydedilir: bunlar telif dışındaki ayrı haklardır.
Gereken ağ erişimi: commons.wikimedia.org, upload.wikimedia.org
"""
import io
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "items"
LIST = ROOT / "tool" / "item_photos.json"
API = "https://commons.wikimedia.org/w/api.php"
UA = "EmuAcikArtirmaPhotoFetcher/1.0 (educational game asset pipeline)"
OK_LICENSE = re.compile(r"^(cc0|public domain|pd|cc by(-sa)? ?\d(\.\d)?|attribution)", re.I)
SIZE = 384  # uygulama boyutu için; ekranda en büyük gösterim ~300 px


def download(url, tries=8):
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            return urllib.request.urlopen(req, timeout=60).read()
        except urllib.error.HTTPError as e:
            if e.code != 429 or i == tries - 1:
                raise
            time.sleep(int(e.headers.get("Retry-After") or 0) or 10 * (i + 1))
        except urllib.error.URLError:  # bağlantı kopması: bekleyip yeniden dene
            if i == tries - 1:
                raise
            time.sleep(30)


def strip_html(s):
    return re.sub(r"<[^>]+>", "", s or "").strip()


def info(title):
    q = urllib.parse.urlencode(dict(action="query", titles=title, prop="imageinfo", format="json",
                                    formatversion="2", iiprop="url|extmetadata|size", iiurlwidth="500"))
    page = json.loads(download(API + "?" + q))["query"]["pages"][0]
    ii = page["imageinfo"][0]
    meta = ii.get("extmetadata", {})
    return dict(
        thumb=ii["thumburl"].split("?")[0].replace("://thumb.wikimedia.org/", "://upload.wikimedia.org/"),
        source=ii["descriptionurl"],
        license=strip_html(meta.get("LicenseShortName", {}).get("value")),
        licenseUrl=strip_html(meta.get("LicenseUrl", {}).get("value")),
        author=(strip_html(meta.get("Artist", {}).get("value")) or "Bilinmiyor")[:120],
        restrictions=strip_html(meta.get("Restrictions", {}).get("value")),
    )


def square(raw):
    im = Image.open(io.BytesIO(raw)).convert("RGBA")
    bg = Image.new("RGBA", im.size, (255, 255, 255, 255))  # saydam PNG/SVG beyaz zemine
    im = Image.alpha_composite(bg, im).convert("RGB")
    w, h = im.size
    s = min(w, h)
    # Portrelerde yüz genelde üst kısımdadır: dikeyde üstten %12 kayık kırp.
    top = 0 if h <= w else int(min(h - s, h * 0.12))
    left = (w - s) // 2
    return im.crop((left, top, left + s, top + s)).resize((SIZE, SIZE), Image.LANCZOS)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    credits_path = OUT / "credits.json"
    credits = json.loads(credits_path.read_text(encoding="utf-8")) if credits_path.exists() else {}
    wanted = json.loads(LIST.read_text(encoding="utf-8"))
    for w in wanted:
        iid, title = w["item"], w["file"]
        asset = f"assets/items/{iid.split('.', 1)[1]}.jpg" if "." in iid else f"assets/items/{iid}.jpg"
        if iid in credits and ((ROOT / credits[iid]["asset"]).exists()
                               or (ROOT / credits[iid]["asset"]).with_suffix(".webp").exists()):
            continue
        try:
            m = info(title)
        except Exception as e:
            print(f"[{iid}] HATA {e}")
            continue
        if not OK_LICENSE.match(m["license"] or ""):
            print(f"[{iid}] lisans kabul edilmedi: {m['license']!r}")
            continue
        try:
            img = square(download(m["thumb"]))
        except Exception as e:
            print(f"[{iid}] İNDİRME HATASI {e}")
            continue
        img.save(ROOT / asset, quality=80, optimize=True, progressive=True)
        credits[iid] = dict(
            asset=asset, source=m["source"], author=m["author"], license=m["license"],
            attribution=f"{title.removeprefix('File:')} — {m['author']}, {m['license']}"
                        + (f" ({m['licenseUrl']})" if m["licenseUrl"] else "")
                        + ", Wikimedia Commons üzerinden. Kırpılıp yeniden boyutlandırıldı.",
            **({"restrictions": m["restrictions"]} if m["restrictions"] else {}),
        )
        credits_path.write_text(json.dumps(credits, ensure_ascii=False, indent=1), encoding="utf-8")
        print(f"[{iid}] {m['license']}" + (f" · uyarı: {m['restrictions'][:60]}" if m["restrictions"] else ""))
        time.sleep(6)
    missing = [w["item"] for w in wanted if w["item"] not in credits]
    print(f"Tamamlanan: {len(wanted) - len(missing)}/{len(wanted)}; eksik: {missing}")
    return 0 if not missing else 2


if __name__ == "__main__":
    sys.exit(main())
