"""Vitrin karakterleri ve giyim parçaları: gerçek 3B modeller.

  python karakter_model.py            -> assets/salon/karakter.bin

Uzay: x sağ, y yukarı, z izleyene. Birim: karakter çizimindeki gövde yarıçapı;
başın merkezi (0,0,0), ayakların bastığı yer y=-1.68.
"""
import json, math, os, struct, sys
import numpy as np
import bpy  # mathutils bununla gelir
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon

HERE = os.path.dirname(os.path.abspath(__file__))
pi, sin, cos = math.pi, math.sin, math.cos
ZK = .92


# ------------------------------------------------------------------ yumurta
def W(y):
    """Gövdenin y yüksekliğindeki yarı eni."""
    q = (y + .45) / (1.45 if y > -.45 else .95)
    return 1.08 * math.sqrt(max(0, 1 - q * q))


def EZ(x, y):
    w = W(y)
    return ZK * math.sqrt(max(0, w * w - x * x))


def egg_n(x, y):
    e = 1e-3
    h = 1.45 if y > -.45 else .95
    n = np.array([x / 1.08 ** 2, (y + .45) / h ** 2, EZ(x, y) / (1.08 * ZK) ** 2])
    return n / np.linalg.norm(n)


# ------------------------------------------------------------------ örgüler: (v, f, n)
def rot(ax, a):
    c, s = cos(a), sin(a)
    return {'x': np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), 'y': np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]),
            'z': np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])}[ax]


def R(*a):
    m = np.eye(3)
    for ax, g in a:
        m = m @ rot(ax, g)
    return m


def yon(n, up=(0, 1, 0)):
    """+z'yi n yönüne çeviren dönüş."""
    n = np.array(n, float) / np.linalg.norm(n)
    x = np.cross(up, n)
    x /= max(1e-6, np.linalg.norm(x))
    return np.stack([x, np.cross(n, x), n], 1)


def normal(v, f):
    n = np.zeros_like(v)
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    k = np.cross(b - a, c - a)
    for i in range(3):
        np.add.at(n, f[:, i], k)
    return n / np.maximum(1e-9, np.linalg.norm(n, axis=1, keepdims=True))


def mesh(v, f):
    v, f = np.asarray(v, float), np.asarray(f, int).reshape(-1, 3)
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    f = f[np.linalg.norm(np.cross(b - a, c - a), axis=1) > 1e-10]
    return v, f


def ters(m):
    return m[0], m[1][:, ::-1]


def disa(m):
    """Kapalı örgünün yüzleri dışa baksın."""
    v, f = m
    a = v - v.mean(0)
    vol = np.einsum('ij,ij->', a[f[:, 0]], np.cross(a[f[:, 1]], a[f[:, 2]]))
    return m if vol > 0 else ters(m)


def tasi(m, t=(0, 0, 0), r=None, s=1.):
    v = m[0] * np.array(s)
    if r is not None:
        v = v @ np.asarray(r).T
    f = m[1]
    if np.ndim(s) and np.prod(s) < 0:
        f = f[:, ::-1]
    return v + np.array(t), f


def ayna(m):
    return tasi(m, s=(-1, 1, 1))


def bir(*ms):
    v, f, o = [], [], 0
    for m in ms:
        v.append(m[0]); f.append(m[1] + o); o += len(m[0])
    return np.concatenate(v), np.concatenate(f)


def izgara(nu, nv, kapali_u=True):
    f = []
    for j in range(nv - 1):
        for i in range(nu if kapali_u else nu - 1):
            a, b = j * nu + i, j * nu + (i + 1) % nu
            f += [(a, b, b + nu), (a, b + nu, a + nu)]
    return f


def ell(c, r, rt=None, nu=18, nv=12):
    r = np.broadcast_to(np.array(r, float), 3)
    v = [(sin(t) * cos(p), cos(t), sin(t) * sin(p)) for t in np.linspace(0, pi, nv) for p in np.arange(nu) * 2 * pi / nu]
    return disa(mesh(*tasi((np.array(v) * r, np.array(izgara(nu, nv))), c, rt)))


def lathe(pr, c=(0, 0, 0), rt=None, s=1., nu=32, kes=50):
    """pr: [(yarıçap, y)] aşağıdan yukarı; keskin köşeler ayrı halka olur."""
    pr = [np.array(p, float) for p in pr]
    runs, cur = [], [pr[0]]
    for i in range(1, len(pr)):
        cur.append(pr[i])
        if i + 1 < len(pr):
            d0, d1 = pr[i] - pr[i - 1], pr[i + 1] - pr[i]
            ca = d0 @ d1 / max(1e-9, np.linalg.norm(d0) * np.linalg.norm(d1))
            if math.degrees(math.acos(np.clip(ca, -1, 1))) > kes:
                runs.append(cur); cur = [pr[i]]
    runs.append(cur)
    ms = []
    for q in runs:
        v = [(r * sin(p), y, r * cos(p)) for r, y in q for p in np.arange(nu) * 2 * pi / nu]
        ms.append(mesh(v, izgara(nu, len(q))))
    return tasi(bir(*ms), c, rt, s)  # aşağıdan yukarı çizilen kesit dışa bakar


def yay(r, a0, a1, c=(0, 0), n=8, ry=None):
    """Kesit için elips yayı (derece)."""
    return [(c[0] + r * cos(math.radians(a)), c[1] + (ry or r) * sin(math.radians(a))) for a in np.linspace(a0, a1, n)]


def boru(p, r, n=8, kapali=False, duz=1., uc=True):
    """Yol boyunca boru; r sayı ya da dizi, duz: kesitin ikinci ekseni."""
    p = np.array(p, float)
    N = len(p)
    r = np.broadcast_to(np.array(r, float), N)
    t = np.roll(p, -1, 0) - np.roll(p, 1, 0) if kapali else np.gradient(p, axis=0)
    t /= np.maximum(1e-9, np.linalg.norm(t, axis=1, keepdims=True))
    u = np.cross(t[0], (0, 0, 1) if abs(t[0][2]) < .9 else (0, 1, 0))
    v = []
    for i in range(N):
        u = u - t[i] * (u @ t[i]); u /= max(1e-9, np.linalg.norm(u))
        w = np.cross(t[i], u)
        v += [p[i] + r[i] * (cos(a) * u + sin(a) * w * duz) for a in np.arange(n) * 2 * pi / n]
    f = izgara(n, N)
    if kapali:
        f += [(a + (N - 1) * n, (a + 1) % n + (N - 1) * n, (a + 1) % n) for a in range(n)] + [(a + (N - 1) * n, (a + 1) % n, a) for a in range(n)]
    elif uc:
        for k, g in ((0, 1), (N - 1, 0)):
            v.append(p[k] + t[k] * r[k] * (.6 if k else -.6)); c = len(v) - 1
            for a in range(n):
                q = (k * n + a, k * n + (a + 1) % n, c)
                f.append(q[::-1] if g else q)
    return disa(mesh(v, f))


def halka(R_, r, c=(0, 0, 0), rt=None, s=1., n=32, m=8, duz=1.):
    return tasi(boru([(R_ * cos(a), 0, R_ * sin(a)) for a in np.arange(n) * 2 * pi / n], r, m, True, duz), c, rt, s)


def capraz(a, b):
    return a[0] * b[1] - a[1] * b[0]


def levha(po, d, c=(0, 0, 0), rt=None, s=1., pah=.02):
    """Çokgeni z yönünde kalınlaştırır; kenarı pahlı."""
    po = np.array(po, float)
    n = len(po)
    if sum(po[i][0] * po[(i + 1) % n][1] - po[(i + 1) % n][0] * po[i][1] for i in range(n)) < 0:
        po = po[::-1]
    e = np.roll(po, -1, 0) - po
    nn = np.stack([e[:, 1], -e[:, 0]], 1); nn /= np.maximum(1e-9, np.linalg.norm(nn, axis=1, keepdims=True))
    k = nn + np.roll(nn, 1, 0); k /= np.maximum(.35, (k * k).sum(1, keepdims=True) / 2)
    ic = po - k * pah
    tr = [tuple(q) for q in tessellate_polygon([[Vector((x, y, 0)) for x, y in ic]])]
    tr = [q if capraz(ic[q[1]] - ic[q[0]], ic[q[2]] - ic[q[0]]) > 0 else q[::-1] for q in tr]
    z = lambda a, h: np.column_stack([a, np.full(n, h)])
    ms = [mesh(z(ic, d / 2), tr), mesh(z(ic, -d / 2), [q[::-1] for q in tr])]
    sh = [z(ic, -d / 2), z(po, -d / 2 + pah), z(po, d / 2 - pah), z(ic, d / 2)]
    for a, b in zip(sh, sh[1:]):
        for i in range(n):  # her kenar ayrı: keskin köşe
            j = (i + 1) % n
            ms.append((np.array([a[i], a[j], b[j], b[i]]), np.array([(0, 1, 2), (0, 2, 3)])))
    return tasi(mesh(*bir(*ms)), c, rt, s)


def dort(nu, nv, fn):
    """Parametrik yüz (tek taraflı): fn(u,v) -> nokta, u,v 0..1."""
    v = [fn(i / (nu - 1), j / (nv - 1)) for j in range(nv) for i in range(nu)]
    return mesh(v, izgara(nu, nv, False))


def one(m):
    """Tek yüzlü örgü ortalama olarak +z'ye baksın."""
    a, b, c = (m[0][m[1][:, i]] for i in range(3))
    return m if np.cross(b - a, c - a)[:, 2].sum() > 0 else ters(m)


def yildiz(s, k=.45, n=5):
    return [(sin(i * pi / n) * (s if i % 2 == 0 else s * k), cos(i * pi / n) * (s if i % 2 == 0 else s * k)) for i in range(2 * n)]


def kalp(s, n=12):
    def bz(a, b, c, d, t): return [(1 - t) ** 3 * a[i] + 3 * (1 - t) ** 2 * t * b[i] + 3 * (1 - t) * t * t * c[i] + t ** 3 * d[i] for i in (0, 1)]
    L = [bz((0, -.85), (-1.5, .1), (-.75, 1.15), (0, .4), t) for t in np.linspace(0, 1, n)]
    return [(x * s, y * s) for x, y in L] + [(-x * s, y * s) for x, y in L[-2:0:-1]]


def daire(r, n=24, ry=None):
    return [(r * cos(a), (ry or r) * sin(a)) for a in np.arange(n) * 2 * pi / n]


def yuvarlak(w, h, r, n=5):
    return [(sx * (w - r) + r * cos(a + o), sy * (h - r) + r * sin(a + o)) for sx, sy, o in ((1, 1, 0), (-1, 1, pi / 2), (-1, -1, pi), (1, -1, 1.5 * pi)) for a in np.linspace(0, pi / 2, n)]


def ser(m, kalk=0.):
    """Düz parçayı gövdenin önüne sarar: z artık yüzeyden yükseklik."""
    v = m[0].copy()
    for p in v:
        w = W(p[1]) * .985
        p[2] = EZ(np.clip(p[0], -w, w), p[1]) + p[2] + kalk
    return v, m[1]


