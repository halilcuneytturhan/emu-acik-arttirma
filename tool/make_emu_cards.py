"""tool/blender/emu_foto.py'nin PNG'lerini kart resmi yapar ve kaynak kayıtlarını yazar."""
import json, sys
from pathlib import Path
from PIL import Image

ROOT, src = Path(__file__).resolve().parent.parent, Path(sys.argv[1])
items = {i["id"]: i["name"] for c in json.loads((ROOT / "assets/data/catalog.json").read_text(encoding="utf-8"))["categories"] if c["id"] == "emu_characters" for i in c["items"]}


def rec(asset, name):
    return {"asset": asset, "source": "", "author": "EMU", "license": "EMU özgün çizim", "attribution": f"{name} — EMU özgün çizimi."}


p = ROOT / "assets/items/credits.json"
cr = json.loads(p.read_text(encoding="utf-8"))
for k, n in items.items():
    a = f"assets/items/emu_{k.split('.')[1]}.webp"
    Image.open(src / f"{k.split('.')[1]}.png").convert("RGB").resize((384, 384), Image.LANCZOS).save(ROOT / a, quality=76, method=6)
    cr[k] = rec(a, n)
p.write_text(json.dumps(cr, ensure_ascii=False, indent=1), encoding="utf-8")
p = ROOT / "assets/covers/credits.json"
cr = json.loads(p.read_text(encoding="utf-8"))
Image.open(src / "cover.png").convert("RGB").resize((600, 640), Image.LANCZOS).save(ROOT / "assets/covers/emu_characters.webp", quality=80, method=6)
cr["emu_characters"] = rec("assets/covers/emu_characters.webp", "EMU Karakterleri")
p.write_text(json.dumps(cr, ensure_ascii=False, indent=1), encoding="utf-8")
