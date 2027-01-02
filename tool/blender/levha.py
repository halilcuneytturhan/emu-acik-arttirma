"""Önizleme: verilen PNG'leri tek levhada gösterir. python levha.py cikti.png a.png b.png ..."""
import sys
from PIL import Image
fs = sys.argv[2:]; n = min(14, max(6, len(fs) // 10 + 1)); s = 100
im = Image.new('RGB', (n * s, -(-len(fs) // n) * s), (38, 30, 26))
for i, f in enumerate(fs):
    t = Image.open(f).convert('RGBA').resize((s, s), Image.LANCZOS)
    im.paste(t, (i % n * s, i // n * s), t)
im.save(sys.argv[1])
