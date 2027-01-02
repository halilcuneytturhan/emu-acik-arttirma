"""EMU Karakterleri kategorisinin kapağı ve kartları: gerçek tüylü oyuncaklar,
gün ışığında çayırda çekilmiş fotoğraf gibi.

  python emu_foto.py kapak            -> out/emu/cover.png
  python emu_foto.py pamuk kor ...    -> out/emu/<karakter>.png
  python emu_foto.py hepsi            -> 30 kart
Sonra: python tool/make_emu_cards.py tool/blender/out/emu
"""
import os, re, sys, math
import numpy as np
import bpy
from mathutils import Vector
import karakter_model as K

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = HERE + '/out/emu'
os.makedirs(OUT, exist_ok=True)
SRC = open(HERE + '/../../lib/core/wallet.dart', encoding='utf-8').read()
PAKET = {}
for m in re.finditer(r"const (pack\w+) = CharacterPack\((.*?)\);", SRC, re.S):
    PAKET[m[1]] = m[2]
KAR = {m[1]: m.groups() for m in re.finditer(r"  EmuCharacter\('(\w+)', '[^']+', (pack\w+), 0xFF(\w{6}), 0xFF(\w{6}), '(\w+)'(.*?)\),", SRC)}
S = bpy.context.scene


def lin(h):
    h = h.lstrip('#')
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c]


def renk(ad, t):
    k = re.match(r'(#[0-9A-F]{6}|[a-z]+)([+-][.0-9]+)?(?:@([.0-9]+))?$', ad)
    c = np.array(lin(t.get(k[1], k[1]))); q = float(k[2] or 0)
    return tuple(c * (1 - abs(q)) + (abs(q) if q > 0 else 0)) + (1,), float(k[3] or 1)


def mal(tur, c, a=1.):
    m = bpy.data.materials.new('m'); m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']; I = b.inputs
    I['Base Color'].default_value = c
    I['Roughness'].default_value = {'p': .9, 'k': .8, 'g': .22, 'm': .22, 'c': .06, 'e': .5}[tur]
    if tur in 'pk': I['Sheen Weight'].default_value = .5
    if tur == 'm': I['Metallic'].default_value = 1
    if tur == 'g': I['Coat Weight'].default_value = .6
    if tur == 'e' and max(c[:3]) < .99 or tur == 'e' and min(c[:3]) < .9:
        I['Emission Color'].default_value = c; I['Emission Strength'].default_value = 1.2
    if a < 1:  # cam fanus
        t = m.node_tree; gl = t.nodes.new('ShaderNodeBsdfGlossy'); tr = t.nodes.new('ShaderNodeBsdfTransparent'); mx = t.nodes.new('ShaderNodeMixShader'); fr = t.nodes.new('ShaderNodeFresnel')
        gl.inputs['Roughness'].default_value = .02; fr.inputs['IOR'].default_value = 1.35
        t.links.new(fr.outputs[0], mx.inputs[0]); t.links.new(tr.outputs[0], mx.inputs[1]); t.links.new(gl.outputs[0], mx.inputs[2])
        t.links.new(mx.outputs[0], t.nodes['Material Output'].inputs['Surface'])
    return m


def kil(c, koyu=.8):
    """Işığı içinden geçiren, teli telinden az farklı tüy."""
    m = bpy.data.materials.new('kil'); m.use_nodes = True
    t = m.node_tree; N = t.nodes; N.clear()
    o = N.new('ShaderNodeOutputMaterial'); h = N.new('ShaderNodeHairInfo'); r = N.new('ShaderNodeValToRGB')
    r.color_ramp.elements[0].color = tuple(x * koyu for x in c[:3]) + (1,); r.color_ramp.elements[1].color = tuple(min(.95, x * 1.12 + .015) for x in c[:3]) + (1,)
    d = N.new('ShaderNodeBsdfDiffuse'); tl = N.new('ShaderNodeBsdfTranslucent'); g = N.new('ShaderNodeBsdfGlossy'); g.inputs['Roughness'].default_value = .45
    a = N.new('ShaderNodeMixShader'); a.inputs[0].default_value = .35; b = N.new('ShaderNodeMixShader'); b.inputs[0].default_value = .05
    L = t.links.new
    L(h.outputs['Random'], r.inputs[0]); L(r.outputs[0], d.inputs[0]); L(r.outputs[0], tl.inputs[0])
    L(d.outputs[0], a.inputs[1]); L(tl.outputs[0], a.inputs[2]); L(a.outputs[0], b.inputs[1]); L(g.outputs[0], b.inputs[2]); L(b.outputs[0], o.inputs['Surface'])
    return m


