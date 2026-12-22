"""Açılış ekranının melodisi: assets/sfx/acilis.m4a

Notalar bu dosyada yazılıdır (özgün beste); sesler gerçek enstrüman
kayıtlarından oluşan MuseScore General ses bankasından gelir (MIT lisansı).

  apt-get install fluidsynth musescore-general-soundfont ffmpeg
  python3 tool/make_splash_sound.py

Zamanlar lib/screens/intro_screen.dart ile eşlidir (2,6 sn): 0,07 EMU harfleri,
0,85-1,37 altın kemer (arp), 1,37'den başlayıp 0,26 sn arayla beş karakterin
zıplayışı. Ton menü müziğiyle aynıdır (Do majör).
"""
import os, random, struct, subprocess, sys, tempfile

BANK = '/usr/share/sounds/sf3/MuseScore_General_Full.sf3'
OUT = sys.argv[1] if len(sys.argv) > 1 else 'assets/sfx/acilis.m4a'
rnd = random.Random(4)
B = 0.26
T = [0.07 + B * i for i in range(13)]  # T[5]..T[9]: karakterler
# kanal: (program, ses, yön, yankı)
CH = {
    'celesta': (0, 8, 122, 70, 70), 'glock': (1, 9, 84, 84, 80), 'kalimba': (2, 108, 112, 50, 55),
    'marimba': (3, 12, 108, 58, 50), 'harp': (4, 46, 100, 40, 75), 'pizz': (5, 45, 104, 72, 60),
    'yayli': (6, 48, 44, 64, 85),
}
ev = []


def note(ins, t, key, vel, dur=0.5):
    # İnsan eli: birkaç milisaniye ve küçük vuruş farkı
    t = max(0, t + rnd.uniform(-0.005, 0.005))
    c = CH[ins][0]
    ev.append((t, bytes([0x90 | c, key, max(1, min(127, vel + rnd.randint(-4, 4)))])))
    ev.append((t + dur, bytes([0x80 | c, key, 0])))


def drum(t, key, vel):
    ev.append((t, bytes([0x99, key, vel])))
    ev.append((t + 0.3, bytes([0x89, key, 0])))


# EMU harfleri: yumuşak açılış akoru, elle kırılmış gibi
for i, k in enumerate([48, 55, 64, 67]):
    note('harp', T[0] + i * 0.022, k, 62, 1.6)
note('pizz', T[0], 48, 74)
note('celesta', T[0] + 0.02, 76, 66, 0.9)
# Şirin giriş: kalimba soru sorar
for i, (k, v) in enumerate([(67, 66), (72, 72), (71, 62), (74, 70)]):
    note('kalimba', T[1] + i * B, k, v, 0.6)
note('pizz', T[2], 55, 56)
# Altın kemer: arpta yukarı süzülüş
run = [60, 62, 64, 67, 69, 72, 74, 76, 79, 81]
for i, k in enumerate(run):
    note('harp', T[3] + (T[5] - T[3] - 0.03) * (i / len(run)) ** 0.9, k, 40 + i * 3, 1.0)
# Beş karakter zıplar: Fa, Fa, Sol, Sol, Do
for i, (k, v) in enumerate([(69, 80), (72, 84), (71, 82), (74, 88), (76, 96)]):
    t = T[5 + i]
    note('marimba', t, k, v, 0.4)
    note('celesta', t, k + 12, v - 12, 0.7)
    note('pizz', t + 0.004, k, v - 22, 0.3)
for i, k in [(0, 53), (1, 57), (2, 55), (3, 59), (4, 48)]:
    note('pizz', T[5 + i], k, 76, 0.4)
for ks, a, b in [((57, 60, 65), 5, 7), ((59, 62, 67), 7, 9), ((55, 60, 64, 67), 9, 12)]:
    for k in ks:
        note('yayli', T[a] - 0.03, k, 46, T[b] - T[a] + 0.05)
# Bitiş: Do akoru ve küçük bir göz kırpma
for i, k in enumerate([48, 60, 67, 72, 76]):
    note('harp', T[9] + i * 0.018, k, 66, 1.8)
note('glock', T[9], 88, 62, 1.4)
note('celesta', T[10], 91, 80, 0.9)
note('glock', T[10], 91, 50, 0.9)
note('glock', T[11], 96, 72, 1.5)
note('celesta', T[11], 96, 74, 1.2)
# Hafif ritim: shaker ve üçgen
for i in range(5, 10):
    drum(T[i], 82, 30 if i % 2 else 22)
drum(T[9], 81, 34)


def vlq(n):
    out = [n & 127]
    while n := n >> 7:
        out.insert(0, n & 127 | 128)
    return bytes(out)


setup = [(0, b'\xff\x51\x03' + (500000).to_bytes(3, 'big'))]
for c, prog, vol, pan, rev in CH.values():
    setup += [(0, bytes([0xC0 | c, prog]))] + [(0, bytes([0xB0 | c, a, b])) for a, b in ((7, vol), (10, pan), (91, rev))]
setup += [(0, bytes([0xB9, 91, 70])), (0, bytes([0xB9, 7, 80]))]
trk, last = b'', 0
for t, m in setup + sorted(ev, key=lambda e: e[0]):
    tick = round(t * 1920)
    trk += vlq(tick - last) + m
    last = tick
trk += vlq(1920 * 3) + b'\xff\x2f\x00'
with tempfile.TemporaryDirectory() as d:
    mid, wav = os.path.join(d, 'a.mid'), os.path.join(d, 'a.wav')
    with open(mid, 'wb') as f:
        f.write(b'MThd' + struct.pack('>IHHH', 6, 0, 1, 960) + b'MTrk' + struct.pack('>I', len(trk)) + trk)
    subprocess.run(['fluidsynth', '-ni', '-q', '-r', '48000', '-g', '0.7', '-O', 's24', '-T', 'wav', '-F', wav,
                    '-o', 'synth.reverb.room-size=0.55', '-o', 'synth.reverb.level=0.5', '-o', 'synth.reverb.damp=0.35',
                    '-o', 'synth.chorus.active=0', BANK, mid], check=True)
    # Temizlik: alt uğultu kesilir, tizler yumuşatılır, tepeler tutulur, ses seviyesi eşitlenir
    fx = ('highpass=f=70,equalizer=f=280:t=q:w=0.9:g=-3.5,equalizer=f=2600:t=q:w=0.8:g=4,highshelf=f=9000:g=-1.5,'
          'acompressor=threshold=-20dB:ratio=2:attack=15:release=180:makeup=1,'
          'loudnorm=I=-17:TP=-2:LRA=11,atrim=0:4.7,afade=t=out:st=3.3:d=1.4:curve=qsin')
    codec = ['-c:a', 'aac', '-b:a', '160k'] if OUT.endswith('m4a') else []
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', wav, '-af', fx, '-ar', '48000', *codec, '-map_metadata', '-1', OUT], check=True)
