"""Soyut seçenekler için özgün piksel simgeler üretir (fotoğrafı olamayacak konular).

  python tool/make_pixel_icons.py

Motifler: tool/pixel_motifs.py (16x16). Çıktı: assets/items/px_<öğe>.webp (384x384)
ve assets/items/credits.json kaydı (lisans "EMU özgün çizim"; Görsel kaynakları
ekranında listelenmez). Ardından: python tool/build_catalog.py
"""
import colorsys
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).parent))
from pixel_motifs import M  # noqa: E402
from pixel_motifs2 import N as M2  # noqa: E402
from pixel_map2 import ABSTRACT, MAP2, PEOPLE, photo_allowed  # noqa: E402

M.update(M2)

ROOT = Path(__file__).resolve().parent.parent
OWN = "EMU özgün çizim"

BASE = {
    "K": "#1b1b2a", "W": "#ffffff", "w": "#d8dde8", "S": "#8a93a6", "D": "#4a5064",
    "Y": "#ffd23f", "O": "#ff8c2b", "R": "#e8434b", "r": "#9e2330", "P": "#ff8fc8",
    "G": "#4cc76a", "g": "#2a7a40", "U": "#3fa9f5", "u": "#1f5fa8", "C": "#7ef0ff",
    "V": "#a46bff", "v": "#5b2fa8", "N": "#a86b3c", "n": "#6b3f1e", "T": "#f4d6a8",
}
ACC = {  # vurgu rengi adları
    "red": "#e8434b", "orange": "#ff8c2b", "yellow": "#ffd23f", "green": "#4cc76a", "cyan": "#5fd8f0",
    "blue": "#3fa9f5", "purple": "#a46bff", "pink": "#ff7fbf", "white": "#e9edf5", "gray": "#9aa3b5",
    "brown": "#b07a48", "gold": "#f2b632", "teal": "#2fc4a8", "black": "#3a3f52",
}
# kategori zemin renkleri (üst, alt)
BG = {
    "superpowers": ("#2b2a6b", "#121236"), "element_powers": ("#1f4f63", "#0d2230"),
    "daily_powers": ("#2f6b58", "#123228"), "flawed_powers": ("#6b2b4a", "#2e1020"),
    "spells": ("#4a2b6b", "#1d1030"), "own_kingdom": ("#6b552b", "#2e2410"),
    "restaurant": ("#6b3a22", "#2e170c"), "dream_five": ("#225a6b", "#0c2630"),
    "game_room": ("#3a2b6b", "#141030"), "tech_basket": ("#3a4252", "#171a22"),
    "profession_team": ("#3a4252", "#171a22"), "legendary_items": ("#4a2b6b", "#1d1030"),
    "zombie_team": ("#3f4a2b", "#1a2010"), "island_bag": ("#225a6b", "#0c2630"),
    "pirate_crew": ("#1f3f63", "#0b1a2e"), "tale_heroes": ("#6b552b", "#2e2410"),
    "home_appliances": ("#3a4252", "#171a22"), "medieval_army": ("#6b552b", "#2e2410"),
}

