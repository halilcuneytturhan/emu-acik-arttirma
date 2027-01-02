"""Maç modlarının parçaları: kafalar, toplar, seyirci, zemin dokuları, tuşlar.

  python mac_render.py kafa|top|seyirci|zemin|tus ...   (kafa:0/3 = üçte biri)

Kafa: her katman (ten, saç biçimi, sakal, aksesuar) gri çizilir, uygulamada
boyanır; 0 yüzü dönük, 12 sırtı dönük olmak üzere 15 derece arayla 13 açı.
"""
import math, os, sys
import bpy
import numpy as np
from skimage.measure import marching_cubes
import ikon_render as I

OUT = f'{I.HERE}/out/mac'
S = lambda: bpy.context.scene
ACI, KARE = 13, 16


def kur(res, olcek, samples=24, notr=True, h=None):
    I.scene(res, samples)
    if h:
        S().render.resolution_y = h
    S().camera.data.ortho_scale = olcek
    if notr:  # boyanacak parçalar: renksiz ışık
        for o in bpy.data.objects:
            if o.type == 'LIGHT':
                o.data.color = (1, 1, 1)
        S().world.node_tree.nodes['Background'].inputs[0].default_value = (.6, .6, .6, 1)
    p = bpy.data.objects.new('p', None)
    bpy.context.collection.objects.link(p)
    I.PIV = p
    return p


def boya(c=(.8, .8, .8), rough=.5, coat=0., metal=0., spec=.5):
    m = bpy.data.materials.new('b')
    m.use_nodes = True
    i = m.node_tree.nodes['Principled BSDF'].inputs
    i['Base Color'].default_value = (*c, 1)
    i['Roughness'].default_value, i['Coat Weight'].default_value, i['Metallic'].default_value = rough, coat, metal
    i['Specular IOR Level'].default_value = spec
    return m


def orgu(name, v, f, mat, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata(np.asarray(v).tolist(), [], np.asarray(f).tolist())
    me.update()
    if smooth:
        me.shade_smooth()
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(o)
    o.parent = I.PIV
    return o


def cek(path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    S().render.filepath = path
    bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------- hacim
N, LIM = 132, 1.32
AX = np.linspace(-LIM, LIM, N, dtype=np.float32)
X, Y, Z = np.meshgrid(AX, AX, AX, indexing='ij')


def elips(c, r):
    q = np.sqrt(((X - c[0]) / r[0]) ** 2 + ((Y - c[1]) / r[1]) ** 2 + ((Z - c[2]) / r[2]) ** 2)
    return (q - 1) * min(r)


def kapsul(a, b, r):
    a, b = np.array(a), np.array(b)
    d = b - a
    t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1] + (Z - a[2]) * d[2]) / (d @ d), 0, 1)
    return np.sqrt((X - a[0] - t * d[0]) ** 2 + (Y - a[1] - t * d[1]) ** 2 + (Z - a[2] - t * d[2]) ** 2) - r


def bir(a, b, k=.1):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def kes(a, b, k=.06):
    return -bir(-a, -b, k)


def yuzey(vol, name, mat):
    v, f, *_ = marching_cubes(np.pad(vol, 1, constant_values=1.), 0)
    co = (v - 1) * (AX[1] - AX[0]) - LIM
    a = co[f]
    if np.einsum('ij,ij->', a[:, 0], np.cross(a[:, 1], a[:, 2])) < 0:
        f = f[:, ::-1]
    return orgu(name, co, f, mat)


