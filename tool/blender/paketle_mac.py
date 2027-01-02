"""Maç çizimlerini atlaslara toplar: assets/salon/{kafa,top,seyirci,tus,cim,parke}.webp"""
import os
import numpy as np
from PIL import Image
from mac_render import KAFA, ACI, KARE
H = os.path.dirname(os.path.abspath(__file__)); O = f'{H}/out/mac'; A = f'{H}/../../assets/salon'
RENKLI = {'goz', 'maske', 'boya'}


def ac(p):
    return Image.open(f'{O}/{p}.png').convert('RGBA')


def boyanir(ims, tepe):
    """Gri katman: uygulamada renkle çarpılır; parlak yerleri [tepe] olsun."""
    a = [np.asarray(i).astype(float) for i in ims]
    g = np.concatenate([x[..., :3].mean(-1)[x[..., 3] > 200] for x in a if (x[..., 3] > 200).any()])
    k = tepe / np.percentile(g, 80)
    out = []
    for x in a:
        v = np.clip(x[..., :3].mean(-1, keepdims=True) * k, 0, 255)
        out.append(Image.fromarray(np.concatenate([v, v, v, x[..., 3:]], -1).astype('uint8')))
    return out


def yaz(im, ad, q=86):
    im.save(f'{A}/{ad}.webp', quality=q, alpha_quality=90, method=6)
    print(ad, im.size, os.path.getsize(f'{A}/{ad}.webp') // 1024, 'KB')


t = Image.new('RGBA', (128 * ACI, 128 * len(KAFA)))
for j, k in enumerate(KAFA):
    f = [ac(f'kafa/{k}_{a:02d}') for a in range(ACI)]
    if k not in RENKLI:
        f = boyanir(f, 238)
    for a, i in enumerate(f):
        t.paste(i, (a * 128, j * 128))
yaz(t, 'kafa')
TOP = ['futbol', 'yama', 'basket', 'voley', 'tenis', 'hentbol', 'sutopu']
t = Image.new('RGBA', (96 * KARE, 96 * len(TOP)))
for j, k in enumerate(TOP):
    f = [ac(f'top/{k}_{a:02d}') for a in range(KARE)]
    if k in ('futbol', 'yama'):
        f = boyanir(f, 236)
    for a, i in enumerate(f):
        t.paste(i, (a * 96, j * 96))
yaz(t, 'top')
# Seyirci: üst satır oturan, alt satır kolları havada; 0. sütun gövde. En altta
# beyaz şerit: dokusuz üçgenler (basamak, duvar) oradan okur.
t = Image.new('RGBA', (96 * 9, 144 * 2 + 16))
for p, g in enumerate(boyanir([ac('seyirci/govde0'), ac('seyirci/govde1')], 232)):
    t.paste(g, (0, 144 * p))
    for i in range(8):
        t.paste(ac(f'seyirci/bas{p}{i // 2}{i % 2}'), (96 * (i + 1), 144 * p))
t.paste((255, 255, 255, 255), (0, 288, 96 * 9, 304))
yaz(t, 'seyirci')
# Tuşlar: halka, kubbe, parlak (256), yatak (320), topuz (192)
t = Image.new('RGBA', (256 * 3 + 320 + 192, 320))
p = np.asarray(ac('tus/parlak')).astype(float)
v = np.clip((p[..., :3].mean(-1) - 40) * 1.25, 0, 255) * p[..., 3] / 255
par = Image.fromarray(np.dstack([np.full(v.shape + (3,), 255), v]).astype('uint8'))
for x, i in zip((0, 256, 512, 768, 1088), (ac('tus/halka'), boyanir([ac('tus/kubbe')], 232)[0], par, ac('tus/yatak'), ac('tus/topuz'))):
    t.paste(i, (x, 0))
yaz(t, 'tus', 90)
# Çim: yalnız ışık-gölge; koyusu siyah, açığı beyaz örtü olarak serilir
c = np.asarray(ac('zemin/cim').convert('L')).astype(float)
c = (c - np.median(c)) / c.std()
al = np.clip(np.abs(c) * np.where(c < 0, 46, 30), 0, 120)
w = np.where(c < 0, 0, 255)
yaz(Image.fromarray(np.dstack([w, w, np.where(c < 0, 0, 190), al]).astype('uint8')), 'cim', 55)
pk = np.asarray(ac('zemin/parke').convert('RGB')).astype(float)  # dikişler simsiyah değil, koyu ceviz
yaz(Image.fromarray(np.maximum(pk, (104, 66, 38)).astype('uint8')), 'parke', 84)