# kategori -> {öğe: (motif, vurgu)}
MAP = {
    "superpowers": {
        "ucma": ("wing", "white"), "gorunmezlik": ("ghost", "cyan"), "isinlanma": ("portal", "purple"),
        "zihin_okuma": ("brain", "pink"), "super_guc": ("fist", "red"), "hizli_iyilesme": ("heart", "green"),
        "zaman_durdurma": ("clock", "blue"), "telekinezi": ("hand", "purple"), "super_hiz": ("bolt", "yellow"),
        "sekil_degistirme": ("mask", "teal"), "kuvvet_kalkani": ("shield", "cyan"),
        "hayvanlarla_konusma": ("paw", "brown"), "gelecegi_gorme": ("crystal_ball", "purple"),
        "super_zeka": ("bulb", "yellow"), "kopyalanma": ("twins", "blue"), "duvardan_gecme": ("wall", "brown"),
        "x_isini_gorusu": ("glasses", "cyan"), "su_altinda_nefes": ("fish", "blue"),
        "gece_gorusu": ("moon", "yellow"), "esneklik": ("spring", "orange"), "enerji_emme": ("battery", "green"),
        "yaslanmama": ("hourglass", "gold"),
        "super_isitme": ("ear", "orange"),
        "hava_kontrolu": ("rain_cloud", "blue"),
        "yercekimi_kontrolu": ("apple_down", "purple"),
        "zaman_yolculugu": ("clock", "purple"),
        "boyut_degistirme": ("resize", "teal"),
        "kontrollu_sans": ("clover", "green"),
        "gorunmez_olmadan_gizlenme_kamuflaj": ("leaf", "green"),
        "sonsuz_enerji": ("plug", "yellow"),
    },
    "element_powers": {
        "su": ("drop", "blue"), "toprak": ("mountain", "brown"), "hava": ("wind", "white"),
        "simsek": ("bolt", "yellow"), "buz": ("snowflake", "cyan"), "metal": ("shield", "gray"),
        "isik": ("sun", "yellow"), "bitki": ("leaf", "green"), "lav": ("volcano", "orange"),
        "kum": ("dune", "yellow"), "ses": ("note", "pink"), "manyetizma": ("magnet", "red"),
        "sis": ("cloud", "gray"), "kristal": ("gem", "cyan"), "yercekimi": ("apple_down", "purple"),
        "duman": ("smoke", "gray"), "plazma": ("orb", "pink"), "zehir": ("flask", "green"),
        "hava_durumu": ("rain_cloud", "blue"),
    },
    "daily_powers": {
        "asla_trafik": ("car", "red"), "aninda_temizlik": ("broom", "yellow"),
        "hic_kaybolmayan_esyalar": ("key", "gold"), "mukemmel_uyku": ("bed", "blue"),
        "aninda_dil_ogrenme": ("speech", "blue"), "sinirsiz_sarj": ("battery", "green"),
        "mukemmel_yemek": ("pot", "gray"), "hizli_okuma": ("book", "red"), "park_yeri_bulma": ("parking", "blue"),
        "hava_durumunu_bilme": ("rain_cloud", "blue"), "aninda_giyinme": ("shirt", "teal"),
        "kuyruk_atlama": ("shoe", "orange"), "unutmamak": ("brain", "pink"), "saglikli_kalmak": ("heart", "red"),
        "bitki_yetistirme": ("sprout", "green"), "aninda_ulasim_5_km": ("portal", "teal"),
        "hayvan_dostu": ("paw", "orange"), "kusursuz_yon_bulma": ("compass", "red"),
        "ikna_yetenegi": ("handshake", "blue"), "sessiz_komsu": ("house", "green"),
        "hizli_alisveris": ("cart", "red"), "bulasik_yikayan_bakis": ("eye", "blue"),
        "asla_gec_kalmama": ("clock", "green"),
        "hic_usumeme": ("flame", "orange"),
        "aninda_sarj_olan_telefon": ("phone", "green"),
        "bitmeyen_buzdolabi": ("fridge", "cyan"),
        "kiyafet_asla_kirismaz": ("shirt", "blue"),
        "mukemmel_sac": ("comb", "pink"),
        "sivrisinekler_isirmaz": ("mosquito", "cyan"),
        "hic_bitmeyen_kahve": ("cup", "brown"),
    },
    "flawed_powers": {
        "sadece_geceleri_ucma": ("moon", "yellow"), "sadece_gordugun_yere_isinlanma": ("portal", "purple"),
        "gorunmezlik_ama_golgen_gorunur": ("ghost", "gray"), "zihin_okuma_ama_hep_acik": ("brain", "pink"),
        "super_guc_ama_10_saniye": ("fist", "red"),
        "zaman_durdurma_ama_sen_de_yaslanirsin": ("hourglass", "gold"),
        "hayvanlarla_konusma_ama_sadece_boceklerl": ("paw", "green"),
        "gelecegi_gorme_ama_sadece_5_saniye": ("crystal_ball", "purple"),
        "hizli_kosma_ama_durmasi_zor": ("shoe", "orange"), "telekinezi_ama_sadece_1_kg": ("hand", "purple"),
        "duvardan_gecme_ama_giysiler_gecmez": ("shirt", "teal"),
        "iyilesme_ama_aciyi_iki_kat_hissetme": ("heart", "green"), "ucma_ama_1_metre_yukseklik": ("wing", "white"),
        "kopyalanma_ama_kopyalar_tembel": ("twins", "blue"), "dil_ogrenme_ama_aksanla": ("speech", "blue"),
        "su_altinda_nefes_ama_karada_nefes_zor": ("fish", "blue"),
        "sekil_degistirme_ama_sadece_hayvanlara": ("mask", "teal"),
        "gormek_icin_gozunu_kapatma": ("eye", "purple"), "sansli_olma_ama_her_gun_degil": ("star", "yellow"),
        "kuvvet_kalkani_ama_hareket_edemezsin": ("shield", "cyan"),
        "super_hafiza_ama_unutmak_imkansiz": ("book", "purple"), "aninda_uyku_ama_istemsiz": ("bed", "blue"),
        "ucma_ama_sadece_geri_geri": ("wing", "gray"),
        "gorunmezlik_ama_sadece_biri_bakmazken": ("ghost", "purple"),
        "super_hiz_ama_sadece_pazartesileri": ("bolt", "yellow"),
        "ates_eli_ama_soguk_ates": ("cold_flame", "cyan"),
        "zihin_okuma_ama_sadece_kedilerin": ("cat", "orange"),
        "isinlanma_ama_hep_3_metre_sola": ("portal", "orange"),
        "yenilmezlik_ama_gidiklanma_zaafi": ("feather", "pink"),
        "super_guc_ama_sadece_sag_elinle": ("fist", "orange"),
    },
    "spells": {
        "kalkan_buyusu": ("shield", "purple"), "iyilestirme_buyusu": ("heart", "green"),
        "ates_topu": ("flame", "orange"), "gorunmezlik_pelerini_buyusu": ("ghost", "purple"),
        "isinlanma_buyusu": ("portal", "pink"), "zaman_geri_sarma": ("hourglass", "blue"),
        "dondurma_buyusu": ("snowflake", "cyan"), "cagirma_buyusu": ("scroll", "red"),
        "ucma_buyusu": ("wing", "purple"), "donusum_buyusu": ("mask", "purple"), "simsek_buyusu": ("bolt", "cyan"),
        "illuzyon_buyusu": ("eye", "pink"), "kilit_acma_buyusu": ("key", "gold"), "isik_buyusu": ("sun", "yellow"),
        "uyku_buyusu": ("moon", "purple"), "hiz_buyusu": ("shoe", "yellow"),
        "gercek_soyletme_buyusu": ("speech", "purple"), "firtina_cagirma": ("rain_cloud", "gray"),
        "tas_deri": ("mountain", "gray"), "kehanet_buyusu": ("crystal_ball", "cyan"),
        "bitki_buyusu": ("leaf", "green"), "lanet_kirma": ("wand", "gold"),
        "su_yuruyusu": ("drop", "blue"),
        "sessizlik_buyusu": ("mic", "purple"),
        "dil_buyusu": ("speech", "teal"),
        "kara_buyu_kalkani": ("shield", "black"),
        "toprak_sarsintisi": ("mountain", "brown"),
        "hafiza_silme": ("brain", "blue"),
        "klon_buyusu": ("twins", "purple"),
        "yavaslatma_buyusu": ("snail", "purple"),
    },
    "own_kingdom": {
        "guclu_ordu": ("sword", "gray"), "bilge_danisman": ("scroll", "red"),
        "verimli_tarim_arazisi": ("wheat", "yellow"), "altin_madeni": ("coins", "gold"),
        "saglam_kale": ("castle", "gray"), "ticaret_limani": ("anchor", "gray"),
        "adil_yasa_sistemi": ("scales", "gold"), "kutuphane_ve_okul": ("book", "blue"),
        "guclu_donanma": ("ship", "white"), "istihbarat_agi": ("eye", "red"), "saglik_evleri": ("heart", "red"),
        "ustalar_loncasi": ("hammer", "gray"), "su_kemerleri": ("arch", "gray"),
        "muttefik_krallik": ("handshake", "blue"), "pazar_meydani": ("sack", "brown"), "yol_agi": ("road", "gray"),
        "sanatcilar_ve_senlikler": ("theater", "yellow"), "ambar_ve_erzak_deposu": ("wheat", "orange"),
        "atli_haberciler": ("envelope", "red"), "gozcu_kuleleri": ("tower", "gray"),
        "veraset_duzeni": ("crown", "gold"), "bilim_akademisi": ("flask", "cyan"),
    },
    "restaurant": {
        "yildizli_sef": ("chef_hat", "white"), "islek_cadde_konumu": ("road", "gray"),
        "deniz_manzarali_teras": ("palm_sea", "blue"), "ozel_imza_tarif": ("scroll", "red"),
        "dekorasyon_ve_ic_mimari": ("couch", "orange"), "hizli_servis_sistemi": ("bolt", "yellow"),
        "yerel_ciftlik_tedarikcisi": ("wheat", "yellow"), "deneyimli_salon_muduru": ("badge", "gold"),
        "sosyal_medya_pazarlamasi": ("phone", "blue"), "paket_servis_agi": ("envelope", "red"),
        "sarap_ve_icecek_uzmani": ("flask", "red"), "pastane_bolumu": ("tasting", "pink"),
        "acik_mutfak": ("pot", "gray"), "canli_muzik": ("note", "pink"),
        "muhasebe_ve_maliyet_kontrolu": ("chart", "blue"), "sadakat_programi": ("star", "yellow"),
        "mevsimlik_menu": ("leaf", "green"), "odun_atesli_firin": ("flame", "orange"),
        "otopark_ve_vale": ("parking", "blue"), "cocuk_oyun_alani": ("kids", "red"),
        "rezervasyon_uygulamasi": ("phone", "teal"), "tadim_menusu": ("tasting", "white"),
        "gida_guvenligi_sertifikasi": ("badge", "green"),
        "cevrimici_yorum_yonetimi": ("speech", "yellow"),
    },
    "dream_five": {
        "dunya_turu_bileti": ("ticket", "orange"), "sahil_evi": ("beach_house", "blue"),
        "hayalindeki_araba": ("car", "red"), "bir_yil_izin": ("palm_sea", "blue"), "kopek_dostu": ("paw", "brown"),
        "kisisel_sef": ("chef_hat", "white"), "konser_biletleri_yil_boyu": ("ticket", "pink"),
        "yeni_bir_yetenek": ("star", "yellow"), "aile_ve_arkadas_tatili": ("kids", "orange"),
        "ev_kutuphanesi": ("book", "green"), "kisisel_antrenor": ("dumbbell", "gray"),
        "sinirsiz_ucus_karti": ("plane", "white"), "bahceli_dag_evi": ("mountain_house", "red"),
        "gonulluluk_projesi": ("volunteer", "green"), "tekne": ("ship", "white"),
        "kurs_ve_egitim_bursu": ("pen", "yellow"), "uzay_yolculugu_bileti": ("rocket", "white"),
        "evde_temizlik_hizmeti": ("broom", "yellow"), "tam_teknoloji_seti": ("monitor", "blue"),
        "masaj_ve_spa_uyeligi": ("lotus", "pink"), "bahce_ve_sebzelik": ("sprout", "green"),
    },
    "game_room": {
        "playstation_5": ("gamepad", "black"), "oyun_bilgisayari": ("monitor", "purple"),
        "masa_tenisi": ("paddle", "red"), "retro_arcade_makinesi": ("arcade", "purple"),
        "projeksiyon_ve_dev_perde": ("projector", "white"), "puf_ve_oyun_koltuklari": ("couch", "red"),
        "karaoke_seti": ("mic", "gray"), "atari_direksiyonu_ve_koltuk": ("wheel", "gray"),
        "mini_buzdolabi_ve_atistirmalik_kosesi": ("fridge", "white"), "dans_platformu": ("dance", "pink"),
        "neon_isiklandirma": ("neon", "pink"), "kart_oyunlari_masasi": ("cards", "red"),
    },
    "tech_basket": {
        "gurultu_engelleyici_kulaklik": ("headphones", "red"), "kahve_makinesi": ("cup", "brown"),
        "oyun_konsolu": ("gamepad", "black"), "akilli_televizyon": ("tv", "blue"),
        "tasinabilir_sarj_cihazi": ("battery", "green"), "aynasiz_fotograf_makinesi": ("camera", "gray"),
        "akilli_ev_guvenlik_kamerasi": ("cctv", "white"), "bulasik_makinesi": ("dishwasher", "gray"),
    },
    "profession_team": {"avukat": ("scales", "gold"), "urun_yoneticisi": ("chart", "blue"),
                        "finans_direktoru": ("coins", "gold"), "is_gelistirme_uzmani": ("handshake", "blue"),
                        "kullanici_deneyimi_arastirmacisi": ("eye", "blue")},
    "legendary_items": {"altin_post": ("fleece", "gold"), "sihirli_asa": ("wand", "gold")},
    "medieval_army": {"lagimcilar": ("hammer", "gray")},
    "zombie_team": {"avci": ("bow", "brown"), "su_muhendisi": ("drop", "blue")},
    "island_bag": {"pala": ("sword", "gray")},
    "pirate_crew": {"kaptan": ("captain_hat", "white"), "kilic_ustasi": ("sword", "gray")},
    "tale_heroes": {"deli_dumrul": ("sword", "red")},
    "home_appliances": {"buharli_temizleyici": ("steam", "blue")},
}
MAP.update(MAP2)
for _c, _m in ABSTRACT.items():
    MAP.setdefault(_c, {}).update(_m)
