"""Çizimleri uygulamanın okuyacağı hâle getirir: assets/salon/*.webp"""
import os
import numpy as np
from PIL import Image
H = os.path.dirname(os.path.abspath(__file__)); O = f'{H}/out'; A = f'{H}/../../assets/salon'
os.makedirs(A, exist_ok=True)
# İkonlar: 12 sütun, 192 px göz; kenarlarda 4 px boşluk (komşu göz sızmasın).
ad = open(f'{H}/ikonlar.txt').read().split()
C, N = 192, 12
im = Image.new('RGBA', (C * N, C * -(-len(ad) // N)))
for i, k in enumerate(ad):
    im.paste(Image.open(f'{O}/ikon/{k}.png').resize((C - 8, C - 8), Image.LANCZOS), (i % N * C + 4, i // N * C + 4))
im.save(f'{A}/ikon.webp', quality=88, alpha_quality=92, method=6)
# Tokmak: 14 kare yan yana 7x2
k = [Image.open(f'{O}/salon/tokmak_{i:02d}.png') for i in range(14)]
w = k[0].width
t = Image.new('RGBA', (w * 7, w * 2))
for i, f in enumerate(k): t.paste(f, (i % 7 * w, i // 7 * w))
t.save(f'{A}/tokmak.webp', quality=86, method=6)
# Perde: ortalaması orta gri olsun (overlay ile palet rengini bozmaz)
p = np.asarray(Image.open(f'{O}/salon/perde.png').convert('L')).astype(float)
p = np.clip((p - p.mean()) / p.std() * 44 + 118, 8, 236).astype('uint8')
Image.fromarray(p).save(f'{A}/perde.webp', quality=82, method=6)
for f in ('masa', 'kenar', 'takoz', 'cerceve'):
    Image.open(f'{O}/salon/{f}.png').save(f'{A}/{f}.webp', quality=86, method=6)
# Dart tarafındaki göz sırası
s = ''.join(f"  '{k}',\n" for k in ad)
open(f'{H}/../../lib/widgets/salon_ikonlar.dart', 'w').write(
    '// tool/blender/paketle.py üretir; elle değiştirme.\nconst salonIkonlar = [\n' + s + '];\n')
# Harfler: 10 sütun, 160x192 göz
import json
g = json.load(open(f'{O}/harf/gen.json'))
im = Image.new('RGBA', (1600, 192 * -(-len(g) // 10)))
for i in range(len(g)): im.paste(Image.open(f'{O}/harf/{i:02d}.png'), (i % 10 * 160, i // 10 * 192))
im.save(f'{A}/harf.webp', quality=86, method=6)
with open(f'{H}/../../lib/widgets/salon_ikonlar.dart', 'a') as f:
    f.write('\n/// Yaldızlı harfler ve genişlikleri (192 px boya göre).\nconst salonHarfler = <String, double>{\n' + ''.join(f"  '{k}': {v},\n" for k, v in g.items()) + '};\n')
