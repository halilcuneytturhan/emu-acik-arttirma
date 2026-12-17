"""gorsel_cek_ve_pdf_yap-v2.py çıktısını (1500x900 + lisans_ve_rapor.csv) uygulamaya ekler.

Her "indirildi" satırı kataloğa (kategori başlığı + isim) eşlenir; zaten fotoğrafı
olan öğeler atlanır. Görsel yüz/merkez odaklı kare kırpılıp 384x384 WebP olarak
assets/items/ altına yazılır ve assets/items/credits.json'a lisans kaydı eklenir.
Sonra: python tool/build_catalog.py

    python tool/add_generated_photos.py <çalışma klasörü>
"""
import csv
import json
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ITEMS = ROOT / "assets" / "items"
CREDITS = ITEMS / "credits.json"
CATALOG = ROOT / "assets" / "data" / "catalog.json"
SIZE = 384

PERSON_GROUP_HINTS = ("Yıldızları", "Süper Lig", "Futbolcu", "Efsaneleri", "Gol Kralları",
                      "Kaleciler", "Teknik Direktörler", "Konser Kadronu", "Bilim İnsanları")

try:
    import cv2
    import numpy as np
    _FACE = cv2.CascadeClassifier(cv2.data.haarcascades + "haarcascade_frontalface_default.xml")
except Exception:  # OpenCV yoksa ortadan kırpılır
    _FACE = None


def square(im: Image.Image) -> Image.Image:
    w, h = im.size
    s = min(w, h)
    cx = w / 2
    if _FACE is not None:
        gray = cv2.cvtColor(np.array(im), cv2.COLOR_RGB2GRAY)
        faces = _FACE.detectMultiScale(gray, scaleFactor=1.1, minNeighbors=5, minSize=(40, 40))
        if len(faces):
            fx, fy, fw, fh = max(faces, key=lambda b: b[2] * b[3])
            cx = fx + fw / 2
    left = int(max(0, min(w - s, cx - s / 2)))
    return im.crop((left, 0, left + s, s)).resize((SIZE, SIZE), Image.LANCZOS)


def main() -> None:
    work = Path(sys.argv[1])
    rows = list(csv.DictReader((work / "lisans_ve_rapor.csv").open(encoding="utf-8-sig")))
    cat = json.loads(CATALOG.read_text(encoding="utf-8"))
    by_key = {}
    for c in cat["categories"]:
        for it in c["items"]:
            by_key[(c["title"], it["name"])] = it["id"]
    credits = json.loads(CREDITS.read_text(encoding="utf-8"))

    added = skipped = unmatched = 0
    for r in rows:
        if r["status"] != "indirildi":
            continue
        iid = by_key.get((r["category"], r["name"]))
        if not iid:
            unmatched += 1
            print("eşlenemedi:", r["category"], "/", r["name"])
            continue
        if iid in credits:
            skipped += 1
            continue
        slug = iid.split(".", 1)[1]
        asset = ITEMS / f"{slug}.webp"
        if not asset.exists():
            with Image.open(work / r["local_path"]) as im:
                square(im.convert("RGB")).save(asset, "WEBP", quality=75, method=6)
        src_name = r["source_url"].rsplit("/", 1)[-1].replace("_", " ") if "commons" in r["source_url"] else r["name"]
        person = any(h in r["category"] for h in PERSON_GROUP_HINTS)
        credits[iid] = {
            "asset": f"assets/items/{slug}.webp",
            "source": r["source_url"],
            "author": (r["artist"] or "Bilinmiyor")[:120],
            "license": r["license_name"],
            "attribution": f"{src_name} — {r['artist'] or 'Bilinmiyor'}, {r['license_name']}, "
                           f"{r['source']} üzerinden. Kırpılıp yeniden boyutlandırıldı.",
            "restrictions": "personality" if person else "",
        }
        added += 1
    CREDITS.write_text(json.dumps(credits, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"eklendi: {added}, zaten vardı: {skipped}, eşlenemedi: {unmatched}")


if __name__ == "__main__":
    main()