def yuz(x, y, kalk=0.):
    """Gövde yüzeyinde (x,y) noktası ve oraya yatan dönüş."""
    return np.array([x, y, EZ(x, y)]) + egg_n(x, y) * kalk, yon(egg_n(x, y))


def boyun(g, kalk=.0, inis=.96, ust=.16, us=1.6):
    """Omuzların üstünden geçip göğse inen halkanın g açısındaki noktası (0: ön)."""
    y = ust - inis * max(0., cos(g)) ** us
    w = W(y) + kalk
    return np.array([w * sin(g), y, w * cos(g) * ZK])


# ------------------------------------------------------------------ modeller
# parça: (örgü, malzeme, renk, öne alma, öbek)
# malzeme: b gövdenin kendi yüzeyi, p peluş, k kumaş, g parlak, m maden, c cam, e ışıklı
# renk: body belly col acc iris ya da #rrggbb; +x beyaza, -x siyaha; sonda @a saydamlık
# öbek: 0 sabit, 1 sol kol, 2 sağ kol, 3 göz
M = {}


def ekle(ad, *parca):
    M[ad] = [(p + (0., 0)[len(p) - 3:])[:5] if len(p) < 5 else p for p in parca]


INK = '#1E1A24'


def govde():
    th = np.linspace(0, pi, 37)
    pr = [(1.08 * sin(t), -.45 - cos(t) * (1.45 if t > pi / 2 else .95)) for t in th]
    g = lathe(pr, s=(1, 1, ZK), nu=60, kes=200)
    q = lambda u, v: (.74 * v * cos(u * 2 * pi), -.71 + .56 * v * sin(u * 2 * pi), .035 * math.sqrt(max(0, 1 - v ** 6)) - .01)
    karin = one(ser(dort(33, 9, q)))
    ekle('govde', (g, 'b', 'body'), (karin, 'b', 'belly', .1))
    for k, o, ad in ((-1, 1, 'kolsol'), (1, 2, 'kolsag')):
        sh, h = np.array([k * .84, -.04, .04]), np.array([k * 1.47, -.96, .1])
        p = [sh + (h - sh) * t for t in np.linspace(0, 1, 7)]
        kol = boru(p, [.2, .215, .21, .2, .2, .205, .2], 14, uc=False)
        ekle(ad, (bir(kol, ell(h, .215, nu=16, nv=10), ell(sh, .2, nu=14, nv=9)), 'b', 'body', .05, o),
             (ell(h + np.array([k * .05, -.06, .13]), (.13, .12, .1), nu=14, nv=10), 'b', 'belly', .16, o))
    a = ell((.46, -1.47, .2), (.34, .21, .46), nu=20, nv=12)
    a[0][:, 1] = np.maximum(a[0][:, 1], -1.68)
    b = lathe([(.27, -1.5), (.27, -1.2), (.24, -1.0)], (.46, 0, 0), nu=16)
    t = [ell((.46 + x, -1.52, .6), (.095, .1, .09), nu=10, nv=7) for x in (-.18, 0, .18)]
    ekle('ayak', (bir(b, ayna(b)), 'b', 'body-.08', -.12), (bir(a, ayna(a)), 'b', 'body-.08'), (bir(*t, *map(ayna, t)), 'b', 'belly', .1))


def kulaklar():
    for ad, ic in (('cat', '#FFB3C7'), ('gece', '#6C66A8')):
        pr = [(.44, -.1), (.42, .1), (.34, .32), (.23, .55), (.12, .73), (.05, .8), (0, .82)]
        r = R(('z', -.42), ('y', .22))
        e = lathe(pr, (.56, .5, 0), r, (1, 1, .5), 20, 200)
        i = lathe([(.3, .08), (.24, .26), (.15, .46), (.07, .6), (0, .65)], (.57, .5, .13), r, (1, 1, .42), 14, 200)
        ekle('kulak_' + ad, (bir(e, ayna(e)), 'b', 'body'), (bir(i, ayna(i)), 'p', ic, .05))
    e, i = ell((.7, .78, 0), (.33, .33, .2)), ell((.71, .78, .13), (.19, .19, .1))
    ekle('kulak_bear', (bir(e, ayna(e)), 'b', 'body'), (bir(i, ayna(i)), 'b', 'belly', .04))
    r = R(('z', -.14), ('x', -.06))
    e, i = ell((.43, 1.25, -.02), (.225, .6, .15), r, 18, 16), ell((.435, 1.24, .09), (.13, .46, .07), r, 14, 14)
    ekle('kulak_bunny', (bir(e, ayna(e)), 'b', 'body'), (bir(i, ayna(i)), 'p', '#FFB3C7', .04))
    e = ell((.48, .8, .05), (.36, .36, .33))
    ekle('kulak_frog', (bir(e, ayna(e)), 'b', 'body'))
    t = [boru([(x * .2, .85, z * .3), (x * .7 - .02, 1.2, z * .6), (x - .03 + b, 1.2 + h, z)], [.13, .11, .02], 10) for x, h, z, b in ((-.2, .22, .05, -.03), (.08, .42, 0, .05), (.34, .18, -.05, .06))]
    ekle('kulak_chick', (bir(*t), 'b', 'body'))
    a = boru([(.28, .85, 0), (.36, 1.15, 0), (.6, 1.42, 0)], [.06, .045, .04], 8)
    b = ell((.62, 1.47, 0), .16)
    ekle('kulak_alien', (bir(a, ayna(a)), 'b', 'body-.15'), (bir(b, ayna(b)), 'g', '#FF7AB6', .03))
    b = lathe([(0, -.14), (.2, -.14), (.23, -.1), (.23, .1), (.19, .14), (0, .14)], (1.06, 0, 0), R(('z', pi / 2)), nu=18)
    c = lathe([(0, 0), (.1, 0), (.09, .07), (0, .08)], (1.19, 0, 0), R(('z', -pi / 2)), nu=12)
    ekle('kulak_robot', (lathe([(.16, .94), (.16, 1.03), (.05, 1.07), (.045, 1.34), (0, 1.35)], nu=14), 'm', '#AEB9CC'),
         (ell((0, 1.42, 0), .15), 'g', '#FF5A5A', .02), (bir(b, ayna(b)), 'm', '#AEB9CC'), (bir(c, ayna(c)), 'g', '#6CF0FF', .03))


def yuzler():
    def iki(fn):
        m = fn(1)
        return bir(m, ayna(m))
    def goz(w, h, d=.07, kalk=-.01, x=.42, y=.12):
        c, r = yuz(x, y, kalk)
        return lambda k: ell(c, (w, h, d), r, 20, 14)
    def par(dx, dy, s, kalk=.055):  # parlama iki gözde de aynı yanda
        return bir(*[ell(yuz(k * .42 + dx, .12 + dy, kalk)[0], (s, s, s * .6), yuz(k * .42 + dx, .12 + dy)[1], 10, 7) for k in (-1, 1)])
    for ad, w, h in (('0', .175, .225), ('2', .215, .265)):
        ekle('goz' + ad, (iki(goz(w, h)), 'c', INK, .16, 3), (par(-.06, .09, .055), 'e', '#FFFFFF', .24, 3), (par(.06, -.1, .027), 'e', '#FFFFFF', .24, 3))
        ekle('iris' + ad, (iki(goz(w * .74, h * .5, .035, .035, y=.12 - h * .36)), 'c', 'iris', .2, 3))
    ekle('goz_gece', (iki(goz(.175, .225)), 'c', '#FFE27A', .16, 3), (iki(goz(.05, .17, .03, .05)), 'c', INK, .22, 3), (par(-.07, .1, .045), 'e', '#FFFFFF', .25, 3))
    yay_ = lambda s: [yuz(.42 + .16 * cos(a), .06 + s * .15 * sin(a), .02)[0] for a in np.linspace(0, pi, 11)]
    ekle('goz1', (iki(lambda k: boru(yay_(1), .035, 8)), 'c', INK, .16))
    ekle('goz3', (iki(goz(.175, .225)), 'c', INK, .16, 3), (par(.06, -.09, .035), 'e', '#FFFFFF', .24, 3),
         (iki(lambda k: tasi(lathe(yay(1, 5, 90, n=7), nu=20, s=(.2, .2, .11), kes=200), *yuz(.42, .12, .0))), 'b', 'body-.06', .22))
    ekle('goz4', (iki(lambda k: levha(yildiz(.22, .5), .07, *yuz(.42, .12, .03))), 'c', 'iris', .18, 3))
    ekle('goz_robot', (bir(*[levha(yuvarlak(.24, .21, .08), .08, *yuz(k * .42, .12, .02)) for k in (-1, 1)]), 'g', '#15202E', .14, 3),
         (bir(*[levha(yuvarlak(.155, .125, .05), .03, *yuz(k * .42, .12, .07)) for k in (-1, 1)]), 'e', '#6CF0FF', .22, 3))
    for ad, r in (('yanak', '#FF7F9E'), ('yanak_robot', '#FF9A55')):
        c, rr = yuz(.73, -.22, -.012)
        ekle(ad, (iki(lambda k: ell(c, (.16, .095, .035), rr, 16, 8)), 'p', r, .12))
    p = [yuz(x, -.24 - .1 * abs(sin(x / .16 * pi)), .012)[0] for x in np.linspace(-.16, .16, 17)]
    ekle('agiz', (boru(p, .026, 7), 'c', INK, .16))
    ekle('agiz_gece', (boru(p, .026, 7), 'e', '#FFE27A', .16))
    g = ell(yuz(0, -.24, 0)[0], (.19, .1, .2), None, 16, 10)
    g[0][:, 1] = np.where(g[0][:, 1] < -.24, -.24 + (g[0][:, 1] + .24) * 1.5, g[0][:, 1])
    ekle('agiz_gaga', (g, 'g', '#FF9A3C', .14))
    m = levha([(-.32, -.19), *[(x, -.19 - .3 * (1 - (x / .32) ** 2) ** .8) for x in np.linspace(-.29, .29, 13)], (.32, -.19)], .05, pah=.015)
    ekle('agiz_gulus', (ser(m, .005), 'g', '#6B1424', .15), (ser(ell((0, -.41, .03), (.13, .07, .03)), .0), 'g', '#FF7A93', .22))
    b = [boru([yuz(x, y0 + (x - .6) * e, .02 + (x - .6) * .25)[0] for x in np.linspace(.6, .98, 6)], [.015] * 5 + [.005], 5) for y0, e in ((-.16, .1), (-.26, -.12))]
    ekle('biyik', (bir(*b, *map(ayna, b)), 'c', '#5A5060', .2))


def cicek(c, s, r=None, n=5):
    r = np.eye(3) if r is None else r
    a = [ell(np.array(c) + r @ np.array([cos(t) * s * .6, sin(t) * s * .6, 0]), (s * .48, s * .48, s * .22), r, 9, 6) for t in pi / 2 + np.arange(n) * 2 * pi / n]
    return bir(*a), ell(np.array(c) + r @ np.array([0, 0, s * .12]), (s * .36, s * .36, s * .28), r, 9, 6)