def kafa_parcalari():
    cran = elips((0, .12, -.05), (.66, .72, .7))
    bas = bir(cran, elips((0, -.38, .08), (.5, .42, .5)), .22)
    ten = bas
    for s in (-1, 1):
        ten = bir(ten, elips((s * .68, -.04, -.04), (.1, .19, .13)), .05)
    ten = bir(ten, elips((0, -.13, .66), (.1, .12, .13)), .06)
    cizgi = lambda a, b: (a + b * Z - Y) / math.hypot(1, b)  # saç çizgisinin altı > 0
    sac = cizgi(.05, .62)
    r = np.random.default_rng(4)
    dalga = .018 * np.sin(X * 26 + 3 * Z) * np.cos(Z * 9 + Y * 4)
    P = {'ten': [(ten, boya(rough=.55, coat=.12))]}
    goz = [(np.minimum(elips((-.25, .03, .575), (.16, .19, .08)), elips((.25, .03, .575), (.16, .19, .08))), boya((.95, .95, .95), .15, 1)),
           (np.minimum(elips((-.235, .02, .625), (.092, .128, .045)), elips((.235, .02, .625), (.092, .128, .045))), boya((.012, .01, .01), .08, 1)),
           (elips((0, -.44, .565), (.17, .042, .055)), boya((.3, .04, .035), .5))]
    P['goz'] = goz
    P['kas'] = [(np.minimum(kapsul((-.37, .25, .55), (-.14, .27, .655), .055), kapsul((.37, .25, .55), (.14, .27, .655), .055)), boya())]
    kil = lambda: boya((.8, .8, .8), .42, .25)
    P['sac_buzz'] = [(kes(bas - .035, sac), kil())]
    P['sac_short'] = [(kes(bir(bas - .1 + dalga, elips((0, .74, .22), (.42, .16, .3)), .12), sac + .0), kil())]
    P['sac_slick'] = [(kes(bir(bas - .1 + .022 * np.sin(X * 34), elips((.05, .76, .3), (.46, .18, .3)), .14), cizgi(.1, .62)), kil())]
    kivir = np.full_like(X, 9)
    n = 0
    while n < 95:
        d = r.normal(size=3); d /= np.linalg.norm(d)
        p = np.array([0, .12, -.05]) + d * np.array([.7, .76, .74])
        if p[1] < .2 + .55 * p[2]:
            continue
        kivir = bir(kivir, elips(p, (.17,) * 3), .03); n += 1
    P['sac_curly'] = [(np.minimum(kivir, kes(bas - .06, sac)), kil())]
    af = elips((0, .24, -.12), (.95, .9, .88))
    af = af + .03 * np.sin(X * 23) * np.sin(Y * 23 + 1) * np.sin(Z * 23 + 2)
    P['sac_afro'] = [(kes(af, np.maximum(cizgi(.1, .55), -(bas - .0))), kil())]
    uzun = bir(bas - .1, elips((0, -.28, -.3), (.74, .72, .5)), .15) + .02 * np.sin(X * 30 + np.sin(Y * 5) * 2)
    on = np.maximum(np.maximum(Z - .12 - .1 * (Y > .3), -(.47 - Y)) * 0 + np.minimum(Z - .1, .46 - Y), -(1.0 + Y))
    P['sac_long'] = [(kes(uzun, on), kil())]
    P['sac_bun'] = [(bir(kes(bas - .07 + .012 * np.sin(X * 40), sac), elips((0, .83, -.42), (.27, .25, .27)), .05), kil())]
    P['sac_receding'] = [(kes(kes(bas - .055, sac), -elips((0, .72, .42), (.6, .62, .62)), .05), kil())]
    agiz = -elips((0, -.44, .6), (.19, .07, .25))
    sakal = np.maximum(Y + .16 - .0 * Z, .02 - Z + .0 * Y)
    sakal = np.maximum(sakal, -elips((0, -.02, .7), (.46, .24, .5)))
    biyik = np.minimum(kapsul((-.03, -.3, .63), (-.24, -.37, .54), .058), kapsul((.03, -.3, .63), (.24, -.37, .54), .058))
    P['sakal_full'] = [(np.minimum(kes(kes(bas - .065 + .5 * dalga, sakal), agiz, .03), biyik), kil())]
    P['sakal_stubble'] = [(kes(kes(bas - .012, sakal), agiz, .03), boya(rough=.8))]
    P['sakal_mustache'] = [(biyik, kil())]
    P['sakal_goatee'] = [(np.minimum(kes(bas - .07, np.maximum(np.maximum(np.abs(X) - .2, Y + .56), .1 - Z)), biyik + .018), kil())]
    delik = np.minimum(elips((-.25, .03, .6), (.17, .17, .3)), elips((.25, .03, .6), (.17, .17, .3)))
    P['maske'] = [(kes(np.maximum(bas - .05, np.maximum(np.abs(Y - .1) - .25 + .25 * np.abs(X), .05 - Z)), -delik, .03), boya((.02, .02, .025), .2, 1))]
    bant = np.maximum(cran - .125, np.abs(Y - .36 - .22 * Z) - .085)
    P['bant'] = [(bant, boya((.9, .9, .9), .8))]
    P['boya'] = [(np.maximum(bas - .014, np.maximum(np.abs(np.abs(X) - .26) - .11, np.maximum(np.abs(Y + .19) - .045, -Z))), boya((.02, .02, .02), .8))]
    P['bone'] = [(kes(bas - .075, cizgi(.04, .5)), boya(rough=.3, coat=.6))]
    P['bone_kulak'] = [(np.minimum(elips((-.74, -.02, -.02), (.13, .26, .24)), elips((.74, -.02, -.02), (.13, .26, .24))), boya(rough=.35, coat=.6))]
    sip = np.maximum(elips((0, .36, .55), (.55, .05, .5)), .2 - Z)
    P['kask'] = [(np.minimum(kes(cran - .15, cizgi(.16, .32)), sip), boya(rough=.2, coat=1))]
    return P


