"""Ürün fotoğraflarını WebP'ye çevirir (uygulama boyutu için).

assets/items/*.jpg -> aynı adla .webp (en çok 384 px, kalite 40), jpg silinir. credits.json
değişmez: tool/build_catalog.py, .jpg bulunamazsa aynı adlı .webp'yi kullanır.
Yeni fotoğraf eklendikten sonra çalıştır:
    python tool/compress_items.py && python tool/build_catalog.py
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ITEMS = ROOT / "assets" / "items"


def main() -> None:
    before = after = n = 0
    for jpg in sorted(ITEMS.glob("*.jpg")):
        webp = jpg.with_suffix(".webp")
        before += jpg.stat().st_size
        with Image.open(jpg) as im:
            im = im.convert("RGB")
            im.thumbnail((384, 384), Image.LANCZOS)
            im.save(webp, "WEBP", quality=40, method=6)
        after += webp.stat().st_size
        jpg.unlink()
        n += 1
    print(f"{n} fotoğraf: {before / 1e6:.1f} MB -> {after / 1e6:.1f} MB")


if __name__ == "__main__":
    main()
