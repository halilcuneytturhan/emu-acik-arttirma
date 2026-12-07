"""Futbol kulüpleri için özgün piksel armalar üretir (gerçek armaların kopyası değildir).

Yalnızca kulüp renkleri kullanılır; şekil ve desenler uydurmadır.
Çıktı: assets/items/club_<id>.png ve assets/items/credits.json kaydı.
Çalıştır: python3 tool/make_club_crests.py && python3 tool/build_catalog.py
"""
import json
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
W = '#F4F1E8'; R = '#C8102E'; Y = '#F2C200'; N = '#1B2A5C'; K = '#151515'
B = '#2F6FD6'; L = '#7EC8F0'; D = '#7A1F3D'; G = '#C9A227'
CLUBS = {  # id: (renkler, desen, simge)
    'real_madrid': ([W, G], 'band', 'crown'),
    'fc_barcelona': ([N, D], 'vstripe', 'ball'),
    'manchester_city': ([L, W], 'half', 'ring'),
    'liverpool': ([R, R], 'plain', 'star'),
    'arsenal': ([R, W], 'chevron', 'star'),
    'bayern_munih': ([R, W], 'diamond', 'ring'),
    'paris_saint_germain': ([N, R], 'band', 'star'),
    'inter': ([K, B], 'vstripe', 'ring'),
    'ac_milan': ([R, K], 'vstripe', 'star'),
    'juventus': ([K, W], 'vstripe', 'crown'),
    'borussia_dortmund': ([Y, K], 'plain', 'ring'),
    'atletico_madrid': ([R, W, N], 'vstripe', 'star'),
    'galatasaray': ([Y, R], 'half', 'star'),
    'fenerbahce': ([Y, N], 'vstripe', 'ball'),
    'besiktas': ([K, W], 'half', 'star'),
    'trabzonspor': ([D, L], 'vstripe', 'ball'),
    'benfica': ([R, W], 'chevron', 'star'),
    'fc_porto': ([B, W], 'band', 'crown'),
    'ajax': ([W, R], 'band', 'ring'),
    'chelsea': ([B, B], 'plain', 'crown'),
    'manchester_united': ([R, K], 'chevron', 'ball'),
    'napoli': ([L, L], 'plain', 'ring'),
    'bayer_leverkusen': ([R, K], 'diamond', 'star'),
}
ICONS = {
    'star': ["...#...", "...#...", "#######", ".#####.", "..###..", ".##.##.", "##...##"],
    'ball': [".#####.", "##.#.##", "#.###.#", "##.#.##", "#.###.#", "##.#.##", ".#####."],
    'ring': [".#####.", "##...##", "#.....#", "#..#..#", "#.....#", "##...##", ".#####."],
    'crown': ["#..#..#", "##.#.##", "#######", "#######", "#.#.#.#", "#######", "......."],
    'bird': ["..##...", ".####..", "######.", "..#####", "..####.", ".#..#..", "#....#."],
}
S = 24


def hexc(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def inside(x, y):  # kalkan biçimi
    if y < 3 or y > 21 or x < 3 or x > 20:
        return False
    if y > 13:
        w = 9 - (y - 13) * 1.1
        return abs(x - 11.5) <= w
    return True


def lum(c):
    return 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]


def crest(cols, pat, icon):
    cs = [hexc(c) for c in cols]
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    px = img.load()
    for y in range(S):
        for x in range(S):
            if not inside(x, y):
                continue
            edge = not all(inside(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if edge:
                px[x, y] = hexc(G)
                continue
            if pat == 'vstripe':
                c = cs[(x // 3) % len(cs)]
            elif pat == 'half':
                c = cs[0] if x < 12 else cs[1]
            elif pat == 'band':
                c = cs[1] if 8 <= y <= 11 else cs[0]
            elif pat == 'chevron':
                c = cs[1] if abs(x - 11.5) + 6 < y < abs(x - 11.5) + 10 else cs[0]
            elif pat == 'diamond':
                c = cs[(x + y) // 3 % 2] if len(cs) > 1 else cs[0]
            else:
                c = cs[0]
            px[x, y] = c
    # simge, ortada koyu bir rozet üstünde
    ox, oy = 8, 9
    ink = hexc(G) if icon == 'crown' else hexc(W)
    rows = ICONS[icon]
    on = {(x, y) for y, r in enumerate(rows) for x, ch in enumerate(r) if ch == '#'}
    for x, y in on:  # koyu kontur
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                if (x + dx, y + dy) not in on:
                    px[ox + x + dx, oy + y + dy] = hexc(K)
    for x, y in on:
        px[ox + x, oy + y] = ink
    return img.resize((384, 384), Image.NEAREST)


def main():
    cpath = ROOT / 'assets/items/credits.json'
    credits = json.loads(cpath.read_text(encoding='utf-8'))
    for cid, (cols, pat, icon) in CLUBS.items():
        out = f'assets/items/club_{cid}.png'
        crest(cols, pat, icon).save(ROOT / out)
        credits[f'football_clubs.{cid}'] = dict(
            asset=out, source='', author='EMU Açık Artırma', license='Özgün çizim',
            attribution='Oyun için çizilmiş özgün piksel arma; kulübün resmî arması değildir.')
    cpath.write_text(json.dumps(credits, ensure_ascii=False, indent=1), encoding='utf-8')
    print(len(CLUBS), 'arma')


if __name__ == '__main__':
    main()