KAFA = ['ten', 'goz', 'kas', 'sac_buzz', 'sac_short', 'sac_slick', 'sac_curly', 'sac_afro', 'sac_long', 'sac_bun', 'sac_receding',
        'sakal_stubble', 'sakal_full', 'sakal_mustache', 'sakal_goatee', 'maske', 'bant', 'boya', 'bone', 'bone_kulak', 'kask']


def kafa(parca='0/1', yalniz=None):
    piv = kur(128, 2.6)
    P = kafa_parcalari()
    k, n = map(int, parca.split('/'))
    ten = yuzey(P['ten'][0][0], 'ten', P['ten'][0][1])
    for i, ad in enumerate(KAFA):
        if i % n != k or (yalniz and ad not in yalniz.split(',')):
            continue
        objs = [] if ad == 'ten' else [yuzey(v, ad, m) for v, m in P[ad]]
        ten.is_holdout = ad != 'ten'
        for a in range(ACI):
            # Kamera yukarıdan bakar: tepe öne yatar.
            piv.rotation_euler = (math.radians(20), 0, 0)
            for o in [ten, *objs]:
                o.rotation_euler = (0, math.radians(a * 180 / (ACI - 1)), 0)
            cek(f'{OUT}/kafa/{ad}_{a:02d}.png')
        for o in objs:
            bpy.data.objects.remove(o)


# ---------------------------------------------------------------- toplar
def kure(renk, yuk, mat_args):
    """Köşe renkli küre: renk(p)->(n,3), yuk(p)->kabartı."""
    nu, nv = 360, 180
    u, v = np.meshgrid(np.arange(nu) / nu * 2 * math.pi, (np.arange(nv) + .5) / nv * math.pi)
    p = np.stack([np.sin(v) * np.cos(u), np.cos(v), np.sin(v) * np.sin(u)], -1).reshape(-1, 3)
    i, j = np.meshgrid(np.arange(nu), np.arange(nv - 1))
    a, b = (j * nu + i).ravel(), (j * nu + (i + 1) % nu).ravel()
    f = np.stack([a, b, b + nu, a + nu], 1)
    m = boya(**mat_args)
    at = m.node_tree.nodes.new('ShaderNodeVertexColor')
    at.layer_name = 'c'
    m.node_tree.links.new(at.outputs[0], m.node_tree.nodes['Principled BSDF'].inputs['Base Color'])
    o = orgu('top', p * (1 + yuk(p))[:, None], f, m)
    c = o.data.color_attributes.new('c', 'FLOAT_COLOR', 'POINT')
    c.data.foreach_set('color', np.concatenate([renk(p), np.ones((len(p), 1))], 1).astype(np.float32).ravel())
    return o