def cevir(v):
    v = np.asarray(v, float)
    return np.stack([v[..., 0], -v[..., 2], v[..., 1]], -1)


def nesne(ad, v, f, m, M4=None, bol=0):
    d = bpy.data.meshes.new(ad); d.from_pydata(v.tolist(), [], [list(map(int, t)) for t in f]); d.update()
    o = bpy.data.objects.new(ad, d); S.collection.objects.link(o); d.materials.append(m)
    d.shade_smooth()
    return o


def teller(ad, P, m, yc, yu):
    """P: (tel, nokta, 3). Uca doğru incelir."""
    n, k = P.shape[:2]
    c = bpy.data.hair_curves.new(ad); c.add_curves([k] * n)
    c.position_data.foreach_set('vector', P.astype(np.float32).ravel())
    r = c.attributes.get('radius') or c.attributes.new('radius', 'FLOAT', 'POINT')
    r.data.foreach_set('value', np.tile(np.linspace(yc, yu, k), n).astype(np.float32))
    o = bpy.data.objects.new(ad, c); S.collection.objects.link(o); c.materials.append(m)
    return o


def serp(v, f, n, rg):
    a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
    cr = np.cross(b - a, c - a); A = np.linalg.norm(cr, axis=1)
    i = rg.choice(len(f), n, p=A / A.sum()); u, w = rg.random(n), rg.random(n)
    q = u + w > 1; u[q], w[q] = 1 - u[q], 1 - w[q]
    vn = K.normal(v, f); vn = np.nan_to_num(vn)
    k = (1 - u - w)[:, None]
    N = vn[f[i, 0]] * k + vn[f[i, 1]] * u[:, None] + vn[f[i, 2]] * w[:, None]
    return a[i] * k + b[i] * u[:, None] + c[i] * w[:, None], N / np.maximum(1e-6, np.linalg.norm(N, axis=1, keepdims=True)), A.sum() / 2


