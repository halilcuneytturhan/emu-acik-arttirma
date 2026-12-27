"""Kategori kaynaklarını (tool/catalog_src/*.txt) doğrular ve şunları üretir:
  assets/data/catalog.json      -> uygulamanın okuduğu katalog
  supabase/seed/catalog.sql     -> online oyun ve AI hakemi için sunucu kataloğu

Kurallar (hata varsa derleme durur):
  * Her kategoride en az 20 benzersiz seçenek
  * Aynı seçenek farklı yazımla tekrar edilemez (normalize ad kontrolü)
  * Ağırlıklar toplamı 1.0
  * Her seçenekte hesaplanmayan ölçüt sayısı kadar 1-10 puan
  * Gizemli ipucu seçeneğin adını doğrudan içeremez
  * Ad/açıklama/ipucu boş olamaz, '?' gibi taslak işaretleri kabul edilmez
Kapak görselleri: assets/covers/credits.json (tool/fetch_covers.py üretir).
"""
import json
import re
import sys
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "tool" / "catalog_src"
DATA_VERSION = "2025.1"

TR = str.maketrans("İIŞĞÜÖÇÂÎÛ", "iışğüöçâîû")


def norm(s: str) -> str:
    s = s.translate(TR).lower()
    s = re.sub(r"\(.*?\)", "", s)
    s = unicodedata.normalize("NFKD", s)
    s = "".join(c for c in s if not unicodedata.combining(c))
    return re.sub(r"[^a-z0-9ı]+", "", s.replace("ı", "i"))


def slug(s: str) -> str:
    s = s.translate(TR).lower()
    s = unicodedata.normalize("NFKD", s)
    s = "".join(c for c in s if not unicodedata.combining(c)).replace("ı", "i")
    return re.sub(r"[^a-z0-9]+", "_", s).strip("_")[:40]


# Adı düzeltilen seçenekler: sunucu, geçmiş ve fotoğraflar kimliğe bağlı olduğu
# için ad değişse de eski kimlik korunur.
KEEP_ID = {
    "emu_characters": {"Kral Emu": "kral"},
    "fastest_animals": {"Gezgin doğan": "alaca_dogan", "Ebabil": "kara_surmeli_ebabil"},
    "sky_rulers": {"Gezgin doğan": "alaca_dogan", "Ebabil": "kara_surmeli", "Balaban": "balaban_kizil_sahin",
                   "Kerkenez": "bayagi_sahin_kerkenez", "Kar baykuşu": "dogu_baykusu_kar_baykusu"},
}

ERRORS = []


def fail(msg, soft=False):
    print("HATA:", msg)
    if soft:
        ERRORS.append(msg)
        return
    sys.exit(1)


def parse():
    cats = []
    cur = None
    for f in sorted(SRC.glob("*.txt")):
        for ln, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            where = f"{f.name}:{ln}"
            if line.startswith("@"):
                p = line[1:].split("|")
                if len(p) < 7:
                    fail(f"{where} kategori başlığı eksik")
                cur = dict(id=p[0], title=p[1], group=p[2], arena=p[3], goal=p[4],
                           primary=p[5], assumptions=p[6],
                           season=p[7] if len(p) > 7 and p[7] else None,
                           dataUpdated=p[8] if len(p) > 8 and p[8] else None,
                           ruleVersion=1, dataVersion=DATA_VERSION,
                           criteria=[], items=[])
                cats.append(cur)
            elif line.startswith("!"):
                key, label, w, desc = line[1:].split("|")
                computed = key.startswith("*")
                cur["criteria"].append(dict(key=key.lstrip("*"), label=label,
                                            weight=float(w), desc=desc,
                                            computed=computed))
            else:
                p = line.split("|")
                if len(p) != 5:
                    fail(f"{where} seçenek satırı 5 alan olmalı: {line[:60]}")
                name, desc, hint, role, nums = (x.strip() for x in p)
                # "~Ad": oyuna artık gelmeyen seçenek (eski odalar tanısın diye katalogda durur).
                hidden = name.startswith("~")
                name = name.lstrip("~")
                if "?" in name or not desc or not hint or hint == "?":
                    fail(f"{where} taslak/eksik satır: {line[:60]}")
                base = [c for c in cur["criteria"] if not c["computed"]]
                vals = [int(x) for x in nums.split(",")]
                if len(vals) != len(base):
                    fail(f"{where} puan sayısı {len(vals)} != {len(base)}")
                if any(v < 1 or v > 10 for v in vals):
                    fail(f"{where} puanlar 1-10 aralığında olmalı")
                core = re.sub(r"\(.*?\)", "", name).strip()
                if len(core) > 3 and norm(core) in norm(hint):
                    fail(f"{where} ipucu adı doğrudan içeriyor: {name}", soft=True)
                cur["items"].append(dict(
                    id=f"{cur['id']}.{KEEP_ID.get(cur['id'], {}).get(name) or slug(name)}", name=name, desc=desc,
                    hint=hint, role=role or None,
                    tags=[role] if role else [],
                    s={c["key"]: v for c, v in zip(base, vals)},
                    **({"hidden": True} if hidden else {})))
    return cats