PHI = (1 + 5 ** .5) / 2
BES = np.array([(0, s, t * PHI) for s in (-1, 1) for t in (-1, 1)])
BES = np.concatenate([BES, BES[:, [1, 2, 0]], BES[:, [2, 0, 1]]]) / math.hypot(1, PHI)
ALTI = np.array([(a, b, c) for a in (-1, 1) for b in (-1, 1) for c in (-1, 1)]
                + [q for s in (-1, 1) for t in (-1, 1) for q in ((0, s * PHI, t / PHI), (s * PHI, t / PHI, 0), (t / PHI, 0, s * PHI))]) / 3 ** .5


def panel(p):
    d = np.concatenate([p @ BES.T / 2.327, p @ ALTI.T / 2.267], 1)
    s = np.sort(d, 1)
    return d.argmax(1), (s[:, -1] - s[:, -2]) * 2.3


def dikis(u, w=.03, d=.022):
    return -d * np.exp(-(u / w) ** 2)


def top():
    R = lambda c, n: np.tile(np.array(c, float), (n, 1))

    def futbol(p):
        return R((.8, .8, .8), len(p))

    def basket_u(p):
        x, y, z = p.T
        e = np.sqrt(.22 + .55 * y * y)
        return np.minimum(np.minimum(np.abs(x), np.abs(y)), np.abs(np.abs(x) - e) / np.sqrt(1 + .3 * y * y))

    def basket(p):
        c = R((.78, .19, .03), len(p))
        c[basket_u(p) < .03] = (.02, .012, .01)
        return c

    def dilim(p):
        a = np.abs(p); k = a.argmax(1)
        q = p[np.arange(len(p)), (k + 1) % 3] / a.max(1)
        return k, np.clip(((q + 1) * 1.5).astype(int), 0, 2), q, a

    def dilim_u(p):
        k, d, q, a = dilim(p)
        s = np.sort(a, 1)
        return np.minimum(np.abs(np.abs(q) - 1 / 3), (s[:, 2] - s[:, 1]))

    def voley(p):
        k, d, *_ = dilim(p)
        pal = np.array([(.95, .62, .03), (.03, .12, .6), (.9, .9, .88)])
        return pal[(d + k) % 3]

    def sutopu(p):
        k, d, *_ = dilim(p)
        return np.array([(.95, .6, .03), (.03, .13, .62), (.95, .6, .03)])[d]

    def hentbol(p):
        i, _ = panel(p)
        return np.where((i < 12)[:, None], (.95, .5, .05), np.where((i % 2 == 0)[:, None], (.03, .12, .62), (.9, .9, .88)))

    def tenis_u(p):
        x, y, z = p.T
        f = x * x - y * y - .95 * z
        g = np.stack([2 * x, -2 * y, np.full_like(z, -.95)], 1)
        g -= (g * p).sum(1)[:, None] * p
        return np.abs(f) / np.linalg.norm(g, axis=1).clip(.2)

    def tenis(p):
        c = R((.62, .85, .05), len(p))
        c[tenis_u(p) < .05] = (.92, .94, .85)
        return c
    r = np.random.default_rng(1)
    kabar = lambda p: dikis(panel(p)[1])
    T = {'futbol': (futbol, kabar, dict(rough=.3, coat=.5)),
         'yama': (lambda p: futbol(p), kabar, dict(rough=.3, coat=.5)),
         'basket': (basket, lambda p: dikis(basket_u(p), .035, .02) + r.normal(0, .003, len(p)) * np.hypot(p[:, 0], p[:, 2]), dict(rough=.5, spec=.4)),
         'voley': (voley, lambda p: dikis(dilim_u(p), .03, .02), dict(rough=.4, coat=.3)),
         'tenis': (tenis, lambda p: dikis(tenis_u(p), .06, .03) + r.normal(0, .007, len(p)) * np.hypot(p[:, 0], p[:, 2]), dict(rough=1, spec=.1)),
         'hentbol': (hentbol, kabar, dict(rough=.45, coat=.2)),
         'sutopu': (sutopu, lambda p: dikis(dilim_u(p), .03, .02), dict(rough=.45, coat=.2))}
    for ad, (c, y, m) in T.items():
        piv = kur(96, 2.1)
        o = kure(c, y, m)
        if ad == 'yama':  # yalnız beşgenler
            import bmesh
            b = bmesh.new(); b.from_mesh(o.data); b.verts.ensure_lookup_table()
            i, u = panel(np.array([v.co[:] for v in b.verts]))
            bmesh.ops.delete(b, geom=[v for v in b.verts if i[v.index] >= 12 or u[v.index] < .035], context='VERTS')
            b.to_mesh(o.data); b.free()
            # Arkadaki beşgenler topun içinden görünmesin.
            h = kure(futbol, lambda p: -.02 + 0 * p[:, 0], m)
            h.is_holdout = True
        from mathutils import Matrix
        taban = Matrix.Rotation(.45, 4, 'Z') @ Matrix.Rotation(.35, 4, 'Y')
        for k in range(KARE):
            o.matrix_local = Matrix.Rotation(2 * math.pi * k / KARE, 4, 'X') @ taban
            cek(f'{OUT}/top/{ad}_{k:02d}.png')


