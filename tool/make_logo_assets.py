"""PDF'ten çıkarılan orijinal logo görselinden uygulama varlıklarını üretir.

Logo yeniden çizilmez: tüm çıktılar kaynak piksellerden kırpma/ölçekleme ve
maskeleme ile üretilir. Kullanım:
  pdfimages -png Emu_Acik_Artirma_Logo.pdf /tmp/logo   # -> /tmp/logo-000.png
  python3 tool/make_logo_assets.py /tmp/logo-000.png
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

src = Image.open(sys.argv[1]).convert("RGB")
out = Path(__file__).resolve().parent.parent / "assets" / "branding"
out.mkdir(parents=True, exist_ok=True)
# Uygulamanın açmadığı kaynak görseller pakete girmesin.
src_out = out.parent.parent / "tool" / "branding"
src_out.mkdir(parents=True, exist_ok=True)
W, H = src.size

src.save(src_out / "logo_source.png", optimize=True)  # 1254x1254 orijinal
src.resize((1024, 1024), Image.LANCZOS).save(src_out / "app_icon.png", optimize=True)
src.resize((512, 512), Image.LANCZOS).save(out / "logo_512.png", optimize=True)

a = np.asarray(src).astype(np.float32)
r, g, b = a[..., 0], a[..., 1], a[..., 2]
# Zemin yeşil (g > r). Harfler sarı/krem (r yüksek). Yumuşak alfa maskesi.
warm = np.clip((r - g * 0.75 - 10) / 40.0, 0, 1)
mask = Image.fromarray((warm * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.2))
m = np.asarray(mask).astype(np.float32) / 255.0
yy, xx = np.mgrid[0:H, 0:W]
# Bölgeler (1254 px kaynağa göre): kemer üst kısım, EMU harfleri, alt yazı.
yel = (b < 120) & (r > 180)            # sarı (kemer + yazı); krem harflerin mavisi yüksek
arc = (yy < 600) | ((xx > 900) & (yy < 680) & yel)
word = yy > 920
emu = ~arc & ~word

def layer(sel, name):
    alpha = (m * sel).clip(0, 1)
    rgba = np.dstack([a, alpha * 255]).astype(np.uint8)
    # Açılış ekranı katmanları logonun ortak sınırına kırpılır (yeşil kutu yok).
    Image.fromarray(rgba, "RGBA").resize((627, 627), Image.LANCZOS).crop((112, 135, 518, 530)).save(out / name, optimize=True)

layer(emu, "logo_layer_emu.png")
layer(arc, "logo_layer_arc.png")
layer(word, "logo_layer_word.png")

# Harfsiz zemin plakası: harf piksellerini çevredeki zeminle doldur.
hard = np.asarray(mask.filter(ImageFilter.MaxFilter(25))) > 10
plate = src.copy()
blur = src.filter(ImageFilter.GaussianBlur(40))
for _ in range(10):
    pa = np.asarray(plate).copy()
    pa[hard] = np.asarray(blur)[hard]
    plate = Image.fromarray(pa)
    blur = plate.filter(ImageFilter.GaussianBlur(40))
plate.filter(ImageFilter.GaussianBlur(2)).resize((627, 627), Image.LANCZOS).save(src_out / "logo_plate.png", optimize=True)
print("ok", list(p.name for p in out.iterdir()))
