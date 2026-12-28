"""Geri sayım ve fotoğraf gelişi müziği ile tek kalabalıklı tribün.

  python tool/ses/muzik.py <paketlerin klasörü> [çıktı klasörü]   # numpy, scipy, ffmpeg

Notalar burada yazılıdır (özgün); çalgılar earshot'tan gelir (bkz. KAYNAK.md).
Ton, açık artırma müziğiyle aynıdır (Si bemol / Sol minör), üst üste binince
çakışmaz. arttirma.py'den sonra çalıştırılır: tribün dosyalarının üstüne yazar.
"""
import subprocess
from scipy.signal import fftconvolve
from lab import *

O = (sys.argv[2] if len(sys.argv) > 2 else 'assets/sfx') + '/'
rnd = np.random.default_rng(7)

# ---------------------------------------------------------------- müzik
_c = {}
def nota(ins, key, d, kok=72):
    """[ins] kaydını [key] notasında, [d] saniye sonra sönecek biçimde verir."""
    if ins not in _c: _c[ins] = src('e:' + ins)
    x = pad(rs(_c[ins] / np.abs(_c[ins]).max(), 2 ** ((key - kok) / 12)), d)
    return fade(x, .001, d * .45)

def salon(x, sn=1.3, islak=.2):
    """İki kulakta farklı, tizleri yumuşak küçük konser salonu yankısı."""
    n = int(sn * SR); t = np.arange(n) / SR; out = []
    for k in range(2):
        ir = lp(hp(rnd.standard_normal(n), 250), 4200) * np.exp(-t * 6.9 / sn)
        ir[:int(.012 * SR)] = 0
        w = fftconvolve(x[k], ir / np.sqrt((ir ** 2).sum()))[:x.shape[1]]
        out.append(x[k] + w * islak)
    return np.array(out)

def cal(olaylar, L, tepe, islak=.2, son=.5):
    """olaylar: (saniye, ses, güç, yön -1..1)."""
    y = np.zeros((2, int(L * SR)))
    for t, x, g, yon in olaylar:
        i = int(t * SR); x = x[:y.shape[1] - i]; a = (yon + 1) * np.pi / 4
        y[0, i:i + len(x)] += x * g * np.cos(a) * 1.414
        y[1, i:i + len(x)] += x * g * np.sin(a) * 1.414
    y = salon(y, islak=islak)
    y = np.array([lp(hp(k, 45), 9000) for k in y]); m = int(son * SR)
    y[:, -m:] *= np.cos(np.linspace(0, np.pi / 2, m)) ** 2
    return y / np.abs(y).max() * tepe

def yaz(n, y):
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-', '-c:a', 'pcm_s16le', '-map_metadata', '-1', O + n + '.wav'],
                   input=y.T.astype(np.float32).tobytes(), check=True)

def alt(key, d): return lp(nota('note-upright_bass', key, d, 50), 900)   # kayıt Re3
def vurus(key, d): return lp(nota('timpani-hit', key, d, 49.38), 1400)   # kayıt Do#3'ten biraz tiz
def yayli(keys, d, a=.25):
    x = sum(nota('pad-strings', k, d, 60) for k in keys) / len(keys); n = int(a * SR)
    x[:n] *= np.linspace(0, 1, n) ** 1.5
    return lp(x, 2600)

# 3, 2, 1: her sayıda bir basamak çıkan piyano, altında yumuşak timpani
for n, (us, bas) in {'count_3': (65, 53), 'count_2': (67, 55), 'count_1': (70, 58)}.items():
    yaz(n, cal([(0, nota('note-grand_piano', us, 1.0), .55, -.15), (0, nota('note-grand_piano', us - 12, 1.0), .5, .15),
                (.004, nota('note-celesta', us + 12, .9), .14, .3), (0, vurus(bas - 12, .9), .35, 0), (0, alt(bas, .9), .4, 0)], 1.0, .6))
