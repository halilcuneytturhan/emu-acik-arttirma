"""Halısaha maçının stadyum seslerini sentezler (özgün, harici ses yok).

  python3 tool/make_crowd_sfx.py   # assets/sfx/crowd_*.wav, whistle*.wav, kick.wav

Kalabalık sesi: çok sayıda "ses" (bant geçiren gürültü + yavaş genlik
dalgalanması) üst üste bindirilir; FFT ile filtrelenir. numpy gerekir.
"""
import sys, wave
import numpy as np

SR = 32000
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/sfx"
rng = np.random.default_rng(42)


def write(name, x, gain=0.85):
    x = x / max(1e-9, np.max(np.abs(x))) * gain
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def band(x, lo, hi, soft=0.15):
    """FFT ile yumuşak kenarlı bant geçiren filtre."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X = np.fft.rfft(x)
    m = 1 / (1 + np.exp(-(f - lo) / (lo * soft + 1))) * 1 / (1 + np.exp((f - hi) / (hi * soft + 1)))
    return np.fft.irfft(X * m, len(x))


def formant(x, centers, width=0.25):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X = np.fft.rfft(x)
    m = sum(a * np.exp(-((f - c) / (c * width)) ** 2) for c, a in centers)
    return np.fft.irfft(X * m, len(x))


def slow_lfo(n, rate, depth, seed):
    r = np.random.default_rng(seed)
    pts = max(4, int(n / SR * rate) + 2)
    ctrl = r.random(pts)
    lfo = np.interp(np.linspace(0, pts - 1, n), np.arange(pts), ctrl)
    return 1 - depth + depth * lfo


def crowd_bed(dur, voices=40, seed=0):
    n = int(dur * SR)
    out = np.zeros(n)
    for v in range(voices):
        noise = rng.standard_normal(n)
        c = 350 + (v * 97) % 1400
        voice = formant(noise, [(c, 1.0), (c * 2.3, 0.4)], width=0.35)
        out += voice * slow_lfo(n, 1.5 + (v % 5) * 0.4, 0.8, seed * 100 + v)
    out = band(out, 180, 4200)
    return out


def loopable(x, fade=1.0):
    k = int(fade * SR)
    head, tail = x[:k], x[-k:]
    t = np.linspace(0, 1, k)
    body = x[k:-k].copy()
    mixed = tail * (1 - t) + head * t
    return np.concatenate([body, mixed])


def env(n, points):
    """[(zaman_oranı, genlik)] noktalarından zarf."""
    xs, ys = zip(*points)
    return np.interp(np.linspace(0, 1, n), xs, ys)


# 1) Sürekli tribün uğultusu (döngü)
bed = loopable(crowd_bed(9.0, voices=48, seed=1))
write("crowd_loop", bed, gain=0.6)

# 2) "Ooo!" — gole yakın vuruş: yükselip düşen ünlü sesi
n = int(1.8 * SR)
x = np.zeros(n)
for v in range(36):
    noise = rng.standard_normal(n)
    c = 420 + (v * 37) % 260
    x += formant(noise, [(c, 1.0), (c * 1.9, 0.35), (2600, 0.08)], width=0.12)
pitch_env = env(n, [(0, 0.0), (0.18, 1.0), (0.55, 0.85), (1, 0.0)])
x = band(x, 200, 3000) * pitch_env
write("crowd_ooh", x)

# 3) Gol: patlayan kükreme + alkış + düdük sesleri
n = int(4.2 * SR)
roar = crowd_bed(4.2, voices=60, seed=7)
roar = roar + band(rng.standard_normal(n), 800, 6000) * 0.6
roar *= env(n, [(0, 0.0), (0.04, 1.0), (0.45, 0.9), (0.75, 0.55), (1, 0.0)])
claps = np.zeros(n)
for _ in range(900):
    i = rng.integers(int(0.1 * SR), n - 2000)
    L = rng.integers(200, 700)
    claps[i:i + L] += rng.standard_normal(L) * np.exp(-np.linspace(0, 8, L)) * rng.random()
claps = band(claps, 900, 7000) * env(n, [(0, 0), (0.1, 0.4), (0.5, 0.7), (1, 0)])
horns = np.zeros(n)
t = np.arange(n) / SR
for f0, start in [(330, 0.5), (392, 1.1), (330, 1.9), (440, 2.4)]:
    seg = (t > start) & (t < start + 0.45)
    horns += np.where(seg, np.sign(np.sin(2 * np.pi * f0 * t)) * 0.15, 0)
horns = band(horns, 250, 2500)
write("crowd_goal", roar + claps * 1.2 + horns)

# 4) Yuhalama/hayal kırıklığı: rakip gol atınca alçalan uğultu
n = int(2.2 * SR)
x = np.zeros(n)
for v in range(30):
    noise = rng.standard_normal(n)
    x += formant(noise, [(260 + (v * 23) % 180, 1.0), (600, 0.3)], width=0.15)
x = band(x, 120, 2000) * env(n, [(0, 0), (0.15, 1), (0.7, 0.6), (1, 0)])
write("crowd_groan", x)

# 5) Hakem düdüğü: kısa ve üçlü uzun (maç sonu)
def whistle(dur):
    m = int(dur * SR)
    tt = np.arange(m) / SR
    trill = 1 + 0.035 * np.sign(np.sin(2 * np.pi * 28 * tt))
    s = np.sin(2 * np.pi * 2950 * trill * tt) + 0.3 * np.sin(2 * np.pi * 5900 * trill * tt)
    s += band(rng.standard_normal(m), 2500, 4500) * 0.25
    return s * env(m, [(0, 0), (0.05, 1), (0.9, 1), (1, 0)])

write("whistle", np.concatenate([whistle(0.45), np.zeros(int(0.1 * SR))]), gain=0.7)
gap = np.zeros(int(0.12 * SR))
write("whistle_end", np.concatenate([whistle(0.35), gap, whistle(0.35), gap, whistle(0.9)]), gain=0.7)

# 6) Topa vuruş: tok bir "pat"
m = int(0.18 * SR)
tt = np.arange(m) / SR
kick = np.sin(2 * np.pi * 95 * tt) * np.exp(-tt * 38) + band(rng.standard_normal(m), 300, 3000) * np.exp(-tt * 70) * 0.8
write("kick", kick, gain=0.8)
