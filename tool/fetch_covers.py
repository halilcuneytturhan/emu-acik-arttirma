"""Kategori kapakları için Wikimedia Commons'tan lisansı doğrulanmış gerçek
fotoğrafları indirir ve kaynak/lisans kaydı tutar.

  python3 tool/fetch_covers.py            # eksik kapakları indir
  python3 tool/build_catalog.py           # kapakları kataloğa bağla

Yalnızca şu lisanslar kabul edilir: CC0, Public domain, CC BY, CC BY-SA
(sürüm fark etmez). Lisans ve yazar bilgisi Commons API'nin extmetadata
alanından okunur; arama küçük resimleri kaynak olarak KULLANILMAZ, dosyanın
kendi sayfası kaydedilir. Ünlü kişi, karakter veya takım fotoğrafı
aranmaz: sorgular kategoriyi temsil eden genel konulardır.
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
OUT = ROOT / "assets" / "covers"
API = "https://commons.wikimedia.org/w/api.php"
UA = "EmuAcikArtirmaCoverFetcher/1.0 (educational game asset pipeline)"
OK_LICENSE = re.compile(r"^(cc0|public domain|pd|cc by(-sa)? ?\d(\.\d)?)", re.I)

QUERIES = {
    "superlig_best": "football pitch grass ball",
    "superlig_legends": "antique football ball museum",
    "world_best": "soccer ball on grass",
    "football_legends": "old football boots",
    "future_stars": "youth football training",
    "top_scorers": "soccer ball goal net",
    "goalkeepers": "goalkeeper gloves",
    "football_clubs": "football stadium stands",
    "national_teams": "national flags row",
    "coaches": "tactics board football",
    "other_sports": "basketball hoop sunset",
    "strongest_animals": "african elephant",
    "dangerous_animals": "crocodile",
    "fastest_animals": "cheetah running",
    "sea_rulers": "orca jumping",
    "sky_rulers": "golden eagle flight",
    "cute_animals": "red panda",
    "dinosaurs": "tyrannosaurus skeleton museum",
    "mythic_creatures": "dragon statue",
    "superheroes": "city skyline night",
    "supervillains": "storm clouds city",
    "superpowers": "lightning strike",
    "element_powers": "volcano lava eruption",
    "daily_powers": "morning coffee window",
    "flawed_powers": "moon night sky",
    "spells": "misty forest light",
    "legendary_items": "medieval sword",
    "tr_series": "film camera set",
    "foreign_series": "television studio",
    "movie_characters": "cinema theater seats",
    "anime_characters": "tokyo akihabara street",
    "cartoon_characters": "colored pencils",
    "game_characters": "game controller",
    "horror_characters": "abandoned house night",
    "zombie_team": "abandoned city street",
    "island_bag": "tropical island beach palm",
    "space_mission": "mars surface",
    "medieval_army": "medieval castle",
    "own_kingdom": "castle throne room",
    "city_building": "city aerial view",
    "dream_garage": "sports car",
    "classic_cars": "classic car",
    "all_terrain": "off road vehicle mud",
    "dream_house": "modern house pool",
    "game_room": "arcade machines",
    "tech_basket": "laptop smartphone desk",
    "turkish_cuisine": "turkish kebab",
    "world_cuisine": "sushi platter",
    "desserts": "baklava",
    "street_food": "simit istanbul",
    "breakfast": "turkish breakfast",
    "restaurant": "restaurant kitchen chef",
    "world_tour": "world map globe",
    "turkey_tour": "cappadocia balloons",
    "holiday_plan": "beach turquoise sea",
    "iconic_places": "eiffel tower",
    "concert_lineup": "concert stage lights crowd",
    "profession_team": "office teamwork",
    "inventions": "light bulb",
    "dream_five": "starry sky",
}


# Gözden geçirmede reddedilen dosyalar (marka/logo, tanınabilir kişi, konu
# uyuşmazlığı): yeniden çalıştırınca tekrar seçilmezler.
REJECT = {
    "File:Spectators at Ralph Wilson Stadium 11-16-08.JPG",
    "File:The redevelopment of Lansdowne Road Stadium (3776696420).jpg",
    "File:CrayonLogs.jpg",
    "File:Torcida do cruzeiro no mineir\u00e3o.JPG",
    "File:Frederic Edwin Church - Mt. Desert Island ?, landscape - Google Art Project.jpg",
    "File:StateLibQld 1 122742 Winners of the Rovers Cup football trophy, Eidsvold, 1914.jpg",
}
REJECT_PREFIX = ("File:YSU 870 Neoplan", "File:Aerial view of Albert Park Lake", "File:Adidas", "File:1976 campaign hat")


def api(params):
    params.update(format="json", formatversion="2")
    return json.loads(download(API + "?" + urllib.parse.urlencode(params)))


def download(url, tries=8):
    """upload.wikimedia.org hız sınırı (429) verirse bekleyip yeniden dene."""
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            return urllib.request.urlopen(req, timeout=60).read()
        except urllib.error.HTTPError as e:
            if e.code != 429 or i == tries - 1:
                raise
            time.sleep(int(e.headers.get("Retry-After") or 0) or 10 * (i + 1))


def strip_html(s):
    return re.sub(r"<[^>]+>", "", s or "").strip()


def find(query):
    data = api(dict(action="query", generator="search", gsrsearch=f"filetype:bitmap {query}",
                    gsrnamespace="6", gsrlimit="20", prop="imageinfo",
                    iiprop="url|extmetadata|size", iiurlwidth="900"))
    for page in data.get("query", {}).get("pages", []):
        if page["title"] in REJECT or page["title"].startswith(REJECT_PREFIX):
            continue
        info = (page.get("imageinfo") or [{}])[0]
        meta = info.get("extmetadata", {})
        lic = strip_html(meta.get("LicenseShortName", {}).get("value"))
        if not OK_LICENSE.match(lic or ""):
            continue
        if info.get("width", 0) < 800 or info.get("height", 0) < 600:
            continue
        restrictions = strip_html(meta.get("Restrictions", {}).get("value"))
        if restrictions:  # kişilik hakkı, ticari marka vb. kısıt varsa atla
            continue
        author = strip_html(meta.get("Artist", {}).get("value")) or "Bilinmiyor"
        return dict(
            # thumb.wikimedia.org yerine aynı yolu sunan upload.wikimedia.org kullan.
            thumb=info["thumburl"].split("?")[0].replace(
                "://thumb.wikimedia.org/", "://upload.wikimedia.org/"),
            source=info["descriptionurl"],
            author=author[:120],
            license=lic,
            licenseUrl=strip_html(meta.get("LicenseUrl", {}).get("value")),
            title=page["title"],
        )
    return None


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    credits_path = OUT / "credits.json"
    credits = json.loads(credits_path.read_text(encoding="utf-8")) if credits_path.exists() else {}
    for cid, q in QUERIES.items():
        if cid in credits and (ROOT / credits[cid]["asset"]).exists():
            continue
        time.sleep(2)  # Commons API hız sınırı
        try:
            hit = find(q)
        except Exception as e:  # ağ hatası: devam et, eksik olarak raporla
            print(f"[{cid}] HATA {e}")
            continue
        if not hit:
            print(f"[{cid}] uygun lisanslı görsel bulunamadı ({q})")
            continue
        try:
            raw = download(hit["thumb"])
        except Exception as e:
            print(f"[{cid}] İNDİRME HATASI {e}")
            continue
        time.sleep(3)
        im = Image.open(io.BytesIO(raw)).convert("RGB")
        # 3:4 kapak oranına merkezden kırp, 600x800 kaydet.
        w, h = im.size
        tw = min(w, int(h * 3 / 4))
        th = int(tw * 4 / 3)
        im = im.crop(((w - tw) // 2, (h - th) // 2, (w - tw) // 2 + tw, (h - th) // 2 + th))
        im = im.resize((600, 800), Image.LANCZOS)
        asset = f"assets/covers/{cid}.jpg"
        im.save(ROOT / asset, quality=82, optimize=True, progressive=True)
        credits[cid] = dict(
            asset=asset, source=hit["source"], author=hit["author"],
            license=hit["license"],
            attribution=f"{hit['title'].removeprefix('File:')} — {hit['author']}, {hit['license']}"
                        + (f" ({hit['licenseUrl']})" if hit["licenseUrl"] else "")
                        + ", Wikimedia Commons üzerinden. Kırpılıp yeniden boyutlandırıldı.",
        )
        print(f"[{cid}] {hit['license']} — {hit['source']}")
        credits_path.write_text(json.dumps(credits, ensure_ascii=False, indent=1), encoding="utf-8")
    missing = [c for c in QUERIES if c not in credits]
    print(f"Tamamlanan: {len(credits)}/{len(QUERIES)}; eksik: {missing}")
    return 0 if not missing else 2


if __name__ == "__main__":
    sys.exit(main())
