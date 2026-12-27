"""App Store görselleri: ham ekranları (tool/shots/store_test.dart) başlıklı
çerçeveye koyar. Çıktı: docs/magaza/appstore_N.png (1290x2796, 6.9") ve
yüklenecek JPG setleri: docs/magaza/yukle_6_9, yukle_6_5, yukle_6_3."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / 'tool/shots/out'
OUT = ROOT / 'docs/magaza'
W, H = 1290, 2796
FONT = ROOT / 'assets/fonts/Inter-900.ttf'
FONT2 = ROOT / 'assets/fonts/Inter-600.ttf'
GOLD = (244, 205, 94)
SETS = {'yukle_6_9': (1290, 2796), 'yukle_6_5': (1284, 2778), 'yukle_6_3': (1179, 2556)}

SHOTS = [
    ('7_football', 'Kur ve Oyna:\nsahaya çık!', 'Açık artırma bitince maç başlar', ((24, 100, 40), (6, 32, 12))),
    ('8_combat', 'Ringe çık,\ngüçlü olan kazansın', 'Hayvanlar, dinozorlar, savaşçılar', ((130, 40, 20), (40, 10, 6))),
    ('2_auction', 'Teklif ver,\nrakibini geç!', '20 EMU ile en güçlü 5\'liyi kur', ((30, 70, 52), (8, 24, 18))),
    ('11_penalty', 'Penaltılarda\nkaleci sensin!', 'Yönünü seç, atla, kurtar', ((60, 96, 24), (18, 30, 6))),
    ('9_common', 'Ortak Oyuncu:\nilk basan cevaplar', 'Online, botla ya da aynı telefonda', ((24, 62, 140), (6, 14, 44))),
    ('10_water', 'Havuzda da\nmaç var!', 'Goller yakın çekim tekrarla', ((10, 84, 130), (4, 24, 44))),
    ('3_mystery', 'Gizemli modda\nsadece ipucu var', 'Ne aldığını satıştan sonra öğren', ((70, 34, 110), (20, 8, 36))),
    ('1_home', 'Kategorini seç,\naçık artırma başlasın!', 'Arkadaşlarınla ya da botlara karşı', ((92, 18, 36), (24, 6, 12))),
    ('5_categories', 'Futboldan oyunlara\n100+ kategori', 'Ara, seç, hemen oyna', ((20, 90, 70), (6, 30, 22))),
    ('6_modes', '7 farklı\noyun modu', 'Açık artırma, tek kişilik, düello', ((110, 80, 20), (34, 22, 4))),
]


def gradient(top, bottom):
    img = Image.new('RGB', (W, H), top)
    px = img.load()
    for y in range(H):
        t = y / (H - 1)
        c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(W):
            px[x, y] = c
    return img


def rounded(im, r):
    mask = Image.new('L', im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, im.size[0] - 1, im.size[1] - 1), r, fill=255)
    out = Image.new('RGBA', im.size)
    out.paste(im, (0, 0), mask)
    return out


def make(name, title, sub, colors, n):
    bg = gradient(*colors).convert('RGBA')
    d = ImageDraw.Draw(bg)
    f1 = ImageFont.truetype(str(FONT), 104)
    f2 = ImageFont.truetype(str(FONT2), 50)
    y = 150
    for line in title.split('\n'):
        w = d.textlength(line, font=f1)
        d.text(((W - w) / 2, y), line, font=f1, fill=(255, 255, 255))
        y += 122
    w = d.textlength(sub, font=f2)
    d.text(((W - w) / 2, y + 20), sub, font=f2, fill=GOLD)

    shot = Image.open(RAW / f'store_raw_{name}.png').convert('RGB')
    scale = 0.78
    sw, sh = int(W * scale), int(H * scale)
    shot = rounded(shot.resize((sw, sh), Image.LANCZOS), 64)
    sx, sy = (W - sw) // 2, H - sh - 110
    # Gölge ve ince altın kenar.
    shadow = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((sx, sy + 24, sx + sw, sy + sh + 24), 64, fill=(0, 0, 0, 150))
    bg = Image.alpha_composite(bg, shadow.filter(ImageFilter.GaussianBlur(30)))
    frame = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(frame).rounded_rectangle((sx - 10, sy - 10, sx + sw + 10, sy + sh + 10), 72, fill=(*GOLD, 255))
    bg = Image.alpha_composite(bg, frame)
    bg.alpha_composite(shot, (sx, sy))
    out = bg.convert('RGB')
    out.save(OUT / f'appstore_{n}.png', optimize=True)
    for folder, size in SETS.items():
        (OUT / folder).mkdir(exist_ok=True)
        out.resize(size, Image.LANCZOS).save(OUT / folder / f'{n}.jpg', quality=92, subsampling=0)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    for i, (name, title, sub, colors) in enumerate(SHOTS, 1):
        make(name, title, sub, colors, i)
        print('docs/magaza/appstore_%d.png' % i)