def karakter(cid, yer=(0, 0, 0), don=0., olcek=1., sik=1., tohum=1):
    _, paket, body, belly, tip, ek = KAR[cid]
    rg = np.random.default_rng(tohum)
    gz = int((re.search(r'eyes: (\d)', ek) or [0, 0])[1]); iz = re.search(r'iris: 0xFF(\w{6})', ek)
    pk = PAKET.get(paket, ''); pr = re.search(r'0xFF(\w{6})', pk)
    T = {'body': body, 'belly': belly, 'iris': iz[1] if iz else pr[1] if pr else '4A90E2'}
    gece, robot = cid == 'gece', tip == 'robot'
    ad = ['govde', 'kolsol', 'kolsag', 'kulak_' + ('gece' if gece else tip), 'goz_robot' if robot else 'goz_gece' if gece else f'goz{gz}']
    if not robot and not gece and gz in (0, 2) and (iz or 'price:' in pk or 'pro: true' in pk): ad.append(f'iris{gz}')
    ad += ['agiz_gaga' if tip == 'chick' else 'agiz_gulus' if tip == 'frog' or cid == 'kral' else 'agiz_gece' if gece else 'agiz', 'yanak_robot' if robot else 'yanak', 'oz_' + cid, f'oz_{cid}_bas', 'ayak']
    if tip == 'cat' and not gece: ad.append('biyik')
    yuzey = 'm' if cid == 'altin_bip' else 'g' if cid in ('bip', 'lacivert', 'zumrut', 'inci') and tip != 'bunny' else 'p'
    boy = .1 if tip != 'frog' else .06
    cs, sn = math.cos(don), math.sin(don)
    def dun(v):
        v = cevir(v) + (0, 0, K.ayak if hasattr(K, 'ayak') else 1.68)
        x, y = v[..., 0] * cs - v[..., 1] * sn, v[..., 0] * sn + v[..., 1] * cs
        return np.stack([x, y, v[..., 2]], -1) * olcek + np.array(yer)
    # Tüyün örtmemesi gereken yüz parçaları
    engel = [p[0][0] for a in ad if a.startswith(('goz', 'agiz', 'iris', 'yanak')) for p in K.M.get(a, [])]
    engel = np.concatenate(engel) if engel else np.zeros((1, 3))
    from mathutils.kdtree import KDTree
    kd = KDTree(len(engel)); [kd.insert(Vector(p), i) for i, p in enumerate(engel)]; kd.balance()
    for a in ad:
        for (v, f), mt, rn, *_ in K.M.get(a, []):
            f = np.asarray(f)
            c, sa = renk(rn, T)
            b = mt == 'b' and yuzey == 'p'
            tur = yuzey if mt == 'b' else mt
            nesne(a, dun(v), f, mal(tur, tuple(x * .75 for x in c[:3]) + (1,) if b else c, sa))
            if not b: continue
            p, n, alan = serp(np.asarray(v, float), f, 200000, rg)
            m = int(min(200000, alan * 9500 * sik)); p, n = p[:m], n[:m]
            uz = np.full(m, boy) * rg.uniform(.65, 1.15, m)
            if a == 'govde':
                if rn == 'body':  # karnın altı boş kalsın
                    k = ((p[:, 0] / .7) ** 2 + ((p[:, 1] + .71) / .52) ** 2 < 1) & (p[:, 2] > 0); p, n, uz = p[~k], n[~k], uz[~k]
                if p[:, 2].max() > 0:
                    d = np.array([kd.find(Vector(q))[2] if q[2] > .3 and -.8 < q[1] < .6 else 9 for q in p])
                    k = d > .035; p, n, uz, d = p[k], n[k], uz[k], d[k]
                    uz *= np.clip(d / .2, .28, 1)
            # Tüy aşağı ve hafif yana yatar
            yat = np.array([0, -1, .1]) * .75 + rg.normal(0, .28, n.shape)
            yat -= n * (yat * n).sum(1, keepdims=True)
            t = np.linspace(0, 1, 5)[None, :, None]
            dal = .035 * np.sin(p[:, [1, 2, 0]] * 9 + 1)
            P = p[:, None] + (n[:, None] * (t * .8 - .25 * t ** 2) + (yat + dal * 4)[:, None] * t ** 1.6 * .8) * uz[:, None, None]
            teller(a + '_tuy', dun(P), kil(c), .0052 * olcek, .0012 * olcek)


