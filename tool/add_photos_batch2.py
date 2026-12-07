"""2. görsel paketi: milli takım bayrakları (kamu malı), mitolojik yaratıklar
(eski eserler), genel araç türleri. Marka/model ve gerçek kişiler bilerek yok."""
import json, re, sys, time
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from find_item_photos import LIST, MATCHES, get
import urllib.parse

FLAGS = {"Arjantin": "Argentina", "Fransa": "France", "İspanya": "Spain", "İngiltere": "England",
         "Brezilya": "Brazil", "Almanya": "Germany", "Portekiz": "Portugal", "Hollanda": "the Netherlands",
         "İtalya": "Italy", "Belçika": "Belgium", "Hırvatistan": "Croatia", "Uruguay": "Uruguay",
         "Türkiye": "Turkey", "Fas": "Morocco", "Japonya": "Japan", "Kolombiya": "Colombia",
         "Senegal": "Senegal", "ABD": "the United States", "Meksika": "Mexico",
         "Güney Kore": "South Korea", "İsviçre": "Switzerland", "Danimarka": "Denmark"}
TERMS = {
    "mythic_creatures": {"Ejderha": "European dragon", "Anka kuşu": "Phoenix (mythology)", "Zümrüdüanka": "Simurgh",
        "Kraken": "Kraken", "Hidra": "Lernaean Hydra", "Minotor": "Minotaur", "Medusa": "Medusa",
        "Grifon": "Griffin", "Pegasus": "Pegasus", "Tek boynuzlu at": "Unicorn", "Sfenks": "Sphinx",
        "Kerberos": "Cerberus", "Tepegöz": "Cyclops", "Şahmeran": "Shahmaran", "Kitsune": "Kitsune",
        "Golem": "Golem", "Behemot": "Behemoth", "Leviathan": "Leviathan", "Kentaur": "Centaur",
        "Harpi": "Harpy", "Tulpar": "Tulpar", "Basilisk": "Basilisk"},
    "all_terrain": {"Kar motosikleti": "Snowmobile", "Paletli kar aracı": "Snowcat", "Hovercraft": "Hovercraft",
        "Amfibi araç": "Amphibious vehicle", "Sürat teknesi": "Motorboat", "Yelkenli": "Sailboat",
        "Helikopter": "Helicopter", "Hafif deniz uçağı": "Floatplane", "Arazi motosikleti": "Motocross",
        "ATV (dört tekerli motosiklet)": "All-terrain vehicle", "Elektrikli dağ bisikleti": "Mountain bike",
        "Denizaltı (mini)": "Midget submarine", "Sıcak hava balonu": "Hot air balloon",
        "Kızak ve köpek takımı": "Dog sled", "Deve kervanı": "Camel train", "Kano": "Canoe",
        "Monster truck": "Monster truck", "Pickup (çift kabin)": "Pickup truck",
        "Kamp karavanı (4x4)": "Overlanding"},
}


def page_image(title):
    q = urllib.parse.urlencode(dict(action="query", format="json", formatversion="2", titles=title,
                                    prop="pageimages", piprop="name", pilicense="free", redirects="1"))
    p = get("https://en.wikipedia.org/w/api.php?" + q)["query"]["pages"][0]
    img = p.get("pageimage")
    return ("File:" + img) if img and re.search(r"\.(jpe?g|png)$", img, re.I) else None


cat = json.loads((Path(__file__).parent.parent / "assets/data/catalog.json").read_text(encoding="utf-8"))
wanted = json.loads(LIST.read_text(encoding="utf-8"))
matches = json.loads(MATCHES.read_text(encoding="utf-8"))
have = {w["item"] for w in wanted}
for c in cat["categories"]:
    for it in c["items"]:
        iid, name = it["id"], it["name"]
        if iid in have:
            continue
        f = None
        if c["id"] == "national_teams" and name in FLAGS:
            f = f"File:Flag of {FLAGS[name]}.svg"
        elif name in TERMS.get(c["id"], {}):
            f = page_image(TERMS[c["id"]][name])
            time.sleep(0.3)
        else:
            continue
        matches[iid] = {"wiki": "manual", "file": f} if f else {}
        if f:
            wanted.append({"item": iid, "file": f})
        print(iid, "->", f)
LIST.write_text(json.dumps(wanted, ensure_ascii=False, indent=1), encoding="utf-8")
MATCHES.write_text(json.dumps(matches, ensure_ascii=False, indent=1), encoding="utf-8")
