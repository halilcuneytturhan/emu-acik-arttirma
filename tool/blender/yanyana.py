"""python yanyana.py cikti.png yukseklik a.png b.png ... : görüntüleri yan yana koyar."""
import sys
from PIL import Image
h = int(sys.argv[2]); ims = [Image.open(f).convert('RGB') for f in sys.argv[3:]]
ims = [i.resize((i.width * h // i.height, h), Image.LANCZOS) for i in ims]
o = Image.new('RGB', (sum(i.width + 10 for i in ims), h), 'white'); x = 0
for i in ims: o.paste(i, (x, 0)); x += i.width + 10
o.save(sys.argv[1])