def cayir(rg, en=9, derin=(-7, 24), kam=-14, say=70000, seyrek=None):
    """Toprak, çimen telleri, papatyalar ve arkada bulanık ağaçlar."""
    yuk = lambda x, y: .1 * np.sin(x * .7 + 1) * np.cos(y * .5) + .05 * np.sin(x * 1.9 + y * 1.3) + .012 * np.maximum(0, y) ** 1.6
    g = np.linspace(-30, 30, 80); h = np.linspace(-12, 48, 80)
    X, Y = np.meshgrid(g, h); v = np.stack([X, Y, yuk(X, Y) - .03], -1).reshape(-1, 3)
    nesne('toprak', v, K.izgara(80, 80, False), tp := mal('p', (.045, .10, .014, 1)))
    tp.node_tree.nodes['Principled BSDF'].inputs['Sheen Weight'].default_value = 0; tp.node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value = .1
    x = rg.uniform(-1, 1, say); y = derin[0] + (derin[1] - derin[0]) * rg.random(say) ** 1.5; x = x * (en * .55 + (y - derin[0]) * .28)
    k = np.ones(say, bool)
    for (ox, oy, r) in seyrek or []: k &= ((x - ox) ** 2 + ((y - oy) * 1.2) ** 2) > (r * rg.uniform(.75, 1.05, say)) ** 2
    x, y = x[k], y[k]; n = len(x)
    b = rg.uniform(.28, .75, n) * (1 + .3 * np.sin(x * 2) * np.sin(y * 1.7)); b *= .72
    a = rg.uniform(0, 2 * np.pi, n); e = rg.uniform(.1, .6, n) * b; t = np.linspace(0, 1, 6)
    P = np.stack([x[:, None] + np.cos(a)[:, None] * e[:, None] * t ** 2, y[:, None] + np.sin(a)[:, None] * e[:, None] * t ** 2, (yuk(x, y) - .03)[:, None] + b[:, None] * (t - .18 * t ** 3)], -1)
    for i, c in enumerate(((.10, .22, .025, 1), (.17, .30, .04, 1), (.30, .33, .09, 1))):
        q = rg.permutation(n)[:n if i == 0 else 0] if False else np.arange(n) % 10
        teller('cim', P[(q < 5) if i == 0 else (q >= 5) & (q < 9) if i == 1 else q == 9], kil(c, .55), .016, .003)
    # papatya
    ak, sa = mal('p', (.85, .85, .82, 1)), mal('p', (.8, .45, .02, 1))
    ym = K.bir(*[K.ell((.13 * math.cos(u), .0, .13 * math.sin(u)), (.085, .012, .038), K.rot('y', -u), 10, 6) for u in np.arange(13) * 2 * np.pi / 13]); gm = K.ell((0, .015, 0), (.062, .04, .062), nu=12, nv=8)
    for _ in range(46):
        px, py = rg.uniform(-5.5, 5.5), rg.uniform(-3.2, 9)
        if any((px - ox) ** 2 + (py - oy) ** 2 < (r + .15) ** 2 or (abs(px - ox) < r and py < oy and py > -2.6) for ox, oy, r in seyrek or []): continue
        z = yuk(px, py) + rg.uniform(.45, .75); Rr = K.R(('x', rg.uniform(.15, .9)), ('z', rg.uniform(-.4, .4)))
        for m_, mm in ((ym, ak), (gm, sa)): nesne('papatya', cevir(m_[0] @ Rr.T) * 1.0 + (px, py, z), m_[1], mm)
    # Ağaçlar: bulanık yaprak öbekleri
    yp = [mal('p', c) for c in ((.05, .13, .02, 1), (.10, .21, .03, 1), (.22, .28, .05, 1), (.025, .06, .015, 1))]
    tm = K.ell((0, 0, 0), 1, nu=8, nv=6); gr = [([], []) for _ in yp]
    for _ in range(9000):
        u = rg.uniform(-26, 26); zz = abs(rg.normal(0, 1)) * (6.5 + 2 * math.sin(u * .45)) + 1.2; r = rg.uniform(.18, .55)
        i = rg.choice(4, p=(.35, .3, .12, .23)); V, F = gr[i]
        V.append(tm[0] * (r, r, r * .6) + (u, rg.uniform(24, 34), zz)); F.append(tm[1] + 0)
    for (V, F), mm in zip(gr, yp):
        o = 0; FF = []
        for a_, b_ in zip(V, F): FF.append(b_ + o); o += len(a_)
        nesne('agac', np.concatenate(V), np.concatenate(FF), mm)


def kutuk(y, h, en):
    """Devrilmiş ağaç gövdesi; arkadakiler üstünde durur."""
    nu, nv = 120, 72; U, V = np.meshgrid(np.linspace(-en, en, nu), np.arange(nv) * 2 * np.pi / nv)
    q = h * (1 + .05 * np.sin(V * 9 + np.sin(U * 2.2) * 1.2) * (.6 + .4 * np.sin(U * 5 + V * 3)) + .03 * np.sin(V * 23 + U * 1.7) + .03 * np.sin(U * 1.3))
    v = np.stack([U, y + np.cos(V) * q, np.sin(V) * q + .1], -1).reshape(-1, 3)
    m = mal('p', (.16, .09, .045, 1)); t = m.node_tree; n = t.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = 3; n.inputs['Detail'].default_value = 10
    mp = t.nodes.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value = (.5, 4, 4); tc = t.nodes.new('ShaderNodeTexCoord'); c = t.nodes.new('ShaderNodeValToRGB'); b = t.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value = .9; b.inputs['Distance'].default_value = .15
    c.color_ramp.elements[0].position = .35; c.color_ramp.elements[0].color = (.035, .02, .012, 1); c.color_ramp.elements[1].position = .68; c.color_ramp.elements[1].color = (.34, .22, .12, 1)
    L = t.links.new; B = t.nodes['Principled BSDF']
    L(tc.outputs['Object'], mp.inputs[0]); L(mp.outputs[0], n.inputs['Vector']); L(n.outputs[0], c.inputs[0]); L(c.outputs[0], B.inputs['Base Color']); L(n.outputs[0], b.inputs['Height']); L(b.outputs[0], B.inputs['Normal'])
    nesne('kutuk', v, K.izgara(nu, nv, False), m)