# ---------------------------------------------------------------- seyirci
def seyirci():
    """Göz 96x144: gövde (boyanır) ve baş+kol katmanı; iki duruş, dört ten, iki saç."""
    global X, Y, Z, AX, N, LIM
    N, LIM = 120, 1.3
    AX = np.linspace(-LIM, LIM, N, dtype=np.float32)
    X, Y, Z = np.meshgrid(AX, AX, AX, indexing='ij')
    ten = [(.80, .53, .36), (.55, .28, .13), (.25, .1, .045), (.88, .62, .46)]
    sac = [(.02, .012, .008), (.06, .03, .015), (.01, .008, .01), (.25, .12, .035)]
    govde0 = bir(elips((0, -.75, 0), (.5, .58, .32)), elips((0, -.35, 0), (.5, .24, .28)), .15)
    bas = bir(elips((0, .35, 0), (.34, .38, .35)), elips((0, .14, .05), (.26, .22, .26)), .1)
    for poz in (0, 1):
        el = [(s * .62, -.75, .28) if poz == 0 else (s * .74, .78, .1) for s in (-1, 1)]
        om = [(s * .44, -.34, 0) for s in (-1, 1)]
        dir_ = [(s * .66, -.62, .02) if poz == 0 else (s * .76, .1, .05) for s in (-1, 1)]
        govde, kol = govde0, np.full_like(X, 9)
        for o, d, e in zip(om, dir_, el):
            govde = bir(govde, kapsul(o, tuple(a + (b - a) * .6 for a, b in zip(o, d)), .14), .06)
            kol = np.minimum(kol, np.minimum(np.minimum(kapsul(o, d, .09), kapsul(d, e, .085)), elips(e, (.12,) * 3)))
        kur(96, 2.9, 32, h=144)
        I.PIV.rotation_euler = (math.radians(22), 0, 0)
        g = yuzey(govde, 'g', boya(rough=.75))
        k = yuzey(np.minimum(kol, bas), 'k', boya(rough=.6)); k.is_holdout = True
        cek(f'{OUT}/seyirci/govde{poz}.png')
        g.is_holdout, k.is_holdout = True, False
        goz = yuzey(np.minimum(elips((-.13, .33, .32), (.045, .065, .04)), elips((.13, .33, .32), (.045, .065, .04))), 'e', boya((.01, .01, .01), .2))
        for t in range(4):
            k.data.materials[0] = boya(ten[t], .6)
            for st in (0, 1):
                kabuk = bas - (.06 if st == 0 else .09)
                h = kes(kabuk, (.3 + .6 * Z - Y) / 1.17) if st == 0 else kes(bir(kabuk, elips((0, .1, -.16), (.4, .5, .26)), .1), np.minimum(Z - .06, .52 - Y))
                h = yuzey(h, 'h', boya(sac[t] if st == 0 else sac[(t + 3) % 4], .5))
                cek(f'{OUT}/seyirci/bas{poz}{t}{st}.png')
                bpy.data.objects.remove(h)