def tac(R0, y0, h, c, tas=('#3FA9F5', 'acc', '#3FD07A')):
    """Sivri uçlu taç: dıştan ve içten görünen kalın halka."""
    n = 60
    ust = lambda a: y0 + .18 + (h - .18) * abs(((a * 5 / (2 * pi)) % 1) * 2 - 1) ** 1.3
    A = np.arange(n) * 2 * pi / n
    v = []
    for rr, t in ((R0, 0), (R0 + .03, .5), (R0 + .07, 1), (R0 + .03, 1), (R0 - .04, 0)):
        v += [(rr * sin(a), y0 + (ust(a) - y0) * t, rr * cos(a) * ZK) for a in A]
    g = disa(mesh(v, izgara(n, 5)))
    b = halka(R0 + .03, .065, (0, y0 + .05, 0), s=(1, 1, ZK), n=40)
    u = [a for a in A if abs(((a * 5 / (2 * pi)) % 1)) < 1e-6]
    top = bir(*[ell(((R0 + .05) * sin(a), ust(a) + .03, (R0 + .05) * cos(a) * ZK), .07, nu=12, nv=8) for a in u])
    P = [(bir(g, b), 'm', c, .12), (top, 'm', c + '+.3', .14)]
    for i in range(3):
        P.append((bir(*[ell(((R0 + .05) * sin(a), y0 + .2, (R0 + .05) * cos(a) * ZK), (.075, .09, .05), R(('y', a)), 8, 6) for a in np.arange(9) * 2 * pi / 9 if round(a * 9 / 2 / pi) % 3 == (i + 2) % 3]), 'c', tas[i], .16))
    return P


def ozeller():
    y = ell((0, 0, 0), (.2, .32, .05), None, 14, 10)
    y[0][:, 0] *= np.clip(1.1 - (y[0][:, 1] + .32) * .8, .3, 1)
    ekle('oz_vak_bas', (bir(tasi(y, (.38, 1.28, .02), R(('z', -.5))), tasi(y, (.05, 1.32, -.1), R(('z', .25)), .7)), 'g', '#4CC26A', .05))
    k = ell((1.03, -.5, -.12), (.1, .36, .24), R(('z', .5)))
    ekle('oz_vak', (bir(k, ayna(k)), 'p', '#FFB83A'))
    yap = [ell((cos(a) * .17, 1.06, sin(a) * .17), (.17, .06, .09), R(('y', -a), ('z', .55)), 10, 7) for a in np.arange(8) * pi / 4]
    ekle('oz_vrak_bas', (halka(.3, .05, (0, .98, 0), n=24, duz=.5), 'g', '#3E9C52'), (bir(*yap), 'g', '#FF9EC4', .05), (ell((0, 1.1, 0), .1), 'g', '#FFE066', .07))
    p = np.array([(0, -1.0, -.7), (.35, -1.0, -1.05), (.8, -.75, -1.15), (1.1, -.2, -1.1), (1.15, .3, -1.0), (1.02, .7, -.92)])
    t = np.linspace(0, 5, 21); q = np.column_stack([np.interp(t, range(6), p[:, i]) for i in range(3)])
    q = np.array([q[max(0, i - 2):i + 3].mean(0) for i in range(21)])
    rr = .36 * np.sin(np.linspace(.35, pi - .06, 21)) ** .75
    ekle('oz_kizil', (boru(q[:15], rr[:15], 16, uc=False), 'b', 'body'), (boru(q[14:], rr[14:], 16), 'b', 'belly'),
         (ser(ell((0, -.27, -.01), (.33, .19, .09), None, 18, 10)), 'b', 'belly', .1), (ell(yuz(0, -.13, .08)[0], (.09, .065, .06)), 'c', INK, .25))
    def kask(g, t):
        e0 = math.asin((-.08 - .6 * max(0, cos(g)) ** 1.2) / 1.24)
        e = e0 + (pi / 2 - e0) * t
        return (1.24 * cos(e) * sin(g), .05 + 1.24 * sin(e), 1.24 * cos(e) * cos(g) * ZK)
    ekle('oz_roket_bas', (boru([kask(g, 0) for g in np.arange(48) * 2 * pi / 48], .08, 10, True), 'm', '#E6EAF2', .1),
         (mesh([kask(g, t) for t in np.linspace(0, 1, 16) for g in np.arange(40) * 2 * pi / 40], izgara(40, 16)), 'c', '#9ADCFF@.16', .6),
         (bir(ell((1.14, -.1, .1), (.13, .24, .24)), ell((-1.14, -.1, .1), (.13, .24, .24))), 'm', '#C9D0DC', .3))
    s = [lathe([(0, -.32), (.16, -.32), (.2, -.2), (.2, .26), (.12, .42), (0, .46)], (x, -.72, -1.02), nu=16) for x in (-.24, .24)]
    f = [lathe([(0, -.5), (.06, -.34), (.13, -.12), (.1, 0), (0, .02)], (x, -1.06, -1.02), nu=12, kes=200) for x in (-.24, .24)]
    ekle('oz_roket', (bir(*s), 'm', '#DDE3EC'), (bir(*f), 'e', '#FF9A3C'), (levha(yuvarlak(.3, .17, .06), .07, *yuz(0, -.72, .05)), 'g', '#EEF1F7', .2),
         (bir(*[ell(yuz(x, -.72, .1)[0], .05) for x in (-.14, 0, .14)]), 'e', '#FFD447', .28))
    pel = lambda ic: dort(25, 12, lambda u, v: (lambda w, y, g: (w * sin(g), y, w * cos(g) * ZK))(max(W(.16 - 1.7 * v) + .07, 1.0 + .5 * v) + ic + .035 * sin(u * 40) * v, .16 - 1.7 * v, pi * (.5 + u)))
    a, b = pel(0), pel(-.03)
    n = normal(*a)
    if n[6 * 25 + 12][2] > 0:  # sırtın ortası dışa baksın
        a, b = ters(a), ters(b)
    kz = boru([a[0][11 * 25 + i] for i in range(25)], .045, 7)
    yk = boru([boyun(g, .04, .71, .16, 1.) for g in np.linspace(-pi * .5, pi * .5, 25)], .06, 8)
    ekle('oz_kral', (a, 'k', '#D9304A', .12), (ters(b), 'k', '#C0283D', -.05), (kz, 'm', '#FFD447', .1), (yk, 'm', '#FFD447', .08), (ell(boyun(0, .1, .71, .16, 1.), .1), 'c', '#E5484D', .2))
    ekle('oz_kral_bas', *tac(.52, .78, .52, '#F2C14E', ('#5B8AF5', '#E5484D', '#5B8AF5')))
    ay = [(.17 * cos(a), .17 * sin(a)) for a in np.linspace(.5, 2 * pi - .5, 16)]
    ay += [(.06 + .13 * cos(a), .13 * sin(a)) for a in np.linspace(2 * pi - .85, .85, 12)]
    ekle('oz_gece', (levha(ay, .05, *yuz(0, .58, .03), pah=.01), 'e', '#FFE27A', .15), (bir(*[levha(yildiz(s), .03, *yuz(x, yy, .05), pah=.006) for x, yy, s in ((-.4, -.75, .08), (.35, -.6, .1), (.05, -1.0, .07))]), 'e', '#FFE27A', .2))
    c, r = yuz(0, .62, -.01)
    ekle('oz_zibo', (ell(c, (.13, .16, .06), r), 'c', INK, .16, 0), (ell(yuz(-.04, .68, .05)[0], .04, nu=10, nv=7), 'e', '#FFFFFF', .24), (bir(*[ell(yuz(x, yy, -.01)[0], (.1, .1, .03), yuz(x, yy)[1], 12, 7) for x, yy in ((-.78, -.5), (.82, -.42), (-.62, .5), (.9, -.75))]), 'b', 'body-.2', .08))
    ekle('oz_bip', (levha(yuvarlak(.36, .2, .07), .08, *yuz(0, -.66, .05)), 'g', '#55607A', .16), *[(ell(yuz(x, -.66, .11)[0], .055, nu=10, nv=8), 'e', c, .26) for x, c in ((-.19, '#6CF0FF'), (0, '#FFD447'), (.19, '#FF6B8A'))])
    # Haftanın karakterleri: renklerine uyan küçük takılar
    al = [lathe([(0, -.12), (.13, -.08), (.14, .06), (.07, .26), (0, .4)], (x, yy, z), R(('z', zr)), nu=12, kes=200) for x, yy, z, zr in ((0, 1.1, 0, 0), (-.24, 1.0, 0, .4), (.24, 1.0, 0, -.4))]
    ekle('oz_kor_bas', (bir(*al), 'e', '#FF8A2E'), (tasi(al[0], (0, .02, .07), s=(.55, .95, .6)), 'e', '#FFE27A', .1))
    kr = [lathe([(.1, -.1), (.12, .1), (0, h)], (x, .98, z), R(('z', zr)), nu=6, kes=10) for x, h, z, zr in ((0, .42, 0, 0), (-.24, .3, .05, .35), (.24, .3, -.02, -.35), (.1, .24, .18, -.1))]
    ekle('oz_buzul_bas', (bir(*kr), 'c', '#9FE6FF@.85', .04))
    ck, or_ = cicek((.42, .86, .46), .24, yon((.45, .55, .7)))
    c2, o2 = cicek((.66, .62, .48), .15, yon((.75, .3, .7)))
    ekle('oz_sakura_bas', (bir(ck, c2), 'g', '#FFD3E4', .1), (bir(or_, o2), 'g', '#FF6FA5', .14))
    ekle('oz_neon', (bir(*[boru([boyun(g, .05, 0, yy) for g in np.arange(40) * 2 * pi / 40], .028, 6, True) for yy in (-.5, -.95)]), 'e', '#F2FFFA', .08))
    ekle('oz_altin_bip', (levha(yuvarlak(.36, .2, .07), .08, *yuz(0, -.66, .05)), 'm', '#FFF1C4', .16), (levha(yildiz(.14), .04, *yuz(0, -.66, .11)), 'c', '#E5484D', .26))
    ekle('oz_zumrut', (lathe([(0, -.2), (.2, 0), (.13, .1), (0, .1)], yuz(0, -.62, .04)[0], R(('x', .15)), (1, 1, .5), 8, 10), 'c', '#7CFFC6', .2))
    sm = [(-.05, .36), (.16, .36), (.05, .08), (.2, .08), (-.1, -.36), (-.02, -.04), (-.18, -.04)]
    ekle('oz_simsek', (levha(sm, .07, *yuz(0, -.72, .05)), 'e', '#FF9A1E', .2))