def validate(cats):
    ids = set()
    for c in cats:
        if c["id"] in ids:
            fail(f"tekrarlanan kategori {c['id']}")
        ids.add(c["id"])
        w = sum(x["weight"] for x in c["criteria"])
        if abs(w - 1) > 1e-6:
            fail(f"{c['id']} ağırlık toplamı {w}")
        if c["primary"] not in [x["key"] for x in c["criteria"]]:
            fail(f"{c['id']} ana ölçüt tanımsız")
        if len(c["items"]) < 20:
            fail(f"{c['id']} yalnızca {len(c['items'])} seçenek")
        seen, iids = {}, set()
        for it in c["items"]:
            n = norm(it["name"])
            if n in seen and not it.get("hidden"):
                fail(f"{c['id']} tekrar: {it['name']} ~ {seen[n]}", soft=True)
            seen[n] = it["name"]
            if it["id"] in iids:
                fail(f"{c['id']} kimlik çakışması {it['id']}")
            iids.add(it["id"])


def sql_str(v):
    if v is None:
        return "null"
    return "'" + str(v).replace("'", "''") + "'"


def main():
    cats = parse()
    validate(cats)
    if ERRORS:
        sys.exit(1)
    credits_path = ROOT / "assets" / "covers" / "credits.json"
    credits = json.loads(credits_path.read_text(encoding="utf-8")) if credits_path.exists() else {}
    for c in cats:
        cr = credits.get(c["id"])
        if cr and (ROOT / cr["asset"]).exists():
            c["cover"] = cr
    # Ürün fotoğrafları: assets/items/credits.json (tool/fetch_item_photos.py üretir).
    icredits_path = ROOT / "assets" / "items" / "credits.json"
    icredits = json.loads(icredits_path.read_text(encoding="utf-8")) if icredits_path.exists() else {}
    for c in cats:
        for it in c["items"]:
            cr = icredits.get(it["id"])
            if not cr:
                continue
            # tool/compress_items.py fotoğrafları .webp'ye çevirir; credits.json'da .jpg kalır.
            asset = cr["asset"]
            if not (ROOT / asset).exists() and asset.endswith(".jpg") and (ROOT / asset[:-4]).with_suffix(".webp").exists():
                asset = asset[:-4] + ".webp"
            if (ROOT / asset).exists():
                it["image"] = {**{k: cr[k] for k in ("source", "author", "license", "attribution")}, "asset": asset}
    # Futbolcu uyrukları: tool/football_meta.json (tool/fetch_football_meta.py,
    # Wikidata). Yalnızca doğrulanan (tek ülke) kayıtlar eklenir.
    meta_path = ROOT / "tool" / "football_meta.json"
    fmeta = json.loads(meta_path.read_text(encoding="utf-8")) if meta_path.exists() else {}
    for c in cats:
        for it in c["items"]:
            nat = (fmeta.get(it["id"]) or {}).get("nationality")
            if nat:
                it["nation"] = nat
    gcfg = json.loads((SRC / "groups.json").read_text(encoding="utf-8"))
    names = {c["id"] for c in cats}
    gnames = {g["name"] for g in gcfg["groups"]}
    for c in cats:
        if c["group"] not in gnames:
            fail(f"{c['id']} grubu groups.json'da yok: {c['group']}")
        if c["id"] in gcfg["short"]:
            c["short"] = gcfg["short"][c["id"]]
    for g in gcfg["groups"]:
        if len(g["featured"]) != 4 or any(f not in names for f in g["featured"]):
            fail(f"{g['name']} için dört geçerli öne çıkan kategori gerekli")
    if ERRORS:
        sys.exit(1)
    out = ROOT / "assets" / "data" / "catalog.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"dataVersion": DATA_VERSION, "groups": gcfg["groups"], "categories": cats},
                              ensure_ascii=False, separators=(",", ":")), encoding="utf-8")

    seed = ROOT / "supabase" / "seed" / "catalog.sql"
    seed.parent.mkdir(parents=True, exist_ok=True)
    lines = ["-- Otomatik üretildi: python3 tool/build_catalog.py", "begin;",
             "delete from emu_aa.catalog_items;"]  # kategoriler odalardan referanslı: silinmez, güncellenir
    for c in cats:
        meta = {k: c[k] for k in ("title", "group", "arena", "goal", "assumptions",
                                   "season", "dataUpdated")}
        lines.append(
            "insert into emu_aa.catalog_categories(id, rule_version, data_version, primary_criterion, criteria, meta) values ("
            f"{sql_str(c['id'])}, {c['ruleVersion']}, {sql_str(c['dataVersion'])}, {sql_str(c['primary'])}, "
            f"{sql_str(json.dumps(c['criteria'], ensure_ascii=False))}::jsonb, {sql_str(json.dumps(meta, ensure_ascii=False))}::jsonb) "
            "on conflict (id) do update set rule_version = excluded.rule_version, data_version = excluded.data_version, "
            "primary_criterion = excluded.primary_criterion, criteria = excluded.criteria, meta = excluded.meta;")
        for it in c["items"]:
            if it.get("hidden"):
                continue
            lines.append(
                "insert into emu_aa.catalog_items(id, category_id, name, description, hint, role, scores, nation) values ("
                f"{sql_str(it['id'])}, {sql_str(c['id'])}, {sql_str(it['name'])}, {sql_str(it['desc'])}, "
                f"{sql_str(it['hint'])}, {sql_str(it['role'])}, {sql_str(json.dumps(it['s']))}::jsonb, "
                f"{sql_str(it.get('nation'))});")
    lines.append("commit;")
    seed.write_text("\n".join(lines) + "\n", encoding="utf-8")
    build_en(cats)
    total = sum(len(c["items"]) for c in cats)
    print(f"{len(cats)} kategori, {total} seçenek "
          f"(en az {min(len(c['items']) for c in cats)}), kapaklı: {sum(1 for c in cats if 'cover' in c)}, "
          f"fotoğraflı seçenek: {sum(1 for c in cats for it in c['items'] if 'image' in it)}")