FLAWED = {"flawed_powers"}  # sağ alt köşede küçük kırmızı "!" rozeti


def hexrgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def shade(rgb, f):
    hh, ll, ss = colorsys.rgb_to_hls(*(c / 255 for c in rgb))
    ll = max(0, min(1, ll * f if f < 1 else ll + (1 - ll) * (f - 1)))
    return tuple(round(c * 255) for c in colorsys.hls_to_rgb(hh, ll, ss))


def grid(name):
    rows = [r for r in M[name].strip("\n").split("\n")]
    rows = [r[:16].ljust(16, ".") for r in rows][:16]
    pad = 16 - len(rows)
    top = pad // 2
    return ["." * 16] * top + rows + ["." * 16] * (pad - top)


def render(motif, accent, bg, flawed):
    N, PAD, CELL = 16, 3, 17  # 22 hücre x 17 px = 374 px, 384'e ortalanır
    size = 384
    top, bot = hexrgb(bg[0]), hexrgb(bg[1])
    img = Image.new("RGB", (size, size))
    d = ImageDraw.Draw(img)
    for y in range(size):  # basamaklı (pikselli) dikey geçiş
        t = (y // 24) / (size // 24)
        d.line([(0, y), (size, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(top, bot)))
    off = (size - (N + 2 * PAD) * CELL) // 2
    # arka planda hafif yıldız / nokta deseni
    for i, (gx, gy) in enumerate([(1, 2), (19, 4), (3, 18), (20, 19), (11, 1), (1, 11), (20, 12)]):
        c = shade(top, 1.35)
        d.rectangle([off + gx * CELL, off + gy * CELL, off + gx * CELL + CELL - 1, off + gy * CELL + CELL - 1], fill=c)
    a = hexrgb(ACC[accent])
    pal = {k: hexrgb(v) for k, v in BASE.items()}
    pal.update(A=a, B=shade(a, 0.7), L=shade(a, 1.45))
    g = grid(motif)
    # gölge
    for y, row in enumerate(g):
        for x, ch in enumerate(row):
            if ch != ".":
                X, Y = off + (x + PAD) * CELL + 6, off + (y + PAD) * CELL + 6
                d.rectangle([X, Y, X + CELL - 1, Y + CELL - 1], fill=shade(bot, 0.6))
    for y, row in enumerate(g):
        for x, ch in enumerate(row):
            if ch != ".":
                X, Y = off + (x + PAD) * CELL, off + (y + PAD) * CELL
                d.rectangle([X, Y, X + CELL - 1, Y + CELL - 1], fill=pal[ch])
    if flawed:
        badge = ["KKKKK", "KRWRK", "KRWRK", "KRWRK", "KRRRK", "KRWRK", "KKKKK"]
        bx, by = off + 17 * CELL, off + 14 * CELL
        for y, row in enumerate(badge):
            for x, ch in enumerate(row):
                d.rectangle([bx + x * CELL, by + y * CELL, bx + x * CELL + CELL - 1, by + y * CELL + CELL - 1],
                            fill=pal[ch])
    return img


def render_person(motif, accent, name):
    """Branş simgesi üstte, kişinin baş harfleri altta (ikisi de pikselli)."""
    size, cell = 384, 14
    top, bot = (hexrgb(c) for c in tint(accent))
    img = Image.new("RGB", (size, size))
    d = ImageDraw.Draw(img)
    for y in range(size):
        t = (y // 24) / (size // 24)
        d.line([(0, y), (size, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(top, bot)))
    ray = shade(top, 1.12)
    for i in range(-size, size, 96):  # çapraz forma şeridi
        d.polygon([(i, size), (i + 40, size), (i + 40 + size, 0), (i + size, 0)], fill=ray)
    a = hexrgb(ACC[accent])
    pal = {k: hexrgb(v) for k, v in BASE.items()}
    pal.update(A=a, B=shade(a, 0.7), L=shade(a, 1.45))
    ox, oy = (size - 16 * cell) // 2, 6
    for dx, col in ((5, shade(bot, 0.5)), (0, None)):
        for y, row in enumerate(grid(motif)):
            for x, ch in enumerate(row):
                if ch != ".":
                    X, Y = ox + x * cell + dx, oy + y * cell + dx
                    d.rectangle([X, Y, X + cell - 1, Y + cell - 1], fill=col or pal[ch])
    parts = [p for p in name.split("(")[0].replace("The ", "").split() if p]
    ini = "".join(p[0] for p in ([parts[0], parts[-1]] if len(parts) > 1 else parts))
    ini = ini.replace("i", "İ").upper()
    if len(parts) == 1:
        ini = parts[0][:2].replace("i", "İ").upper()
    if ini == "SS":  # tarihî çağrışımı var
        ini = "S"
    font = ImageFont.truetype(str(ROOT / "assets/fonts/Inter-900.ttf"), 19)
    box = font.getbbox(ini)
    m = Image.new("L", (box[2] - box[0], box[3] - box[1]))
    ImageDraw.Draw(m).text((-box[0], -box[1]), ini, fill=255, font=font)
    pc = min(7, 120 // m.height)
    ox, oy = (size - m.width * pc) // 2, 372 - m.height * pc
    for dx, col in ((pc, (20, 20, 30)), (0, hexrgb("#ffe9a8"))):
        for y in range(m.height):
            for x in range(m.width):
                if m.getpixel((x, y)) > 110:
                    X, Y = ox + x * pc + dx, oy + y * pc + dx
                    d.rectangle([X, Y, X + pc - 1, Y + pc - 1], fill=col)
    return img


def tint(accent):
    """Kategori zemini olmayanlarda zemin, vurgu renginin koyusundan üretilir."""
    hh, _, ss = colorsys.rgb_to_hls(*(c / 255 for c in hexrgb(ACC[accent])))
    # motif kendi renginde kaybolmasın: karşıt tona doğru kaydır
    hh = (hh + 0.42) % 1
    return tuple("#%02x%02x%02x" % tuple(round(c * 255) for c in colorsys.hls_to_rgb(hh, l, min(ss, 0.45)))
                 for l in (0.34, 0.15))


def main():
    cat = json.loads((ROOT / "assets/data/catalog.json").read_text(encoding="utf-8"))
    names = {it["id"]: it["name"] for c in cat["categories"] for it in c["items"]}
    cp = ROOT / "assets/items/credits.json"
    credits = json.loads(cp.read_text(encoding="utf-8"))
    n = 0
    for cid, items in MAP.items():
        for key, (motif, accent) in items.items():
            iid = f"{cid}.{key}"
            if iid not in names:
                print("katalogda yok:", iid)
                continue
            if iid in credits and credits[iid].get("license") != OWN and key not in ABSTRACT.get(cid, {}) and photo_allowed(cid, key):
                continue  # gerçek fotoğrafı olanlara dokunma
            asset = f"assets/items/px_{key}_{cid}.webp"
            render(motif, accent, BG.get(cid) or tint(accent), cid in FLAWED).save(ROOT / asset, lossless=True, quality=60, method=3)
            credits[iid] = dict(asset=asset, source="", author="EMU", license=OWN,
                                attribution=f"{names[iid]} — EMU özgün piksel çizimi.")
            n += 1
    hues = ["red", "blue", "green", "orange", "purple", "teal", "gold", "pink", "cyan"]
    for c in cat["categories"]:
        motifs, k = PEOPLE.get(c["id"], ()), 0
        for it in c["items"] if motifs else []:
            iid = it["id"]
            key = iid.split(".", 1)[1]
            if iid in credits and credits[iid].get("license") != OWN and photo_allowed(c["id"], key):
                continue
            motif = motifs[k % len(motifs)]
            asset = f"assets/items/px_{key}_{c['id']}.webp"
            render_person(motif, hues[k % len(hues)], it["name"]).save(ROOT / asset, lossless=True, quality=60, method=3)
            credits[iid] = dict(asset=asset, source="", author="EMU", license=OWN,
                                attribution=f"{it['name']} — EMU özgün piksel çizimi.")
            n, k = n + 1, k + 1
    cp.write_text(json.dumps(credits, ensure_ascii=False, indent=1), encoding="utf-8")
    print(n, "simge üretildi")


if __name__ == "__main__":
    main()
