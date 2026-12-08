"""Her eşya görselinden iki baskın renk çıkarır (arena piksel karakterleri için).

Çıktı: assets/data/item_colors.json  {"assets/items/x.jpg": ["#RRGGBB", "#RRGGBB"]}
Merkezdeki bölge (konu genelde ortada) alınır, k-means ile 4 küme bulunur;
arka plana benzeyen (kenar rengi) küme elenir, en kalabalık iki küme seçilir.
"""
import json, os, sys
import numpy as np
from PIL import Image

root = sys.argv[1] if len(sys.argv) > 1 else '.'
items = os.path.join(root, 'assets/items')
out = {}
rng = np.random.default_rng(1)
for f in sorted(os.listdir(items)):
    if not f.lower().endswith(('.jpg', '.png', '.jpeg', '.webp')):
        continue
    im = Image.open(os.path.join(items, f)).convert('RGB').resize((64, 64))
    a = np.asarray(im, dtype=float)
    edge = np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]]).mean(0)
    px = a[16:48, 16:48].reshape(-1, 3)
    c = px[rng.choice(len(px), 4, replace=False)]
    for _ in range(12):
        lab = ((px[:, None] - c[None]) ** 2).sum(-1).argmin(1)
        c = np.array([px[lab == k].mean(0) if (lab == k).any() else c[k] for k in range(4)])
    counts = np.bincount(lab, minlength=4).astype(float)
    counts[((c - edge) ** 2).sum(1) < 40 ** 2] *= 0.25
    order = counts.argsort()[::-1]
    cols = ['#%02X%02X%02X' % tuple(int(v) for v in c[k]) for k in order[:2]]
    out['assets/items/' + f] = cols
json.dump(out, open(os.path.join(root, 'assets/data/item_colors.json'), 'w'), indent=0)
print(len(out))
