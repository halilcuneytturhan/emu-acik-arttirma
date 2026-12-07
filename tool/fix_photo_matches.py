"""Yanlış eşleşen görselleri elle verilen İngilizce arama terimiyle yeniden bulur;
terim None ise görsel kaldırılır (seçenek ikonla kalır)."""
import json, sys, time
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from find_item_photos import lookup, LIST, MATCHES

FIX = {
    "dangerous_animals.ic_tayvan_taipani": "Inland taipan",
    "dangerous_animals.ates_karincasi": "Red imported fire ant",
    "fastest_animals.yelken_baligi": "Sailfish", "sea_rulers.yelken_baligi": "Sailfish",
    "fastest_animals.mako_kopek_baligi": "Shortfin mako shark",
    "fastest_animals.yunus": "Common bottlenose dolphin", "sea_rulers.yunus": "Common bottlenose dolphin",
    "cute_animals.yunus": "Common bottlenose dolphin",
    "fastest_animals.kaplan_bocegi": "Tiger beetle",
    "fastest_animals.kara_surmeli_ebabil": "Common swift", "sky_rulers.kara_surmeli": "Common swift",
    "fastest_animals.mavi_yuzgecli_orkinos": "Atlantic bluefin tuna",
    "sea_rulers.barakuda": "Great barracuda",
    "sky_rulers.harpi_kartali": "Harpy eagle", "sky_rulers.gezgin_albatros": "Wandering albatross",
    "sky_rulers.balaban_kizil_sahin": "Saker falcon", "sky_rulers.kartal_baykusu_blakiston": "Blakiston's fish owl",
    "cute_animals.seker_planor": "Sugar glider", "cute_animals.baykus_yavrusu": None,
    "world_cuisine.pad_thai": "Pad thai", "world_cuisine.moussaka": "Moussaka",
    "world_cuisine.butter_chicken": "Butter chicken", "world_cuisine.hamburger": "Hamburger",
    "world_cuisine.falafel": "Falafel",
    "desserts.tulumba": "Tulumba", "desserts.brownie": "Chocolate brownie", "desserts.meyveli_tart": "Fruit tart",
    "street_food.cig_kofte_durum": "Çiğ köfte", "street_food.misir_haslama_kozleme": "Corn on the cob",
    "street_food.banh_mi": "Bánh mì",
    "breakfast.bal_ve_kaymak": "Kaymak", "breakfast.domates_ve_salatalik": None,
    "breakfast.taze_sikilmis_portakal_suyu": "Orange juice", "breakfast.avokadolu_tost": "Avocado toast",
    "world_tour.yeni_zelanda": "Milford Sound", "world_tour.izlanda": "Skógafoss",
    "turkey_tour.bursa_ve_uludag": "Uludağ",
    "iconic_places.eyfel_kulesi": "Eiffel Tower", "iconic_places.taj_mahal": "Taj Mahal",
    "inventions.matbaa": "Printing press", "inventions.atesi_kontrol_etme": "Campfire",
    "inventions.penisilin": "Penicillin",
}

matches = json.loads(MATCHES.read_text(encoding="utf-8"))
wanted = [w for w in json.loads(LIST.read_text(encoding="utf-8")) if w["item"] not in FIX]
for iid, term in FIX.items():
    hit = lookup("en", term) if term else None
    matches[iid] = hit or {}
    if hit:
        wanted.append({"item": iid, "file": hit["file"]})
    print(iid, "->", hit["wiki"] + " | " + hit["file"] if hit else "yok")
    time.sleep(0.4)
MATCHES.write_text(json.dumps(matches, ensure_ascii=False, indent=1), encoding="utf-8")
LIST.write_text(json.dumps(wanted, ensure_ascii=False, indent=1), encoding="utf-8")
