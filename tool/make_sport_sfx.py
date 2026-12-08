"""Basketbol ve tenis maçlarına özel sesleri sentezler (özgün, harici ses yok).

  python3 tool/make_sport_sfx.py   # assets/sfx/dribble, swish, rim, buzzer, racket, applause, bounce_tennis
"""
import sys, wave
import numpy as np

SR = 32000
OUT = sys.argv[1] if len(sys.argv) > 1 else "assets/sfx"
rng = np.random.default_rng(7)


def write(name, x, gain=0.85):
    x = x / max(1e-9, np.max(np.abs(x))) * gain
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def band(x, lo, hi, soft=0.15):
    f = np.fft.rfftfreq(len(x), 1 / SR)
    X = np.fft.rfft(x)
    m = 1 / (1 + np.exp(-(f - lo) / (lo * soft + 1))) * 1 / (1 + np.exp((f - hi) / (hi * soft + 1)))
    return np.fft.irfft(X * m, len(x))


def t_(dur):
    return np.arange(int(dur * SR)) / SR


# Basketbol topu parkede: tok, rezonanslı "dum"
t = t_(0.22)
x = np.sin(2 * np.pi * (140 - 60 * t) * t) * np.exp(-t * 24)
x += np.sin(2 * np.pi * 420 * t) * np.exp(-t * 60) * 0.35
x += band(rng.standard_normal(len(t)), 800, 4000) * np.exp(-t * 120) * 0.5
write("dribble", x, 0.8)

# File sesi (swish): yumuşak hışırtı
t = t_(0.45)
x = band(rng.standard_normal(len(t)), 1800, 9000) * np.interp(t, [0, 0.05, 0.2, 0.45], [0, 1, 0.5, 0])
write("swish", x, 0.6)

# Çembere çarpma: metalik "klang"
t = t_(0.6)
x = sum(np.sin(2 * np.pi * f * t) * np.exp(-t * d) * a for f, d, a in [(520, 6, 1), (1310, 9, 0.6), (2270, 12, 0.4), (3460, 16, 0.25)])
x += band(rng.standard_normal(len(t)), 1500, 6000) * np.exp(-t * 80) * 0.6
write("rim", x, 0.6)

# Süre bitti kornası
t = t_(1.1)
x = np.sign(np.sin(2 * np.pi * 233 * t)) * 0.6 + np.sign(np.sin(2 * np.pi * 311 * t)) * 0.4
x = band(x, 150, 2500) * np.interp(t, [0, 0.03, 1.0, 1.1], [0, 1, 1, 0])
write("buzzer", x, 0.55)

# Raket vuruşu: kısa, parlak "pok"
t = t_(0.14)
x = np.sin(2 * np.pi * 900 * t) * np.exp(-t * 55) + np.sin(2 * np.pi * 1900 * t) * np.exp(-t * 80) * 0.5
x += band(rng.standard_normal(len(t)), 1500, 7000) * np.exp(-t * 150) * 0.7
write("racket", x, 0.8)

# Tenis topu kortta sekiyor
t = t_(0.1)
x = np.sin(2 * np.pi * 260 * t) * np.exp(-t * 70) + band(rng.standard_normal(len(t)), 600, 3000) * np.exp(-t * 140) * 0.5
write("bounce_tennis", x, 0.6)

# Tenis seyircisi alkışı: kibar, dağınık alkış
n = int(2.4 * SR)
x = np.zeros(n)
for _ in range(700):
    i = rng.integers(0, n - 1200)
    L = rng.integers(250, 800)
    x[i:i + L] += rng.standard_normal(L) * np.exp(-np.linspace(0, 9, L)) * rng.random()
x = band(x, 700, 8000) * np.interp(np.arange(n) / n, [0, 0.08, 0.5, 1], [0, 1, 0.7, 0])
write("applause", x, 0.7)
