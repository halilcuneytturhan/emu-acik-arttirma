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

# --- Motor sporları ---
# Motor uğultusu (döngü): pistteki araçların karışık sesi, devir dalgalı
n = int(3.0 * SR)
t = np.arange(n) / SR
x = np.zeros(n)
for k, f0 in enumerate([92, 118, 137, 161, 105]):
    wob = 1 + 0.06 * np.sin(2 * np.pi * (0.33 + k * 0.33) * t)  # 3 sn'de tam döngü
    ph = 2 * np.pi * np.cumsum(f0 * wob) / SR
    x += np.sign(np.sin(ph)) * 0.4 + np.sin(2 * ph) * 0.3 + np.sin(3 * ph) * 0.15
x = band(x, 60, 2400) + band(rng.standard_normal(n), 300, 3000) * 0.15
write("engine_loop", x, 0.55)

# Nitro: yükselen devir
t = t_(0.9)
f = 140 + 260 * (t / 0.9) ** 1.4
ph = 2 * np.pi * np.cumsum(f) / SR
x = np.sign(np.sin(ph)) * 0.5 + np.sin(2 * ph) * 0.4
x = band(x, 80, 3500) * np.interp(t, [0, 0.05, 0.75, 0.9], [0, 1, 1, 0])
write("rev", x, 0.6)

# Start ışığı bipi
t = t_(0.18)
write("beep", np.sin(2 * np.pi * 880 * t) * np.interp(t, [0, 0.01, 0.15, 0.18], [0, 1, 1, 0]), 0.5)
t = t_(0.5)
write("beep_go", np.sin(2 * np.pi * 1320 * t) * np.interp(t, [0, 0.01, 0.4, 0.5], [0, 1, 1, 0]), 0.55)

# Çarpışma: tok darbe + metal
t = t_(0.45)
x = np.sin(2 * np.pi * 70 * t) * np.exp(-t * 18) + band(rng.standard_normal(len(t)), 400, 5000) * np.exp(-t * 14) * 0.8
x += sum(np.sin(2 * np.pi * f * t) * np.exp(-t * 10) * 0.2 for f in (730, 1170, 1890))
write("crash", x, 0.75)

# Lastik/çakıl: çimde kayma hışırtısı
t = t_(0.5)
x = band(rng.standard_normal(len(t)), 500, 5000) * np.interp(t, [0, 0.05, 0.4, 0.5], [0, 1, 0.7, 0])
write("skid", x, 0.5)

# Dövüş: yumruk (tok darbe), ağır yumruk, blok (eldiven), gong
t = t_(0.18)
x = np.sin(2 * np.pi * (110 - 50 * t) * t) * np.exp(-t * 30)
x += band(rng.standard_normal(len(t)), 300, 2500) * np.exp(-t * 70) * 0.9
write("punch", x, 0.85)
t = t_(0.32)
x = np.sin(2 * np.pi * (80 - 40 * t) * t) * np.exp(-t * 16)
x += band(rng.standard_normal(len(t)), 200, 3000) * np.exp(-t * 40) * 1.0
write("punch_heavy", x, 0.95)
t = t_(0.14)
x = band(rng.standard_normal(len(t)), 600, 4000) * np.exp(-t * 60) + np.sin(2 * np.pi * 260 * t) * np.exp(-t * 50) * 0.4
write("block", x, 0.6)
t = t_(1.6)
x = sum(np.sin(2 * np.pi * f * t) * np.exp(-t * d) * a for f, d, a in [(740, 2.2, 1), (1480, 3, 0.5), (2010, 4, 0.35), (2960, 5, 0.2)])
write("bell", x, 0.7)

# Atletizm: start tabancası, ayak sesi, engele çarpma
t = t_(0.5)
x = band(rng.standard_normal(len(t)), 200, 6000) * np.exp(-t * 18) + np.sin(2 * np.pi * 90 * t) * np.exp(-t * 25) * 0.8
write("gun", x, 0.9)
t = t_(0.09)
x = band(rng.standard_normal(len(t)), 150, 1500) * np.exp(-t * 70) + np.sin(2 * np.pi * 120 * t) * np.exp(-t * 60) * 0.5
write("step", x, 0.5)
t = t_(0.3)
x = sum(np.sin(2 * np.pi * f * t) * np.exp(-t * d) * a for f, d, a in [(330, 18, 1), (870, 25, 0.5)]) + band(rng.standard_normal(len(t)), 500, 4000) * np.exp(-t * 40) * 0.6
write("hurdle", x, 0.7)

# Yüzme: atlayış (büyük şıpırtı), kulaç (su tokadı)
t = t_(0.7)
x = band(rng.standard_normal(len(t)), 300, 7000) * np.interp(t, [0, 0.02, 0.15, 0.7], [0, 1, 0.5, 0])
x += band(rng.standard_normal(len(t)), 80, 400) * np.exp(-t * 12) * 0.6
write("splash", x, 0.8)
t = t_(0.22)
x = band(rng.standard_normal(len(t)), 600, 6000) * np.interp(t, [0, 0.01, 0.06, 0.22], [0, 1, 0.4, 0])
write("stroke", x, 0.45)