def build_en(cats):
    """tool/catalog_en/*.txt -> assets/data/catalog_en.json (İngilizce içerik).

    Biçim:  @kategori_id
            !ölçüt|Label|Description
            Türkçe ad|English name (boşsa aynı)|Description|Hint
    """
    src = ROOT / "tool" / "catalog_en"
    by = {c["id"]: c for c in cats}
    out, missing = {}, 0
    cur = None
    for f in sorted(src.glob("*.txt")) if src.exists() else []:
        for ln, raw in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            if line.startswith("@"):
                cur = by.get(line[1:].strip())
                if cur is None:
                    print(f"UYARI {f.name}:{ln} bilinmeyen kategori {line}")
                continue
            if cur is None:
                continue
            p = [x.strip() for x in line.split("|")]
            if line.startswith("!"):
                out[f"{cur['id']}!{p[0][1:]}"] = [p[1], p[2] if len(p) > 2 else ""]
                continue
            if len(p) != 4:
                print(f"UYARI {f.name}:{ln} 4 alan olmalı: {line[:60]}")
                continue
            it = next((i for i in cur["items"] if i["name"] == p[0]), None)
            if it is None:
                print(f"UYARI {f.name}:{ln} {cur['id']} içinde yok: {p[0]}")
                continue
            out[it["id"]] = [p[1] or p[0], p[2], p[3]]
    for c in cats:
        missing += sum(1 for i in c["items"] if i["id"] not in out)
    (ROOT / "assets" / "data" / "catalog_en.json").write_text(
        json.dumps(out, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"İngilizce: {len(out)} kayıt, çevrilmemiş seçenek: {missing}")


if __name__ == "__main__":
    main()