# BAŞLA: Mi bemol majör dokuzlu akor açılır, hafif zil
akor = [(0, nota('note-grand_piano', k, 1.9), .34, p) for k, p in ((55, -.3), (58, -.1), (62, .1), (65, .3), (70, .2))]
arp = [(.03 + i * .045, nota('note-harp', k, 1.5), .2 + i * .02, -.5 + i * .2) for i, k in enumerate((63, 67, 70, 74, 77, 82))]
yaz('go', cal(akor + arp + [(0, vurus(39, 1.6), .8, 0), (0, alt(51, 1.6), .5, 0), (0, yayli((63, 67, 70), 1.9, .12), .35, 0),
                            (0, lp(pad(src('e:cymbal-orchestral'), 1.8), 6500), .1, .2)], 2.0, .72, .26, .8))
# Fotoğraf geliyor: yukarı süzülen arp, Si bemol akorunda konar, çelesta parıltısı
arp = [(i * .062, nota('note-harp', k, 1.6), .26 + i * .035, -.55 + i * .18) for i, k in enumerate((58, 62, 65, 70, 72, 74, 77))]
kon = [(.44, nota('note-felt_piano', k, 1.6), .3, p) for k, p in ((58, -.2), (65, 0), (70, .1), (74, .2))]
yaz('intro', cal(arp + kon + [(0, yayli((58, 62, 65), 2.1, .4), .42, 0), (.44, alt(46, 1.5), .5, 0),
                              (.46, nota('note-celesta', 82, 1.4), .2, .35), (.60, nota('note-celesta', 89, 1.3), .13, .5)], 2.1, .62, .28, .9))

# ---------------------------------------------------------------- tribün
# Tek kayıt, tek kalabalık. Kayıt kendi üstüne kaydırılıp serilir: tek tek
# seçilen sesler erir, uzaktan gelen düz bir uğultu kalır.
ham = src('opengameart/crowd-1'); ham = even(ham[int(.8 * SR):], .4)
def ser(L, kat=14, tiz=1500, bas=130, k=1.0):
    n = int(L * SR); c = int(1.5 * SR); y = np.zeros(n)
    for _ in range(kat):
        x = rs(ham, k * rnd.uniform(.93, 1.05)); x = np.tile(loop(x, len(x) / SR - 1.6, 1.5), 3)
        i = rnd.integers(0, len(x) - n - c - 1); y += loop(x[i:i + n + c], L, 1.5)
    return hp(lp(lp(y, tiz), tiz * 1.6), bas)

bed = ser(16)
# Süzgecin ısındığı ilk an da döngüye girsin diye baş ve son yeniden kaynatılır
bed = loop(np.concatenate([bed, bed[int(.5 * SR):int(2.5 * SR)]])[int(.5 * SR):], 14, 1.5)
save(O + 'crowd_loop.wav', rms(bed, .10), 22050)

def kabar(L, a, b, tepe, **o):
    """Aynı kalabalık [a] saniyede yükselir, [b] saniyede yatışır."""
    x = ser(L + .5, **o)[int(.5 * SR):][:int(L * SR)]; n = len(x); e = np.ones(n); i = int(a * SR); j = int(b * SR)
    e[:i] = np.sin(np.linspace(0, np.pi / 2, i)) ** 2; e[-j:] = np.cos(np.linspace(0, np.pi / 2, j)) ** 2
    return peak(x * e, tepe)
save(O + 'crowd_goal.wav', kabar(3.6, .35, 2.4, .6, tiz=2300, k=1.12), 32000)
save(O + 'crowd_ooh.wav', kabar(1.8, .3, 1.2, .45, tiz=1700, k=1.05), 32000)
save(O + 'crowd_groan.wav', kabar(2.2, .3, 1.6, .45, tiz=1000, k=.86), 32000)
# Alkış: tek salon, sert tizleri alınmış, yumuşak girip çıkar
a = lp(even(cut(src('opengameart/applause-1'), 4, 2.6), .3), 3200); n = int(.25 * SR); a[:n] *= np.linspace(0, 1, n)
save(O + 'applause.wav', fade(peak(a, .4), .01, 1.4), 32000)
print(sorted(used))