# ---------------------------------------------------------------- zemin
def zemin():
    r = np.random.default_rng(2)
    # Çim: kenarları birbirine oturan 4x4 birimlik kare; tek tek ot yaprakları
    kur(512, 4, 32)
    for o in [o for o in bpy.data.objects if o.type == 'LIGHT']:
        bpy.data.objects.remove(o)
    g = bpy.data.lights.new('g', 'SUN'); g.energy, g.angle = 3.2, .15
    go = bpy.data.objects.new('g', g); go.rotation_euler = (math.radians(-38), math.radians(-24), 0)
    bpy.context.collection.objects.link(go)
    n = 9000
    p = r.uniform(-2, 2, (n, 2)); a = r.uniform(0, 2 * math.pi, n)
    L, w, eg = r.uniform(.1, .24, n), r.uniform(.008, .016, n), r.uniform(.3, 1, n)
    d, q = np.stack([np.cos(a), np.sin(a)], 1), np.stack([-np.sin(a), np.cos(a)], 1)
    V, F, T = [], [], []
    for dx in (-4, 0, 4):
        for dy in (-4, 0, 4):
            b = p + (dx, dy)
            ok = (np.abs(b) < 2.3).all(1)
            b, dd, qq, l, ww, e = b[ok], d[ok], q[ok], L[ok, None], w[ok, None], eg[ok, None]
            z = np.zeros((len(b), 1))
            s = sum(len(v) for v in V)
            m = len(b)
            V += [np.hstack([b - qq * ww, z]), np.hstack([b + qq * ww, z]), np.hstack([b + dd * l * .45 * e - qq * ww * .8, z + l * .6]),
                  np.hstack([b + dd * l * .45 * e + qq * ww * .8, z + l * .6]), np.hstack([b + dd * l * e, z + l * .8])]
            i = np.arange(m) + s
            F += [np.stack([i, i + m, i + 3 * m], 1), np.stack([i, i + 3 * m, i + 2 * m], 1), np.stack([i + 2 * m, i + 3 * m, i + 4 * m], 1)]
    orgu('cim', np.concatenate(V), np.concatenate(F), boya((.7, .7, .7), .6), False)
    orgu('yer', [(-3, -3, 0), (3, -3, 0), (3, 3, 0), (-3, 3, 0)], [(0, 1, 2, 3)], boya((.25, .25, .25), 1), False)
    cek(f'{OUT}/zemin/cim.png')
    # Parke: 8 sıra kayın tahtası, dikişleri şaşırtmalı; 4x8 birim
    import salon_render
    kur(512, 8, 48, h=1024)
    for s in range(-1, 9):
        kay = r.uniform(0, 4)
        ren = {}
        for k in range(-2, 4):
            boy = 4.
            y0 = -4 + kay + k * boy
            sira = (s % 8, k % 2)
            if sira not in ren:
                ren[sira] = r.uniform(.72, 1.15), r.uniform(-20, 20)
            kk, of = ren[sira]
            m = salon_render.ahsap(1, 1, 'y')
            rm = [nn for nn in m.node_tree.nodes if nn.type == 'VALTORGB'][0].color_ramp.elements
            rm[0].color, rm[1].color = (.40 * kk, .19 * kk, .07 * kk, 1), (.66 * kk, .37 * kk, .15 * kk, 1)
            mp = [nn for nn in m.node_tree.nodes if nn.type == 'MAPPING'][0]
            mp.inputs['Location'].default_value = (of, of * 1.7, of * .3)
            x0 = -2 + s * .5
            g_ = .012
            I.PIV = I.PIV
            o = I.duz('t', m, [(x, y, z) for z in (-.1, 0) for x, y in ((x0 + g_, y0 + g_), (x0 + .5 - g_, y0 + g_), (x0 + .5 - g_, y0 + boy - g_), (x0 + g_, y0 + boy - g_))],
                      [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
            b = o.modifiers.new('b', 'BEVEL'); b.width, b.segments = .01, 2
    for o in [o for o in bpy.data.objects if o.type == 'LIGHT']:
        bpy.data.objects.remove(o)
    S().world.node_tree.nodes['Background'].inputs[1].default_value = 1.5
    cek(f'{OUT}/zemin/parke.png')


# ---------------------------------------------------------------- tuşlar
def tus():
    def torna(prof, mat, at=(0, 0, 0)):
        import bmesh
        o = I.torna(prof, mat, seg=128)
        b = bmesh.new(); b.from_mesh(o.data)  # uç kapakları: yalnız halka kalsın
        bmesh.ops.delete(b, geom=[f for f in b.faces if len(f.verts) > 4], context='FACES_ONLY')
        b.to_mesh(o.data); b.free()
        o.rotation_euler = (math.radians(90), 0, 0)
        o.location = at
        return o
    altin = lambda: boya((1, .66, .2), .24, 0, 1)
    halka = [(.86, -.1), (.97, -.06), (1.0, .02), (.97, .1), (.9, .13), (.84, .09), (.82, 0)]
    kubbe = [(.83 * math.cos(t), .05 + .34 * math.sin(t)) for t in np.linspace(0, math.pi / 2 - .002, 24)]
    kubbe = [(.83, -.1)] + kubbe
    kur(256, 2.12, 64, False)
    torna(halka, altin())
    d = torna([(.83, -.12), (.83, .0), (.001, .0)], boya((.02, .012, .01), .7))
    cek(f'{OUT}/tus/halka.png')
    for ad, m in (('kubbe', ((.8, .8, .8), .6, 0, 0, 0)), ('parlak', ((0, 0, 0), .12, 1))):
        kur(256, 2.12, 64)
        if ad == 'parlak':
            S().world.node_tree.nodes['Background'].inputs[1].default_value = .25
        torna(kubbe, boya(*m))
        cek(f'{OUT}/tus/{ad}.png')
    # Joystick: pirinç çember, çuha yatak, dört yön çivisi; ceviz-pirinç topuz
    kur(320, 2.12, 64, False)
    torna([(.9, -.1), (.98, -.05), (1, .02), (.97, .08), (.93, .08), (.9, .02)], altin())
    torna([(.91, -.14), (.91, -.03), (.5, -.1), (.001, -.12)], boya((.015, .07, .045), 1))
    for k in range(4):
        a = k * math.pi / 2
        o = I.torna([(.07, -.08), (.07, 0), (.045, .03), (.001, .035)], altin(), seg=32)
        o.rotation_euler = (math.radians(90), 0, 0)
        o.location = (.72 * math.cos(a), .72 * math.sin(a), 0)
    cek(f'{OUT}/tus/yatak.png')
    kur(192, 2.12, 64, False)
    import salon_render
    torna([(.9, -.3), (.98, -.1), (.96, .08), (.86, .2)], altin())
    torna([(.87, .1)] + [(.87 * math.cos(t), .16 + .45 * math.sin(t)) for t in np.linspace(0, math.pi / 2 - .002, 24)], altin())
    cek(f'{OUT}/tus/topuz.png')


if __name__ == '__main__':
    for a in sys.argv[1:]:
        ad, _, p = a.partition(':')
        globals()[ad](*(p.split(':') if p else []))