# ------------------------------------------------------------------ şapkalar
def sapkalar():
    o = (1, 1, ZK + .02)
    L = lambda pr, **k: lathe(pr, s=k.pop('s', o), **k)
    dome = lambda r, y0, h, n=12: [(r * 1.0, y0), *yay(r, 0, 90, (0, y0), n, h)]
    yf = lambda y, z, e=0: ((0, y, z), R(('x', -e)))
    # kep
    kep = L(dome(.84, .42, .82), kes=200)
    def siper(u, v):
        a = (u - .5) * pi * .98
        d = .74 + .68 * v * cos(a) ** .55
        return (sin(a) * (.84 + .06 * v), .47 - .05 * v - .1 * (sin(a) ** 2) + .0, max(0, cos(a)) * d + .1)
    s1 = dort(25, 8, siper)
    s1 = s1 if normal(*s1)[90][1] > 0 else ters(s1)
    s2 = ters(tasi(s1, (0, -.05, 0)))
    ek = boru([np.array(siper(u, 1)) - (0, .025, 0) for u in np.linspace(0, 1, 25)], .03, 6)
    dik = bir(*[boru([(.845 * cos(t) * sin(a), .42 + .825 * sin(t), .845 * cos(t) * cos(a) * o[2]) for t in np.linspace(.05, pi / 2, 9)], .012, 5) for a in np.arange(6) * pi / 3 + pi / 6])
    ekle('sapka_cap', (kep, 'k', 'col', .1), (bir(dik, halka(.845, .03, (0, .43, 0), s=o)), 'k', 'col-.25', .12), (bir(s1, s2, ek), 'k', 'col-.12', .14),
         (ell((0, 1.25, 0), (.08, .045, .08)), 'k', 'acc', .14), (levha(yildiz(.19), .06, (0, .78, .8), R(('x', -.42))), 'g', 'acc', .2))
    ekle('sapka_crown', *tac(.68, .5, .66, 'col'))
    def ponpon(c, r):
        m = ell((0, 0, 0), 1, nu=26, nv=18)
        v = m[0] * (1 + .07 * np.sin(m[0][:, :1] * 11) * np.sin(m[0][:, 1:2] * 11 + 1) * np.cos(m[0][:, 2:] * 11))
        return v * r + np.array(c), m[1]
    n = 60
    v = [((r * (1 + .018 * cos(i * pi))) * sin(a), y, r * (1 + .018 * cos(i * pi)) * cos(a) * o[2]) for r, y in yay(.86, 0, 88, (0, .42), 11, .8) for i, a in enumerate(np.arange(n) * 2 * pi / n)]
    ber = disa(mesh(v, izgara(n, 11)))
    v = [((r * (1 + .02 * cos(i * pi))) * sin(a), y, r * (1 + .02 * cos(i * pi)) * cos(a) * o[2]) for r, y in [(.84, .3), (.92, .3), (.96, .4), (.96, .52), (.91, .6), (.84, .6)] for i, a in enumerate(np.arange(n) * 2 * pi / n)]
    ekle('sapka_beanie', (ber, 'k', 'col', .1), (disa(mesh(v, izgara(n, 6))), 'k', 'col-.14', .14), (ponpon((0, 1.3, 0), .19), 'p', 'acc', .14))
    ekle('sapka_bucket', (L([(.8, .45), (.74, .9), (.68, 1.04), (.55, 1.12), (0, 1.14)]), 'k', 'col', .1), (L([(.78, .5), (1.2, .2), (1.22, .24), (1.2, .27), (.79, .58)]), 'k', 'col-.08', .12), (L([(.81, .47), (.825, .47), (.805, .64), (.79, .64)]), 'k', 'acc', .15))
    def fot(ad, ucol, band, r0, h, brim, kal, pinch, ber_=.1):
        d = lathe([(r0, .42), (r0 * .97, .42 + h * .5), (r0 * .88, .42 + h * .85), (r0 * .7, .42 + h), (0, .42 + h * 1.02)], s=o, nu=36)
        for p in d[0]:
            k = np.clip((p[1] - .42) / h, 0, 1)
            p[0] *= 1 - pinch * k * max(0, p[2] / r0)
            p[1] -= k ** 4 * .2 * math.exp(-(p[0] / .18) ** 2) * (1 if k > .8 else 0)
        b = lathe([(r0 - .03, .42), (brim - .05, .38), (brim, .4), (brim - .02, .44), (r0, .48)], s=o, nu=40, kes=70)
        b[0][:, 1] += kal * np.abs(b[0][:, 0]) ** 2.2 - .05 * np.abs(b[0][:, 2]) ** 2
        return [(d, 'k', 'col', .1), (b, 'k', 'col-.1', .12), (lathe([(r0 + .005, .47), (r0 + .03, .47), (r0 + .02, .65), (r0, .65)], s=o, nu=36), 'k', band, .15)]
    ekle('sapka_fedora', *fot('', '', 'acc', .72, .72, 1.2, .06, .2))
    ekle('sapka_cowboy', *fot('', '', 'col-.55', .7, .82, 1.36, .24, .22), (levha(yildiz(.14), .05, (0, .57, .74)), 'm', 'acc', .24))
    ekle('sapka_tophat', (L([(.62, .42), (.6, .8), (.68, 1.5), (.7, 1.56), (.66, 1.6), (0, 1.6)]), 'g', 'col', .1), (L([(.6, .42), (1.0, .4), (1.05, .44), (1.0, .48), (.6, .5)]), 'g', 'col-.1', .12), (L([(.63, .49), (.64, .49), (.625, .74), (.6, .74)]), 'k', 'acc', .15))
    def koni(r, y0, h, c, seritler=None, n=14, egik=0., nu=32):
        fn = lambda t, a: ((r * (1 - t) ** 1.15 + .012) * sin(a) + egik * t * t, y0 + h * t, (r * (1 - t) ** 1.15 + .012) * cos(a) * o[2])
        v = [fn(t, a) for t in np.linspace(0, 1, n) for a in np.arange(nu) * 2 * pi / nu]
        return disa(mesh(v, izgara(nu, n)))
    k = koni(.56, .72, 1.02, 'col', nu=36, n=25)
    i = np.arange(len(k[1])); u, t = (i // 2) % 36, i // 72
    g = (t // 4) % 3
    al_ = lambda m, s: mesh(m[0][np.unique(m[1][s])], np.searchsorted(np.unique(m[1][s]), m[1][s]))
    ekle('sapka_party', *[(al_(k, g == j), 'g', c, .1) for j, c in enumerate(('col', 'acc', '#6CE0FF'))], (ponpon((0, 1.78, 0), .15), 'p', 'acc', .14), (halka(.56, .045, (0, .73, 0), s=o), 'p', '#FFFFFF', .12))
    y = [( -.05, .5, 0), (-.02, .85, 0), (.1, 1.16, 0), (.38, 1.32, .02), (.7, 1.2, .05), (.95, .9, .08), (1.06, .62, .1)]
    tt = np.linspace(0, 6, 19); q = np.column_stack([np.interp(tt, range(7), np.array(y)[:, i]) for i in range(3)]); q = np.array([q[max(0, i - 1):i + 2].mean(0) for i in range(19)])
    ekle('sapka_santa', (boru(q, np.interp(tt, [0, 1, 2, 3, 4, 5, 6], [.8, .72, .52, .36, .25, .16, .1]), 24, uc=False), 'k', 'col', .1), (halka(.84, .15, (0, .47, 0), s=o, n=40, m=10), 'p', 'acc', .14), (ponpon((1.07, .52, .1), .17), 'p', 'acc', .2))
    w = koni(.7, .45, 1.5, 'col', egik=.28)
    yl = []
    for a, t, s in ((-.35, .18, .15), (.5, .3, .11), (-.1, .48, .1), (2.2, .2, .15), (3.6, .35, .12), (4.6, .15, .13)):
        rr = .7 * (1 - t) ** 1.15 + .02
        yl.append(levha(yildiz(s), .03, (rr * sin(a) + .28 * t * t, .45 + 1.5 * t, rr * cos(a) * o[2]), R(('y', a), ('x', -.42)), pah=.008))
    ekle('sapka_wizard', (w, 'k', 'col', .1), (L([(.66, .42), (1.18, .34), (1.22, .38), (1.17, .42), (.66, .5)]), 'k', 'col-.12', .12), (L([(.71, .47), (.73, .47), (.655, .62), (.62, .62)]), 'm', 'acc', .15), (bir(*yl), 'e', 'acc', .2))
    bb = ell((-.1, .82, -.02), (1.0, .34, .94), R(('z', .1)), 30, 16)
    ekle('sapka_beret', (bb, 'k', 'col', .1), (halka(.76, .07, (0, .6, 0), s=o), 'k', 'acc', .14), (boru([(-.18, 1.1, 0), (-.16, 1.2, 0), (-.1, 1.28, 0)], .045, 8), 'k', 'col-.15', .14))
    ar = [(1.1 * cos(a), 1.16 * sin(a), 0) for a in np.linspace(0, pi, 25)]
    def kulaklik(pr, x, c, k): return lathe(pr, (x, .0, 0), R(('z', -pi / 2)), nu=24)
    c1 = lathe([(0, -.16), (.3, -.16), (.34, -.1), (.34, .06), (.28, .13), (0, .13)], (1.16, 0, 0), R(('z', -pi / 2)), nu=24)
    c2 = halka(.25, .09, (1.0, 0, 0), R(('z', -pi / 2)), n=24)
    c3 = lathe([(0, .0), (.17, 0), (.15, .03), (0, .035)], (1.29, 0, 0), R(('z', -pi / 2)), nu=20)
    ekle('sapka_phones', (bir(boru(ar, .085, 10, duz=1.6, uc=False), c1, ayna(c1)), 'g', 'col', .1), (bir(c2, ayna(c2)), 'k', '#15151B', .08), (bir(c3, ayna(c3), boru([(1.17 * cos(a), 1.24 * sin(a), 0) for a in np.linspace(1.0, pi - 1.0, 13)], .035, 7)), 'e', 'acc', .2))
    tah = levha([(1.02, 0), (0, 1.02), (-1.02, 0), (0, -1.02)], .07, (0, 1.06, 0), R(('x', -pi / 2), ('z', .0)), pah=.02)
    ekle('sapka_grad', (L([(.76, .42), (.74, 1.04), (0, 1.05)]), 'k', 'col-.18', .1), (tah, 'k', 'col', .14), (bir(ell((0, 1.12, 0), (.08, .04, .08)), boru([(0, 1.12, 0), (.4, 1.12, .18), (.72, 1.11, .3), (.79, 1.02, .34), (.8, .8, .35)], .025, 7)), 'm', 'acc', .2), (lathe([(.1, -.26), (.07, -.05), (.04, 0), (0, .01)], (.8, .8, .35), nu=12), 'k', 'acc', .22))
    # korsan: önde ve arkada kalkan iki kanat
    def kanat(z):
        def fn(u, v):
            x = (u - .5) * 2.5
            h = .4 + .95 * max(0, 1 - abs(x / 1.27) ** 1.7) ** .8
            return (x, .42 + .1 * abs(x) ** 2 * .3 + (h - .32) * v, z * (ZK * math.sqrt(max(0, .8 - x * x * .48)) + .06 - .16 * v))
        return dort(31, 9, fn)
    a = one(kanat(1)); b = ters(a); c = tasi(a, s=(1, 1, -1)); d = ters(c)
    kv = bir(a, tasi(b, (0, 0, -.06)), c, tasi(d, (0, 0, .06)))
    ue = lambda s: boru([(a[0][8 * 31 + i][0], a[0][8 * 31 + i][1], s * (a[0][8 * 31 + i][2] - .03)) for i in range(31)], .045, 7)
    kk = bir(ell((0, .98, .84), (.17, .16, .07)), levha(yuvarlak(.1, .08, .03), .1, (0, .83, .85)))
    km = [boru([(-s * .28, .68, .9), (s * .28, .9, .88)], .035, 7) for s in (1, -1)]
    ekle('sapka_pirate', (L([(.8, .44), (.74, .9), (.5, 1.08), (0, 1.12)], kes=200), 'k', 'col', .05), (kv, 'k', 'col', .12), (bir(ue(1), ue(-1)), 'm', '#F2C14E', .16), (bir(kk, *km), 'g', 'acc', .26), (bir(*[ell((x, .98, .905), (.045, .05, .03), nu=10, nv=7) for x in (-.07, .07)]), 'c', INK, .34))
    pf = [ell((x * 1.0, yy, z), s, nu=18, nv=12) for x, yy, z, s in ((0, 1.25, 0, .5), (-.42, 1.12, .12, .4), (.42, 1.12, .12, .4), (0, 1.1, .42, .4), (.1, 1.1, -.42, .42), (-.38, 1.12, -.25, .36), (.4, 1.14, -.2, .38))]
    ekle('sapka_chef', (bir(*pf), 'k', 'col', .1), (L([(.74, .4), (.78, .42), (.76, .86), (.72, .9)]), 'k', 'col', .14), (bir(halka(.79, .02, (0, .5, 0), s=o), halka(.775, .02, (0, .8, 0), s=o)), 'k', 'acc', .2))
    yp, or_, yr = {0: [], 1: [], 2: [], 3: []}, [], []
    for i in range(14):
        g = i * 2 * pi / 14
        c = np.array([.84 * sin(g), .5 + .04 * (i % 2), .84 * cos(g) * o[2]])
        q = yon((sin(g), .45, cos(g)))
        a, b = cicek(c + q[:, 2] * .05, .21 if i % 2 == 0 else .17, q)
        yp[i % 4].append(a); or_.append(b)
        yr += [ell(c + q @ np.array([s * .14, -.1, -.03]), (.13, .06, .03), q @ R(('z', s * .5)), 8, 5) for s in (-1, 1)]
    ekle('sapka_flowers', *[(bir(*yp[i]), 'g', c, .14) for i, c in enumerate(('col', '#FFFFFF', '#C9A2FF', '#FF7A6A'))], (bir(*or_), 'g', 'acc', .18), (bir(*yr, halka(.82, .035, (0, .5, 0), s=o)), 'g', '#4FA85A', .08))
    ekle('sapka_halo', (halka(.6, .085, (0, 1.5, 0), R(('x', .28)), n=40, m=12), 'm', 'col+.25', .1), (halka(.6, .03, (0, 1.56, .02), R(('x', .28)), n=40, m=6), 'e', 'acc', .14))
    def boynuz(p, r): 
        t = np.linspace(0, len(p) - 1, 13); return boru(np.column_stack([np.interp(t, range(len(p)), np.array(p)[:, i]) for i in range(3)]), np.interp(t, np.linspace(0, len(p) - 1, len(r)), r), 12)
    h = boynuz([(.42, .66, .1), (.56, 1.0, .12), (.72, 1.2, .12), (.76, 1.46, .1)], [.19, .16, .09, .015])
    ekle('sapka_horns', (bir(h, ayna(h)), 'g', 'col', .08))
    h = boynuz([(.72, .74, 0), (1.05, .78, 0), (1.3, 1.0, 0), (1.34, 1.4, .02)], [.2, .17, .11, .015])
    ekle('sapka_viking', (L(dome(.86, .46, .72), kes=200), 'm', 'col', .1), (bir(L([(.84, .38), (.92, .38), (.92, .56), (.84, .58)]), boru([(0, .46 + .74 * sin(t), .88 * cos(t) * o[2]) for t in np.linspace(.1, pi - .1, 15)], .07, 8), halka(.2, .05, (.74, .74, 0), R(('z', -1.35))), halka(.2, .05, (-.74, .74, 0), R(('z', 1.35)))), 'm', '#C9962E', .13), (bir(h, ayna(h)), 'g', 'acc', .12),
         (bir(*[ell((.93 * sin(g), .47, .93 * cos(g) * o[2]), .045, nu=8, nv=6) for g in np.arange(12) * pi / 6]), 'm', '#FFE9A8', .18))


# ------------------------------------------------------------------ gözlükler
def gozlukler():
    Zf = .97
    def cer(po, r=.05, kapali=True): return lambda k: boru([(k * x, y, Zf - .16 * x * x) for x, y in po], r, 8, kapali)
    def cam(po, d=.03, z=0.): return lambda k: tasi(one_l(po, k, d), (0, 0, z))
    def one_l(po, k, d):
        m = levha([(k * x, y) for x, y in po], d, pah=.008)
        m[0][:, 2] += Zf - .16 * m[0][:, 0] ** 2
        return m
    kay = lambda po, x, y: [(a + x, b + y) for a, b in po]
    iki = lambda f: bir(f(1), f(-1))
    def sap(y=.2, x0=.72, r=.04):
        p = [(x0, y, Zf - .16 * x0 * x0), (.95, y, .68), (1.07, y, .35), (1.09, y, -.05), (1.06, y - .1, -.28)]
        m = boru(p, r, 7)
        return bir(m, ayna(m))
    kop = boru([(x, .17 + .05 * (1 - (x / .18) ** 2), Zf + .0) for x in np.linspace(-.18, .18, 7)], .04, 7)
    L1 = kay(yuvarlak(.28, .22, .1), .44, .11)
    ekle('gozluk_sun', (bir(iki(cer(L1, .06)), sap(.22), kop), 'g', 'col', .3), (iki(cam(L1)), 'c', 'acc@.93', .27))
    L2 = [(.44 + x, .12 + y) for x, y in [(-.27, .2), (.0, .23), (.28, .2), (.32, .05), (.24, -.18), (.06, -.28), (-.12, -.25), (-.25, -.05)]]
    cu = lambda po: [tuple(q) for q in np.array([[np.interp(t, range(len(po) + 1), [p[i] for p in po] + [po[0][i]]) for i in (0, 1)] for t in np.linspace(0, len(po), 29)[:-1]])]
    ekle('gozluk_aviator', (bir(iki(cer(cu(L2), .028)), sap(.24, r=.025), tasi(kop, s=(1, 1, 1)), boru([(x, .33, Zf) for x in (-.2, 0, .2)], .025, 6)), 'm', 'col', .3), (iki(cam(cu(L2))), 'c', 'acc@.9', .27))
    L3 = kay(daire(.26, 24), .43, .12)
    ekle('gozluk_round', (bir(iki(cer(L3, .038)), sap(.18, .67, .03), kop), 'g', 'col', .3), (iki(cam(L3)), 'c', '#DDEBFF@.22', .27))
    L4 = kay(yildiz(.37, .55), .45, .12)
    ekle('gozluk_star', (bir(iki(cer(L4, .045)), sap(.2), kop), 'g', 'col', .3), (iki(cam(L4)), 'c', 'acc@.85', .27))
    def sarma(h, r0, kalk, x0=1.25, kal=.1):
        """Yüzü saran tek parça cam."""
        def fn(u, v):
            a = (u - .5) * 2 * x0
            yy = .12 + h * (v - .5) * 2 * (1 - .35 * abs(u * 2 - 1) ** 3)
            w = W(.12) + kalk - .05 * (2 * v - 1) ** 2
            return (w * sin(a), yy, w * cos(a) * ZK)
        return one(dort(29, 9, fn)), [fn(u, 1) for u in np.linspace(0, 1, 25)] + [fn(1, v) for v in (.66, .33)] + [fn(u, 0) for u in np.linspace(1, 0, 25)] + [fn(0, v) for v in (.33, .66)]
    m, e = sarma(.21, 0, .1)
    n = len(m[1]); i = np.arange(n); u = (i // 2) % 28
    al_ = lambda m, s: mesh(m[0][np.unique(m[1][s])], np.searchsorted(np.unique(m[1][s]), m[1][s]))
    gecis = lambda m, renk, b: [(al_(m, (u * len(renk) // 28) == j), 'c', c, b) for j, c in enumerate(renk)]
    ekle('gozluk_visor', *gecis(m, [f'col~acc~{j / 13:.2f}' for j in range(14)], .28), (boru(e, .035, 7, True), 'g', '#1E1A24', .3))
    m, e = sarma(.27, 0, .15, 1.05)
    bant = boru([(1.13 * sin(a), .12, 1.13 * cos(a) * ZK) for a in np.arange(40) * 2 * pi / 40], .05, 8, True, 2.)
    ekle('gozluk_ski', (bant, 'k', 'col-.35', .1), *gecis(m, [f'#FF7AC8~acc~{j / 7:.2f}' for j in range(7)] + [f'acc~#35C8F0~{j / 7:.2f}' for j in range(1, 8)], .28), (boru(e, .075, 9, True), 'g', 'col', .3))
    u_ = .115
    kut = lambda x, y, w, d=.1: levha([(x * u_, y * u_), ((x + w) * u_, y * u_), ((x + w) * u_, (y - 1) * u_), (x * u_, (y - 1) * u_)], d, (-7 * u_, .12 + 2 * u_, Zf + .02), pah=.006)
    ks, bz = [kut(0, 0, 14)], []
    for k in (1, 8):
        ks += [kut(k, -1, 5), kut(k + 1, -2, 4), kut(k + 2, -3, 2)]
        bz += [kut(k + 1, -1, 1, .13), kut(k + 2, -2, 1, .13)]
    ekle('gozluk_pixel', (bir(*ks, sap(.3, .78, .045)), 'g', 'col', .28), (bir(*bz), 'e', 'acc', .36))
    L5 = kay(kalp(.33), .44, .12)
    ekle('gozluk_heart', (bir(iki(cer(L5, .045)), sap(.22), kop), 'g', 'col', .3), (iki(cam(L5)), 'c', 'acc@.85', .27))
    L6 = kay(yuvarlak(.3, .23, .04, 3), .43, .12)
    ekle('gozluk_cinema', (bir(iki(cer(L6, .06)), sap(.24, r=.045), kop), 'k', 'col', .3), (cam(L6)(-1), 'c', 'acc@.85', .27), (cam(L6)(1), 'c', '#2E8BFF@.85', .27))
    L7 = cu([(.18, .28), (.45, .31), (.84, .46), (.74, .1), (.55, -.1), (.32, -.11), (.18, .05)])
    ekle('gozluk_cat', (bir(iki(cer(L7, .05)), sap(.3, .76), kop), 'g', 'col', .3), (iki(cam(L7)), 'c', 'acc@.6', .27), (bir(*[ell((k * .8, .42, Zf - .03), .035, nu=8, nv=6) for k in (-1, 1)]), 'm', '#FFFFFF', .36))


# ------------------------------------------------------------------ kolyeler
def kolyeler():
    def dizi(n, kalk, **k): return [(g, boyun(g, kalk, **k)) for g in (np.arange(n) + .5) * 2 * pi / n]
    def zincir(r0=.085, r1=.03, n=38, kalk=.03):
        a = []
        for i, (g, p) in enumerate(dizi(n, kalk)):
            t = boyun(g + .01, kalk) - boyun(g - .01, kalk); t /= np.linalg.norm(t)
            d = np.array([sin(g), .15, cos(g)]); d -= t * (d @ t); d /= np.linalg.norm(d)
            m = np.stack([t, d if i % 2 else np.cross(d, t), np.cross(t, d if i % 2 else np.cross(d, t))], 1)
            a.append(halka(r0, r1, p, m, (1.25, 1, .8), 9, 5))
        return bir(*a)
    z = zincir()
    ekle('kolye_chain', (z, 'm', 'col', .14))
    alt, r = yuz(0, -1.0, .07)
    ince = boru([boyun(g, .02) for g in np.arange(48) * 2 * pi / 48], .026, 6, True)
    ekle('kolye_medal', (zincir(.07, .024, 44), 'm', 'col', .14), (lathe([(0, -.03), (.22, -.03), (.24, 0), (.22, .03), (.18, .03), (.17, .02), (0, .02)], alt, r @ R(('x', pi / 2)), nu=28), 'm', 'col', .2), (levha(yildiz(.13), .04, alt + r[:, 2] * .035, r), 'm', 'acc', .28))
    ekle('kolye_pearl', (bir(*[ell(p, .075 + .02 * max(0, cos(g)) ** 8, nu=12, nv=8) for g, p in dizi(36, .05)]), 'c', 'col', .14))
    c, r = yuz(0, -.55, .1)
    kn = lathe([(.05, 0), (.13, .12), (.22, .3), (.235, .36), (.19, .4), (0, .4)], nu=14, s=(1, 1, .5), kes=200)
    ekle('kolye_bowtie', (bir(tasi(kn, c, R(('z', -pi / 2))), tasi(kn, c, R(('z', pi / 2)))), 'k', 'col', .18), (bir(ell(c + (0, 0, .02), (.1, .12, .1)), boru([boyun(g, .01, .71, .16, 1.) for g in np.arange(40) * 2 * pi / 40], .035, 6, True, 1.6)), 'k', 'acc', .2))
    n = 48
    hal = boru([boyun(g, .09, .76, .16, 1.) for g in np.arange(n) * 2 * pi / n], .15, 12, True, 1.25)
    serit = np.concatenate([(np.arange((n - 1) * 24) // 24), np.full(24, n - 1)])[:len(hal[1])]
    al_ = lambda m, s: mesh(m[0][np.unique(m[1][s])], np.searchsorted(np.unique(m[1][s]), m[1][s]))
    s1 = (serit // 4) % 2 == 0
    def uc(x, y0, y1, eg):
        a, b = [], []
        ys = np.linspace(y0, y1, 9)
        for j in range(8):
            ya, yb = ys[j], ys[j + 1]
            m = ser(levha([(x + eg * (y0 - ya) - .15, ya), (x + eg * (y0 - ya) + .15, ya), (x + eg * (y0 - yb) + .15, yb), (x + eg * (y0 - yb) - .15, yb)], .09, pah=.004), .1)
            (a if j % 2 else b).append(m)
        return a, b
    a1, b1 = uc(.36, -.6, -1.22, .15)
    ekle('kolye_scarf', (al_(hal, s1), 'k', 'col', .16), (al_(hal, ~s1), 'k', 'acc', .16), (bir(*a1), 'k', 'col', .14), (bir(*b1), 'k', 'acc', .14))
    P = [(-.09, -.6), (.09, -.6), (.2, -1.1), (0, -1.3), (-.2, -1.1)]
    def tie(u, v):
        w = np.interp(v, [0, .72, 1], [.09, .2, .0]); y = -.6 - .7 * v
        return ((u - .5) * 2 * w, y, .09 - .04 * abs(u - .5) * 2)
    tm = one(ser(dort(9, 22, tie)))
    i = np.array([((tm[0][f].mean(0)[1] * 9 + tm[0][f].mean(0)[0] * 5) % 1) < .28 for f in tm[1]])
    bo = boru([boyun(g, .01, .7, .16, 1.) for g in np.arange(40) * 2 * pi / 40], .035, 6, True, 1.6)
    ekle('kolye_tie', (al_(tm, ~i), 'k', 'col', .16), (al_(tm, i), 'k', 'acc', .16), (bir(ell(yuz(0, -.56, .08)[0], (.13, .1, .08), nu=12, nv=8), bo), 'k', 'col-.12', .2))
    alt, r = yuz(0, -.98, .08)
    ince = bir(ince, halka(.07, .02, yuz(0, -.84, .07)[0], R(('x', pi / 2)), n=16, m=6))
    ekle('kolye_heart', (ince, 'm', 'acc', .14), (levha(kalp(.24), .13, alt, r, pah=.05), 'c', 'col', .22))
    gem = lathe([(0, -.26), (.24, .02), (.15, .13), (0, .13)], alt, r, (1, 1, .55), 8, 10)
    ekle('kolye_gem', (ince, 'm', 'acc', .14), (gem, 'c', 'col', .22), (bir(*[boru([alt + r @ np.array([.24 * sin(a), .02, .24 * cos(a) * .55]), alt + r @ np.array([.16 * sin(a), .13, .16 * cos(a) * .55])], .014, 5) for a in np.arange(8) * pi / 4]), 'm', 'acc', .24))
    yp, or_ = [[], [], []], []
    for i, (g, p) in enumerate(dizi(27, .07)):
        a, b = cicek(p, .17, yon((sin(g), .1, cos(g))))
        yp[i % 3].append(a); or_.append(b)
    ekle('kolye_lei', *[(bir(*yp[i]), 'g', c, .16) for i, c in enumerate(('col', '#FF8FB8', '#FFFFFF'))], (bir(*or_), 'g', 'acc', .2))
    def ban(u, v):
        x = (u - .5) * 2
        p = boyun(x * 1.2, .05, .62, .16, 1.)
        return (p[0] * (1 - .25 * v * abs(x)), p[1] - .74 * (1 - abs(x)) ** .8 * v, .07 - .03 * v)
    bm = one(ser(dort(25, 12, ban)))
    pn = bir(*[ell(yuz(x, y, .055)[0], (.05, .05, .025), yuz(x, y)[1], 9, 6) for x, y in ((-.5, -.5), (-.25, -.58), (0, -.62), (.25, -.58), (.5, -.5), (-.3, -.76), (-.1, -.83), (.1, -.83), (.3, -.76), (0, -1.02))])
    ekle('kolye_bandana', (bir(bm, boru([boyun(g, .03, .62, .16, 1.) for g in np.arange(40) * 2 * pi / 40], .06, 8, True, 1.3), ell((0, .1, -1.0), (.14, .1, .1)), levha([(0, 0), (.2, -.3), (.02, -.24)], .04, (0, .08, -1.04)), levha([(0, 0), (-.2, -.28), (-.02, -.24)], .04, (0, .08, -1.04))), 'k', 'col', .14), (pn, 'k', 'acc', .2))


# ------------------------------------------------------------------ saatler
def saatler():
    sh, h = np.array([.84, -.04, .04]), np.array([1.47, -.96, .1])
    u = (sh - h) / np.linalg.norm(sh - h)
    z = np.array([.25, .1, 1.]); z -= u * (z @ u); z /= np.linalg.norm(z)
    Rm = np.stack([np.cross(u, z), u, z], 1)
    C = h + u * .27
    k_ = lambda m: tasi(m, C, Rm)
    al_ = lambda m, s: mesh(m[0][np.unique(m[1][s])], np.searchsorted(np.unique(m[1][s]), m[1][s]))
    duz = lathe([(.2, -.09), (.235, -.095), (.245, -.06), (.245, .06), (.235, .095), (.2, .09)], nu=24)
    bak = bir(*[levha(yuvarlak(.028, .09, .01, 2), .05, (.235 * sin(a), 0, .235 * cos(a)), R(('y', a)), pah=.008) for a in np.arange(22) * 2 * pi / 22])
    T = (0, 0, .245)
    on = R(('x', pi / 2))
    kasa = lambda r: lathe([(0, -.05), (r * .9, -.05), (r, -.01), (r, .04), (r * .93, .07), (r * .8, .07), (r * .78, .05), (0, .05)], T, on, nu=28)
    kad = lambda r: lathe([(0, 0), (r, 0), (r, .006), (0, .006)], (0, 0, .245 + .052), on, nu=24)
    isr = lambda r, n=12: bir(*[levha([(-.008, r * .68), (.008, r * .68), (.008, r * .9), (-.008, r * .9)], .01, (0, 0, .308), R(('z', a)), pah=.002) for a in np.arange(n) * 2 * pi / n])
    ib = lambda r: bir(levha([(-.012, -.02), (.012, -.02), (.007, r * .75), (-.007, r * .75)], .012, (0, 0, .318), R(('z', .1)), pah=.003), levha([(-.014, -.02), (.014, -.02), (.008, r * .52), (-.008, r * .52)], .012, (0, 0, .318), R(('z', -1.9)), pah=.003), ell((0, 0, .318), (.02, .02, .012), nu=8, nv=6))
    kol = lambda r, c: ((lathe([(0, 0), (.03, 0), (.03, .05), (0, .05)], (r - .01, 0, .245), R(('z', -pi / 2)), nu=10)), 'm', c, .1)
    def ek(ad, *P): ekle('saat_' + ad, *[(k_(p[0]), p[1], p[2], p[3], 2) for p in P])
    r = .2
    boncuk = lambda n, rr=.019: [ell((r * .9 * cos(a), r * .9 * sin(a), .315), (rr, rr, rr * .7), nu=8, nv=6) for a in np.arange(n) * 2 * pi / n]
    ort = lambda mk='#FFFFFF', ak='#FFFFFF': [(isr(.15), 'e', mk, .22), (ib(.15), 'g', ak, .26)]
    ek('gold', (bak, 'm', 'col', .08), (kasa(r), 'm', 'col', .12), (bir(*boncuk(18)), 'm', 'col+.4', .2), (kad(.155), 'c', 'acc', .18), *ort(), kol(r, 'col'))
    ek('classic', (duz, 'k', '#5A3A22', .08), (kasa(.18), 'm', 'col', .12), (kad(.14), 'g', 'acc', .18), (isr(.14), 'g', '#8C6A40', .22), (ib(.14), 'g', '#2A2A30', .26), kol(.18, 'col'))
    bez = [levha([(-.008, .155), (.008, .155), (.006, .185), (-.006, .185)], .012, (0, 0, .318), R(('z', a)), pah=.002) for a in np.arange(12) * pi / 6]
    ek('diver', (bak, 'm', 'col', .08), (kasa(.21), 'm', 'col', .12), (lathe([(.15, .07), (.2, .065), (.2, .07), (.15, .078)], T, on, nu=28), 'g', 'acc', .18), (kad(.155), 'c', 'acc-.25', .18), (bir(*bez), 'e', '#FFFFFF', .24), *ort(), kol(.21, 'col'))
    ek('sport', (duz, 'g', 'col', .08), (levha(yuvarlak(.19, .22, .07), .1, T), 'g', 'col', .12), (levha(yuvarlak(.145, .175, .05), .02, (0, 0, .3)), 'c', '#0E1A22', .18), (bir(levha(yuvarlak(.08, .012, .005), .01, (0, .06, .314), pah=.002), levha(yuvarlak(.05, .012, .005), .01, (-.03, .1, .314), pah=.002)), 'e', 'acc', .24), (boru([(x, y - .05, .314) for x, y in ((-.1, 0), (-.04, 0), (-.01, .05), (.02, -.05), (.045, 0), (.1, 0))], .009, 5), 'e', '#FF6B8A', .24))
    ek('square', (bak, 'm', 'col', .08), (levha(yuvarlak(.2, .2, .05), .11, T), 'm', 'col', .12), (levha(yuvarlak(.145, .145, .03), .02, (0, 0, .302)), 'c', 'acc', .18), (isr(.14, 4), 'm', 'col', .24), (ib(.14), 'm', 'col', .26), kol(.2, 'col'))
    ry = lambda x: bir(*[levha(yuvarlak(w, hh, .003, 2), .01, (x + a, b, .316), pah=.002) for a, b, w, hh in ((0, .055, .024, .007), (0, -.055, .024, .007), (.024, 0, .007, .055), (-.024, 0, .007, .055))])
    ek('digital', (duz, 'g', 'col', .08), (levha(yuvarlak(.21, .17, .05), .11, T), 'g', 'col', .12), (levha(yuvarlak(.16, .1, .02), .02, (0, 0, .302)), 'g', 'acc', .18), (bir(ry(-.1), ry(-.03), ry(.045), ry(.11), ell((.008, .025, .316), .009, nu=6, nv=5), ell((.008, -.025, .316), .009, nu=6, nv=5)), 'g', '#1E2A1A', .24))
    al3 = [(-.055, 0), (.055, 0), (0, -.065)]
    ek('chrono', (duz, 'k', 'col', .08), (kasa(.21), 'm', '#DDE3EA', .12), (lathe([(.16, .07), (.2, .065), (.2, .07), (.16, .078)], T, on, nu=28), 'g', 'acc', .18), (kad(.16), 'g', '#F7F4EA', .18), (bir(*[lathe([(0, 0), (.036, 0), (.036, .006), (0, .006)], (x, y, .305), on, nu=14) for x, y in al3]), 'g', '#2A2A32', .22), (isr(.15), 'g', '#8C6A40', .22), (ib(.15), 'g', 'acc', .26), kol(.21, '#DDE3EA'))
    ek('moon', (bak, 'm', 'col', .08), (kasa(r), 'm', 'col', .12), (kad(.155), 'c', 'acc', .18), (lathe([(0, 0), (.055, 0), (.055, .006), (0, .006)], (-.045, -.05, .305), on, nu=18), 'e', '#FFE27A', .21), (lathe([(0, 0), (.046, 0), (.046, .006), (0, .006)], (-.022, -.04, .31), on, nu=16), 'c', 'acc', .23), (bir(*[levha(yildiz(.018), .006, (x, y, .31), pah=.001) for x, y in ((.07, -.06), (.03, -.1), (-.07, .05))]), 'e', '#FFFFFF', .24), *ort(), kol(r, 'col'))
    def cark(x, y, rr): return bir(halka(rr, .012, (x, y, .312), on, n=14, m=5), *[halka(.0, .0, (x, y, .312)) for _ in ()], *[boru([(x - rr * cos(a), y - rr * sin(a), .312), (x + rr * cos(a), y + rr * sin(a), .312)], .007, 4) for a in (0, pi / 3, 2 * pi / 3)])
    ek('skeleton', (duz, 'k', '#5A3A22', .08), (kasa(.21), 'm', 'col', .12), (kad(.16), 'g', 'acc', .18), (cark(-.05, -.045, .058), 'm', 'col', .22), (bir(cark(.06, -.05, .045), cark(.015, .065, .05)), 'm', '#F2C14E', .22), (isr(.155), 'e', '#FFFFFF', .24), (ib(.15), 'm', '#FFFFFF', .27), kol(.21, 'col'))
    import colorsys
    tas = boncuk(14, .03)
    ek('rainbow', (bak, 'm', 'col', .08), (kasa(r), 'm', 'col', .12), *[(t, 'c', '#%02X%02X%02X' % tuple(int(255 * v) for v in colorsys.hsv_to_rgb(i / 14, .75, 1)), .22) for i, t in enumerate(tas)], (kad(.15), 'c', 'acc', .18), *ort(), kol(r, 'col'))


# ------------------------------------------------------------------ ayakkabılar
def ayakkabilar():
    X0, NU, NV = .47, 44, 30
    al_ = lambda m, s: mesh(m[0][np.unique(m[1][s])], np.searchsorted(np.unique(m[1][s]), m[1][s])) if s.any() else None
    def saya(yuk, bilek=.27, en=1.):
        """Topuktan buruna kesitler; yuk: bilek yüksekliği. (örgü, boy, çevre)"""
        Z = np.linspace(-.34, .72, NU)
        v = []
        for z in Z:
            t = (z + .34) / 1.06
            w = en * np.interp(t, [0, .08, .3, .55, .8, .93, 1], [.12, .25, .3, .31, .3, .22, .03])
            y = np.interp(t, [0, .05, .45, .62, .8, .93, 1], [yuk * .8, yuk, yuk, .32, .24, .19, .07])
            for a in np.linspace(0, pi, NV):  # sağ yandan tepeden sola
                v.append((X0 + w * cos(a) * (1 - .12 * sin(a) ** 2), -1.58 + y * sin(a) ** .62, z + .06))
        m = mesh(v, izgara(NV, NU, False))
        n = normal(*m)
        return m if n[NV * (NU // 2) + NV // 2][1] > 0 else ters(m)
    def taban(h=.13, c='#FFFFFF', genis=.045, y=-1.68):
        t = np.arange(36) * 2 * pi / 36
        po = []
        for a in t:
            z = .19 + .58 * sin(a)
            q = (z + .39) / 1.16
            w = np.interp(q, [0, .05, .2, .5, .8, .95, 1], [0, .2, .28, .31, .31, .2, 0])
            z += .06
            po.append((X0 + (w + genis) * np.sign(cos(a)) * (abs(cos(a)) > 1e-6), -z))
        return levha(po, h, (0, y + h / 2, 0), R(('x', -pi / 2)), pah=.025)
    def yaka(yuk, r=.055): return tasi(halka(.25, r, n=24), (X0, -1.58 + yuk, -.06), R(('x', .03)), (1.05, 1, 1.05))
    def bag(n=4, y0=0.):
        return bir(*[boru([(X0 + x, -1.58 + np.interp(z, [.26, .4, .56], [.4, .31, .27]) + y0 - .9 * x * x + .02, z) for x in np.linspace(-.13, .13, 7)], .024, 6) for z in np.linspace(.3, .52, n)])
    def sirala(m):  # üçgenin boy (0 topuk) ve çevre (0/1 yan, .5 tepe) yeri
        c = m[0][m[1]].mean(1)
        return (c[:, 2] + .34) / 1.06, np.clip((c[:, 1] + 1.58) / .45, 0, 1), c[:, 0] - X0
    def ikiz(ad, *P):
        o = []
        for p in P:
            if p[0] is not None:
                o.append((bir(p[0], ayna(p[0])), p[1], p[2], p[3] if len(p) > 3 else .05))
        ekle('ayak_' + ad, *o)
    yuk = .46
    def spor(ad, mat, desen, tab='#FFFFFF', yuk=.46, c='col', bagc='#FFFFFF', ek=(), y=-1.68, bg=True):
        m = saya(yuk)
        t, hh, x = sirala(m)
        d = desen(t, hh, x)
        g = [(al_(m, d == i), mat, r, .05) for i, r in enumerate((c, 'acc', c + '+.16', '#FFD84A', c + '-.25')) if (d == i).any()]
        ikiz(ad, *g, (taban(c=tab), 'g', tab, .06), (yaka(yuk), 'k', c + '-.2', .1), *([(bag(y0=yuk - .46 if yuk < .6 else .0), 'k', bagc, .14)] if bg else []), *ek)
    burun = lambda t, d: np.where((t > .84) & (d == 0), 2, d)
    spor('wing', 'g', lambda t, h, x: burun(t, np.where(np.abs(h - (.12 + .9 * np.clip(.62 - t, 0, 1) ** 1.4)) < .12 * np.clip(1.15 - t * 1.1, .2, 1), np.where((t > .08) & (t < .68), 1, 0), 0)))
    st = lambda s: levha(yildiz(.13), .03, (X0 + s * .315, -1.38, .08), R(('y', s * pi / 2), ('x', -.12)), pah=.006)
    spor('star', 'k', lambda t, h, x: burun(t, np.where(t < .1, 1, 0)), '#F4EBD8', ek=[(bir(st(1), st(-1)), 'm', 'acc', .14)])
    spor('stripe', 'g', lambda t, h, x: burun(t, np.where(((t + h * .22) % .17 < .075) & (t > .2) & (t < .62) & (h < .85), 1, np.where(t < .07, 1, 0))))
    spor('check', 'k', lambda t, h, x: np.where(((np.floor(t * 9) + np.floor((np.arctan2(h, x / .32) / pi) * 7)) % 2) == 0, 1, 0), '#F4EBD8', .4, bg=False)
    ck = lambda s: lathe([(0, 0), (.09, 0), (.085, .02), (0, .025)], (X0 + s * .28, -1.05, -.05), R(('z', -s * pi / 2)), nu=18)
    spor('high', 'k', lambda t, h, x: np.where(t > .82, 1, 0), '#F7F7F7', .68, ek=[(bir(ck(1), ck(-1)), 'g', 'acc', .14), (bir(*[boru([(X0 + x, -1.13 - q * .07 - .6 * x * x, .2 + .03 * q) for x in np.linspace(-.13, .13, 7)], .022, 6) for q in range(0)] or [ell((X0, -1.3, .3), .01, nu=6, nv=4)]), 'k', '#FFFFFF', .14)])
    spor('boot', 'g', lambda t, h, x: burun(t, np.zeros_like(t, int)), '#3A2414', .66, bagc='#E8C98A', ek=[(tasi(yaka(.66, .08), (0, 0, 0)), 'p', 'acc', .12)])
    zk = lambda s: boru([(X0 + s * x, -1.58 + y, z) for x, y, z in ((.27, .3, -.18), (.325, .12, -.02), (.315, .27, .12), (.33, .1, .3))], .024, 6)
    isik = lambda s: [ell((X0 + s * .335, -1.615, z), (.02, .035, .05), nu=8, nv=6) for z in (-.12, .06, .24, .42)]
    spor('light', 'g', lambda t, h, x: burun(t, np.zeros_like(t, int)), '#F4F6FA', bagc='acc', ek=[(bir(zk(1), zk(-1), *isik(1), *isik(-1)), 'e', 'acc', .14)])
    tk = lambda x, z: lathe([(0, -.05), (.07, -.05), (.085, -.03), (.085, .03), (.07, .05), (0, .05)], (X0 + x, -1.7, z), R(('z', pi / 2)), nu=16)
    spor('skate', 'g', lambda t, h, x: np.where((t > .44) & (t < .54), 1, 0), 'acc', .64, ek=[(bir(*[tk(x, z) for x in (-.2, .2) for z in (-.1, .45)]), 'g', 'acc', .08), (bir(*[ell((X0 + s * (.2 + .055), -1.7, z), (.02, .03, .03), nu=8, nv=6) for s in (-1, 1) for z in (-.1, .45)]), 'm', '#FFFFFF', .12)])
    krm = [lathe([(.045, 0), (.05, .06)], (X0 + x, -1.72, z), nu=8) for x in (-.2, .2) for z in (-.2, .1, .45)]
    spor('cleat', 'm', lambda t, h, x: np.where(((t + h * .15) % .2 < .07) & (t > .2) & (t < .65), 1, 0), 'acc', ek=[(bir(*krm), 'g', 'acc', .04)])
    spor('rain', 'g', lambda t, h, x: np.zeros_like(t, int), 'acc', .7, bg=False, ek=[(yaka(.7, .07), 'g', 'acc', .12)])
    def alev(t, h, x):
        k = t - .62
        dal = .28 * np.abs(((h * 2.2) % 1) * 2 - 1)
        return np.where(t > .5 + dal + .16, 3, np.where(t > .32 + dal, 1, 0))
    spor('flame', 'g', alev, bg=False)
    sc = ell((X0, -1.5, .18), (.36, .24, .5), nu=22, nv=14); sc[0][:, 1] = np.maximum(sc[0][:, 1], -1.67)
    kl = [ell((X0 + s * .14, -1.14, .3), (.085, .26, .05), R(('z', -s * .18), ('x', -.35)), 12, 10) for s in (-1, 1)]
    ki = [ell((X0 + s * .14, -1.14, .345), (.045, .18, .02), R(('z', -s * .18), ('x', -.35)), 10, 8) for s in (-1, 1)]
    ikiz('bunny', (bir(sc, *kl), 'p', 'col', .05), (bir(*ki, ell((X0, -1.46, .69), (.05, .035, .03), nu=10, nv=7), tasi(halka(.25, .08, n=24, m=9), (X0, -1.27, -.05))), 'p', 'acc', .12), (bir(*[ell((X0 + s * .13, -1.4, .635), .038, nu=10, nv=8) for s in (-1, 1)]), 'c', INK, .14))


# ------------------------------------------------------------------ vitrindeki eşyalar
def esyalar():
    # gövde yerine geçer: ortası (0,-.55), tabanı -1.68
    o = (0, -.62, 0)
    ekle('esya_kupa', (bir(lathe([(.1, -1.28), (.5, -1.28), (.52, -1.2), (.34, -1.14), (.13, -1.02), (.1, -.85), (.18, -.75), (.34, -.66), (.62, -.42), (.8, -.05), (.86, .4), (.92, .46), (.86, .5), (.8, .46), (.74, .0), (.5, -.4), (0, -.55)], nu=40)), 'm', '#F5C24A'),
         (bir(*[boru([(k * .8, .3, 0), (k * 1.12, .36, 0), (k * 1.3, .14, 0), (k * 1.22, -.16, 0), (k * .95, -.34, 0), (k * .66, -.36, 0)], [.07, .08, .085, .085, .08, .07], 10) for k in (-1, 1)]), 'm', '#F5C24A-.06'),
         (lathe([(0, -1.68), (.66, -1.68), (.68, -1.64), (.64, -1.34), (.6, -1.28), (0, -1.28)], nu=40), 'g', '#6B3A1E'), (levha(yuvarlak(.3, .1, .03), .04, (0, -1.47, .67)), 'm', '#F8DB8A', .1),
         (bir(levha(yildiz(.3), .1, (0, .02, .84), R(('x', .12)), pah=.03), levha(yildiz(.3), .1, (0, .02, -.84), R(('y', pi), ('x', .12)), pah=.03)), 'm', '#FFF4CF', .12))
    kt = levha(yuvarlak(.8, .8, .08), .98, (0, -1.19, 0), R(('x', -pi / 2)), pah=.05)
    kp = levha(yuvarlak(.9, .9, .08), .3, (0, -.62, 0), R(('x', -pi / 2)), pah=.05)
    ser1 = bir(*[levha(yuvarlak(.14, .47, .01, 2), .03, (.81 * sin(a), -1.2, .81 * cos(a)), R(('y', a)), pah=.008) for a in np.arange(4) * pi / 2], *[levha(yuvarlak(.14, .155, .01, 2), .03, (.91 * sin(a), -.62, .91 * cos(a)), R(('y', a)), pah=.008) for a in np.arange(4) * pi / 2], levha(yuvarlak(.14, .9, .01, 2), .03, (0, -.46, 0), R(('x', -pi / 2)), pah=.008), levha(yuvarlak(.9, .14, .01, 2), .03, (0, -.455, 0), R(('x', -pi / 2)), pah=.008))
    fy = [boru([(k * (.05 + .62 * sin(t / 2) ** 1 * math.sin(t) ** .5 if 0 < t < pi else k * .05), -.4 + .36 * (1 - cos(t)) , 0) for t in np.linspace(0, pi, 15)], .1, 10, duz=1.7) for k in (-1, 1)]
    hal = [halka(.3, .09, (k * .4, -.16, 0), R(('z', k * .45), ('x', pi / 2)), (1.25, .8, 1), 24, 10, 1.) for k in (-1, 1)]
    hal = [boru([np.array([k * (.38 - .36 * cos(t)), -.2 + .27 * sin(t) + .12 * (1 - cos(t)), 0]) for t in np.arange(24) * 2 * pi / 24], .06, 10, True, 2.6) for k in (-1, 1)]
    ekle('esya_hediye', (kt, 'g', '#E0428E'), (kp, 'g', '#FF6FAE', .02), (ser1, 'm', '#FFD447', .06), (bir(*hal, ell((0, -.27, 0), (.14, .13, .17))), 'm', '#FFD447', .1))
    d = lathe([(0, -.13), (.98, -.13), (1.04, -.09), (1.04, .09), (.98, .13), (.84, .13), (.8, .08), (0, .08)], o, R(('x', pi / 2)), nu=48)
    tr = bir(*[levha(yuvarlak(.02, .1, .008, 2), .03, (1.04 * cos(a), -.62 + 1.04 * sin(a), 0), R(('z', a - pi / 2), ('x', pi / 2)), pah=.006) for a in np.arange(40) * 2 * pi / 40])
    ekle('esya_jeton', (d, 'm', '#F2BC3C'), (lathe([(1.04, .09), (.98, .13), (.84, .13), (.8, .08), (0, .08)], o, R(('x', -pi / 2)), nu=48), 'm', '#F2BC3C'), (bir(levha(yildiz(.5), .12, (0, -.62, .13), pah=.035), levha(yildiz(.5), .12, (0, -.62, -.13), R(('y', pi)), pah=.035)), 'm', '#FFE58F', .1), (tr, 'm', '#C88A1E', .03))


# ------------------------------------------------------------------ köşe gölgesi ve yazma
def golge(v, n, agac, uz=.9, isin=48):
    r = np.random.default_rng(3)
    d = r.normal(size=(isin, 3)); d /= np.linalg.norm(d, axis=1, keepdims=True)
    o = np.zeros(len(v))
    for i, (p, k) in enumerate(zip(v, n)):
        a = p + k * .025
        s = t = 0.
        for q in d:
            c = q @ k
            if c < 0: q, c = -q, -c
            t += c
            h = agac.ray_cast(Vector(a), Vector(q), uz)
            if h[0] is not None: s += c * (1 - h[3] / uz) ** .6
        o[i] = 1 - s / max(t, 1e-6)
    return o


# Dar şapkalar başın daraldığı yere oturur
KALDIR = {'tophat': .3, 'fedora': .2, 'cowboy': .22, 'grad': .16, 'chef': .2, 'wizard': .22, 'bucket': .08, 'crown': .16, 'pirate': .04}


def kirp(m, ic=.995):
    """Gövdenin içinde kalan kısmı keser: parçalar birbirine girmez, sıralama bozulmaz."""
    v, f = m
    F = np.array([math.hypot(p[0], p[2] / ZK) / max(1e-4, W(p[1])) - ic if -1.4 < p[1] < 1 else 1 for p in v])
    d = F > 0
    if d.all(): return m
    v, yeni, ara = list(v), [], {}
    def kesis(a, b):
        k = (min(a, b), max(a, b))
        if k not in ara:
            t = F[a] / (F[a] - F[b]) if F[b] > -1 else .5
            t = min(.999, max(.001, t))
            ara[k] = len(v); v.append(v[a] + (v[b] - v[a]) * t)
        return ara[k]
    for t in f:
        po = []
        for i in range(3):
            a, b = int(t[i]), int(t[(i + 1) % 3])
            if d[a]: po.append(a)
            if d[a] != d[b]: po.append(kesis(a, b) if d[a] else kesis(b, a))
        yeni += [(po[0], po[i], po[i + 1]) for i in range(1, len(po) - 1)]
    if not yeni: return None
    f = np.array(yeni); u, i = np.unique(f, return_inverse=True)
    return np.array(v)[u], i.reshape(-1, 3)


def kur():
    for f in (govde, kulaklar, yuzler, ozeller, sapkalar, gozlukler, kolyeler, saatler, ayakkabilar, esyalar):
        f()
    for k, dy in KALDIR.items():
        M['sapka_' + k] = [(tasi(p[0], (0, dy, 0)), *p[1:]) for p in M['sapka_' + k]]
    for ad, P in M.items():
        if ad.startswith('esya'): continue
        M[ad] = [(k, *p[1:]) for i, p in enumerate(P) if (k := p[0] if ad == 'govde' and i == 0 else kirp(p[0])) is not None]


def isle(ad):
    P = M[ad]
    hep = bir(*[p[0] for p in P])
    temel = bir(*[p[0] for a in ('govde', 'kolsol', 'kolsag', 'ayak') for p in M[a]])
    cev = hep if ad.startswith('esya') else bir(temel, hep)
    agac = BVHTree.FromPolygons([Vector(p) for p in cev[0]], [tuple(map(int, t)) for t in cev[1]])
    ps, veri = [], b''
    for m, mal, renk, one_, ob in P:
        v, f = m
        n = np.nan_to_num(normal(v, f))
        ao = np.ones(len(v)) if mal == 'e' else golge(v, n, agac)
        ao = np.clip(.42 + .58 * ao ** 1.1, 0, 1)
        for _ in range(2):  # ışın gürültüsü leke yapmasın: komşularla yumuşat
            s, c = ao.copy(), np.ones(len(ao))
            for a, b in ((0, 1), (1, 2), (2, 0)):
                np.add.at(s, f[:, a], ao[f[:, b]]); np.add.at(c, f[:, a], 1)
            ao = s / c
        ps.append([mal, renk, round(one_, 3), ob, len(v), len(f)])
        for d in (np.round(v * 8000).astype('<i2'), np.round(n * 127).astype('i1'), np.round(ao * 255).astype('u1'), f.astype('<u2')):
            d = d.tobytes()
            veri += d + b'\0' * (-len(d) % 4)
    return [ad, ps], veri


def yaz():
    import multiprocessing as mp
    with mp.get_context('fork').Pool() as h:
        son = h.map(isle, list(M), 1)
    j = json.dumps([b for b, _ in son], separators=(',', ':')).encode()
    j += b' ' * (-len(j) % 4)
    yol = f'{HERE}/../../assets/salon/karakter.bin'
    with open(yol, 'wb') as fo:
        fo.write(struct.pack('<I', len(j)) + j + b''.join(d for _, d in son))
    print(len(son), 'model', sum(p[4] for b, _ in son for p in b[1]), 'nokta', os.path.getsize(yol) // 1024, 'KB')


if __name__ == '__main__':
    kur()
    yaz()