def isik():
    w = bpy.data.worlds.new('d'); S.world = w; w.use_nodes = True; t = w.node_tree
    bg = t.nodes['Background']; tc = t.nodes.new('ShaderNodeTexCoord'); se = t.nodes.new('ShaderNodeSeparateXYZ'); r = t.nodes.new('ShaderNodeValToRGB')
    e = r.color_ramp.elements; e[0].color = (.95, .88, .72, 1); e[1].position = .6; e[1].color = (.22, .42, .85, 1)
    L = t.links.new; L(tc.outputs['Generated'], se.inputs[0]); L(se.outputs[2], r.inputs[0]); L(r.outputs[0], bg.inputs[0]); bg.inputs[1].default_value = .75
    for ad, g, c, a, y in (('gunes', 4.2, (1, .86, .66), .03, (-.55, .45, -.75)), ('dolgu', .9, (1, .95, .88), .9, (.45, .8, -.35))):
        l = bpy.data.lights.new(ad, 'SUN'); l.energy = g; l.color = c; l.angle = a
        o = bpy.data.objects.new(ad, l); o.rotation_euler = Vector(y).to_track_quat('-Z', 'Y').to_euler(); S.collection.objects.link(o)


def cek(yol, w, h, yer, hedef, odak, mm=85, acik=.3, ornek=96):
    c = bpy.data.cameras.new('k'); o = bpy.data.objects.new('k', c); S.collection.objects.link(o); S.camera = o
    o.location = yer; o.rotation_euler = (Vector(hedef) - Vector(yer)).to_track_quat('-Z', 'Y').to_euler()
    c.lens = mm; c.dof.use_dof = True; c.dof.focus_distance = odak; c.dof.aperture_fstop = mm / 1000 / (2 * acik); c.clip_end = 200
    S.render.engine = 'CYCLES'; S.cycles.samples = ornek; S.cycles.use_denoising = True; S.cycles.device = 'CPU'
    S.cycles.max_bounces = 6; S.cycles.transparent_max_bounces = 12
    S.render.resolution_x, S.render.resolution_y = w, h; S.render.resolution_percentage = 100
    S.view_settings.view_transform = 'AgX'; S.view_settings.look = 'AgX - Medium High Contrast'; S.view_settings.exposure = .55
    S.render.filepath = yol; S.render.image_settings.file_format = 'PNG'; bpy.ops.render.render(write_still=True)


def temizle():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    global S; S = bpy.context.scene


def kapak(olc=1.):
    temizle(); rg = np.random.default_rng(4)
    L = [('kor', 0, -1.1, 0., 1.06), ('roket', -1.95, .1, .25, .92), ('vrak', 1.95, .1, -.25, .92), ('dalga', -1.15, 2.5, .1, .98), ('gece', 1.15, 2.5, -.1, .98)]
    for i, (c, x, y, a, s) in enumerate(L): karakter(c, (x, y, 1.62 if y > 2 else .02), a, s, 1 if y < 0 else .75, i + 1)
    kutuk(2.5, 1.52, 7)
    cayir(rg, seyrek=[(x, y, .95) for _, x, y, *_ in L if y < 2]); isik()
    cek(OUT + '/cover.png', int(900 * olc), int(960 * olc), (0, -17, 4.2), (0, 0, 1.72), 15.6, 78, .15, 96 if olc == 1 else 48)


def kart(cid, olc=1.):
    temizle(); no = list(KAR).index(cid); rg = np.random.default_rng(7 + no)
    karakter(cid, (0, 0, 0), (-.16, 0, .16)[no % 3], 1, 1, 3); cayir(rg, 7, say=45000, seyrek=[(0, 0, .95)]); isik()
    cek(f'{OUT}/{cid}.png', int(400 * olc), int(400 * olc), (0, -14, 2.2), (0, 0, 1.5), 13.1, 118, .2, 36)


if __name__ == '__main__':
    K.kur()
    a = sys.argv[1:]; olc = .5 if 'kucuk' in a else 1.; a = [x for x in a if x != 'kucuk']
    for x in sum([list(KAR) if x == 'hepsi' else [x] for x in a], []): kapak(olc) if x == 'kapak' else kart(x, olc)
