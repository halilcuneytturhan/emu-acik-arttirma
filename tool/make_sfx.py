"""EMU oyun ses efektlerini sentezler (özgün, harici ses yok).

  python3 tool/make_sfx.py   # assets/sfx/*.wav üretir
"""
import math, random, struct, sys, wave
SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/sfx"

def write(name, samples):
    peak = max(1e-9, max(abs(x) for x in samples))
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(x / peak * 0.85 * 32767)) for x in samples))

def strike(dur, partials, t0=0.0, total=None, noise=0.0, seed=1):
    rnd = random.Random(seed)
    n = int((total or dur + t0) * SR)
    out = [0.0] * n
    s0 = int(t0 * SR)
    for i in range(int(dur * SR)):
        t = i / SR
        v = sum(a * math.exp(-t * d) * math.sin(2 * math.pi * f * t + ph) for f, a, d, ph in partials)
        if t < 0.004:
            v += noise * (rnd.random() * 2 - 1) * (1 - t / 0.004)
        if s0 + i < n:
            out[s0 + i] += v
    return out

def mix(*tracks):
    n = max(len(t) for t in tracks)
    return [sum(t[i] for t in tracks if i < len(t)) for i in range(n)]

# Para fırlatma: parlak, kısa metalik "ting" (uyumsuz kısmi tonlar).
write("coin_toss", strike(0.22, [(2637, 1.0, 22, 0), (4150, 0.55, 30, 1), (6020, 0.3, 45, 2), (8130, 0.15, 60, .5)], noise=0.6))
# Para masaya düşüş: iki kısa çarpma.
land = mix(strike(0.16, [(1850, 1.0, 38, 0), (3020, 0.6, 50, 1), (4710, 0.35, 70, 2)], noise=1.0, total=0.24, seed=2),
           strike(0.12, [(2210, 0.5, 55, 0), (3560, 0.3, 70, 1)], t0=0.06, noise=0.5, total=0.24, seed=3))
write("coin_land", land)
# Süre bitti: yumuşak iki notalı parıltı.
write("timer_done", mix(strike(0.35, [(1318.5, 1, 9, 0), (2637, .25, 14, 0)], total=0.5),
                        strike(0.35, [(1975.5, 1, 9, 0), (3951, .2, 14, 0)], t0=0.11, total=0.5)))
# Tur kazanma: para şıngırtısı + yükselen akor.
tracks = [strike(0.18, [(2000 + 400 * k, 0.6, 35, k), (3300 + 500 * k, 0.3, 50, k)], t0=0.045 * k, noise=0.5, total=0.9, seed=10 + k) for k in range(6)]
tracks += [strike(0.5, [(f, 0.8, 6, 0)], t0=0.28 + 0.07 * j, total=0.9) for j, f in enumerate([1046.5, 1318.5, 1568])]
write("win", mix(*tracks))
