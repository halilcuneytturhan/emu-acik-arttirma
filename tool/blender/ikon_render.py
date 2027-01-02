"""Piksel ikonların SDF katmanlarını gerçek 3B nesneye çevirir ve Cycles ile çizer.

  python ikon_render.py [ikon ...]      (boşsa ikonlar.txt'deki hepsi)

Önce `flutter test tool/blender/katman_aktar_test.dart` çalışmış olmalı.
Gerekenler: pip install bpy numpy scipy scikit-image pillow
"""
import json, math, os, sys
import bpy
import numpy as np
from scipy.ndimage import gaussian_filter
from skimage.measure import marching_cubes

HERE = os.path.dirname(os.path.abspath(__file__))
SRC, OUT = f'{HERE}/out/katman', f'{HERE}/out/ikon'
RES = 256


def lin(c):
    return [(v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4) for v in c]


YEMEK = {'c_burger', 'c_toast', 'c_waffle', 'c_pasta', 'c_simit', 'c_wrap', 'c_onigiri', 'c_sushi', 'c_chef', 'pizza',
         'egg', 'cupcake', 'bowl', 'c_apple', 'c_fridge', 'flame', 'fish', 'sun', 'palm', 'emoji', 'smile'}
# Düz şeritleri küre yüzeyine sarılan toplar; küre değil yassı disk olması gerekenler.
TOPLAR = {'basket', 'volley', 'tennis', 'c_wave'}
DISK = {'c_target', 'clock'}
AD = ''


def material(ramp, bias, glass=False):
    r, g, b = ramp[2]
    hi = ramp[3]
    mid = [(a * .45 + c * .55) for a, c in zip(ramp[2], hi)]
    sat = max(mid) - min(mid)
    gold = mid[0] > .75 and .55 < mid[1] < .85 and mid[2] < .45
    m = bpy.data.materials.new('m')
    m.use_nodes = True
    p = m.node_tree.nodes['Principled BSDF']
    i = p.inputs
    i['Base Color'].default_value = (*lin(mid), 1)
    if gold and AD in YEMEK:
        i['Base Color'].default_value = (.9, .47, .09, 1)
        i['Roughness'].default_value = .4
        i['Coat Weight'].default_value = .35
    elif gold:  # pirinç/altın: müzayede salonunun ana madeni
        i['Base Color'].default_value = (1, .7, .2, 1)
        i['Metallic'].default_value = 1
        i['Roughness'].default_value = .2
    elif sat < .1 and .4 < max(mid) < .82:  # çelik/gümüş
        i['Metallic'].default_value = 1
        i['Roughness'].default_value = .28
    else:  # cilalı mine
        i['Roughness'].default_value = .34
        i['Coat Weight'].default_value = .7
        i['Coat Roughness'].default_value = .08
    return m


def build(name):
    meta = json.load(open(f'{SRC}/{name}.json'))
    n, span, layers = meta['n'], meta['span'], meta['layers']
    data = np.fromfile(f'{SRC}/{name}.f32', np.float32).reshape(len(layers), n, n)
    step = 2 * span / (n - 1)
    ax = np.linspace(-span, span, n)
    X, Y = np.meshgrid(ax, ax)
    front = np.full((n, n), -1.0)
    kure = None
    for li, (L, d) in enumerate(zip(layers, data)):
        if AD in DISK:
            L['sphere'] = None
        if AD in TOPLAR:
            if L['sphere']:
                kure = L['sphere']
            elif kure:
                L['sphere'] = kure
        d = np.clip(d, -3, 3)
        gy, gx = np.gradient(d, step)
        d = gaussian_filter(d / np.clip(np.hypot(gx, gy), .5, 2), .6)
        mask = d < 0
        if not mask.any():
            continue
        inner = -d.min()
        under = front[mask]
        under = under[under > 0]
        base = float(np.percentile(under, 92)) if len(under) > mask.sum() * .3 else 0
        if L['sphere']:
            cx, cy, r = L['sphere']
            rr = (X - cx) ** 2 + (Y - cy) ** 2
            # Küre yüzeyine oturan desen (top dikişi, kıta) küreden hafif kabarır.
            grow = 1 + .012 * li
            zc = 0 if base == 0 or base > r * .6 and r > .5 else base
            top = zc + np.sqrt(np.clip((r * grow) ** 2 - rr, 0, None))
            zmax = zc + r * grow + .1
            zs = np.arange(-min(r, .9) - .1 if zc == 0 else zc - r - .1, zmax, step)
            Z = zs[None, None, :]
            sph = np.sqrt(rr[..., None] + (Z - zc) ** 2) - r * grow
            vol = np.maximum(d[..., None], sph)
        else:
            H = float(np.clip(inner * .75, .07, .3))
            if base:
                H = max(H * .6, base + min(.07, .03 + inner * .25))
            r = min(.1, inner * .75, H * .9)
            zs = np.arange(-H - .08, H + .08, step)
            q1, q2 = d[..., None] + r, np.abs(zs)[None, None, :] - H + r
            vol = np.minimum(np.maximum(q1, q2), 0) + np.hypot(np.maximum(q1, 0), np.maximum(q2, 0)) - r
            top = np.full((n, n), H)
        if vol.min() >= 0:
            continue
        pad = np.pad(vol, 1, constant_values=1)
        v, f, *_ = marching_cubes(pad.astype(np.float32), 0)
        v -= 1
        co = np.stack([-span + v[:, 1] * step, span - v[:, 0] * step, zs[0] + v[:, 2] * step], 1)
        me = bpy.data.meshes.new('l')
        me.from_pydata(co.tolist(), [], f[:, ::-1].tolist())
        me.validate()
        me.update()
        # Yüz yönü dışarı baksın.
        a = co[f[:, ::-1]]
        if np.einsum('ij,ij->', a[:, 0], np.cross(a[:, 1], a[:, 2])) < 0:
            me.flip_normals()
        me.shade_smooth()
        o = bpy.data.objects.new('l', me)
        o['ikon'] = 1
        me.materials.append(material(L['ramp'], L['bias']))
        bpy.context.collection.objects.link(o)
        o.parent = PIV
        front[mask] = np.maximum(front[mask], top[mask])


def duz(name, mat, verts, faces, smooth=False):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    import bmesh
    b = bmesh.new(); b.from_mesh(me)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    b.to_mesh(me); b.free()
    if smooth:
        me.shade_smooth()
    o = bpy.data.objects.new(name, me)
    o['ikon'] = 1
    me.materials.append(mat)
    bpy.context.collection.objects.link(o)
    o.parent = PIV
    return o


GOLD = [[.4, .25, .02], [.6, .42, .05], [.82, .62, .12], [.94, .78, .29]]
WOOD = [[.2, .08, .04], [.3, .13, .06], [.42, .19, .09], [.52, .25, .12]]
RED = [[.3, .03, .05], [.5, .05, .08], [.68, .1, .14], [.78, .16, .2]]


def elmas():
    """Yüzeyleri düz kesim mavi taş."""
    n = 8
    def ring(r, y, off=0):
        return [(r * math.cos(2 * math.pi * (k + off) / n), y, r * math.sin(2 * math.pi * (k + off) / n)) for k in range(n)]
    v = ring(.52, .58) + ring(.9, .2, .5) + [(0, -.86, 0)]
    f = [tuple(range(n))]
    for k in range(n):
        a, b = k, (k + 1) % n
        f += [(a, b, n + a), (b, n + b, n + a), (n + a, n + b, 2 * n)]
    ms = []
    for k, c in enumerate([(.02, .13, .8), (.05, .3, 1), (.16, .52, 1), (.45, .78, 1), (.01, .07, .5)]):
        m = bpy.data.materials.new('elmas')
        m.use_nodes = True
        i = m.node_tree.nodes['Principled BSDF'].inputs
        i['Base Color'].default_value = (*c, 1)
        i['Roughness'].default_value = .08
        i['Coat Weight'].default_value = 1
        ms.append(m)
    o = duz('elmas', ms[0], v, f)
    for m in ms[1:]:
        o.data.materials.append(m)
    for k, p in enumerate(o.data.polygons):
        p.material_index = 3 if k == 0 else [1, 2, 0, 3, 2, 4, 1, 0, 2, 1, 4][k % 11]
    o.rotation_euler = (math.radians(8), math.radians(11), 0)


def torna(prof, mat, axis='y', seg=48, at=(0, 0, 0), rot=0):
    """Profil (yarıçap, boy) -> dönel gövde; rot: z ekseninde derece."""
    v, f = [], []
    for r, h in prof:
        for k in range(seg):
            a = 2 * math.pi * k / seg
            v.append((r * math.cos(a), h, r * math.sin(a)))
    m = len(prof)
    for j in range(m - 1):
        for k in range(seg):
            a, b = j * seg + k, j * seg + (k + 1) % seg
            f.append((a, b, b + seg, a + seg))
    f += [tuple(range(seg)), tuple(range((m - 1) * seg, m * seg))]
    o = duz('torna', mat, v, f)
    for p in o.data.polygons:
        p.use_smooth = len(p.vertices) == 4
    if hasattr(o.data, 'set_sharp_from_angle'):
        o.data.set_sharp_from_angle(angle=math.radians(40))
    b = o.modifiers.new('b', 'BEVEL'); b.width = .012; b.segments = 2; b.limit_method = 'ANGLE'
    o.location = at
    o.rotation_euler = (0, 0, math.radians(rot))
    return o


def para():
    g = material(GOLD, 0)
    o = torna([(.86, -.13), (.9, -.1), (.9, .1), (.86, .13), (.74, .13), (.71, .08), (0.001, .08)], g, seg=72)
    o.rotation_euler = (math.radians(90), 0, 0)
    c = bpy.data.curves.new('t', 'FONT')
    c.body = 'E'
    c.font = bpy.data.fonts.load(f'{HERE}/../../assets/fonts/Inter-900.ttf')
    c.size, c.extrude, c.bevel_depth = 1.15, .05, .02
    c.align_x, c.align_y = 'CENTER', 'CENTER'
    t = bpy.data.objects.new('t', c)
    t['ikon'] = 1
    t.location = (0, 0, .1)
    c.materials.append(g)
    bpy.context.collection.objects.link(t)
    t.parent = PIV


def tokmak():
    w, g = material(WOOD, 0), material(GOLD, 0)
    a = 45
    d = lambda t: (-.22 + t * math.sin(math.radians(45)), .26 - t * math.cos(math.radians(45)), 0)
    torna([(.07, 0), (.075, -.5), (.1, -.95), (.11, -1.12), (.07, -1.2)], w, at=(-.22, .26, 0), rot=a)
    torna([(.27, -.52), (.31, -.48), (.31, -.32), (.24, -.27), (.24, .27), (.31, .32), (.31, .48), (.27, .52)],
          w, at=(-.22, .26, 0), rot=a + 90)
    for s in (-.27, .27):
        r = math.radians(a + 90)
        torna([(.255, -.045), (.275, -.03), (.275, .03), (.255, .045)], g,
              at=(-.22 - s * math.sin(r), .26 + s * math.cos(r), 0), rot=a + 90)
    torna([(.5, -.07), (.54, -.03), (.54, .03), (.48, .07)], w, at=(-.35, -.72, 0))
    torna([(.545, -.02), (.555, 0), (.545, .02)], g, at=(-.35, -.72, 0))


OZEL = {'gem': elmas, 'coin': para, 'gavel': tokmak}


def area(loc, size, power, color):
    l = bpy.data.lights.new('a', 'AREA')
    l.size, l.energy, l.color = size, power, color
    o = bpy.data.objects.new('a', l)
    o.location = loc
    bpy.context.collection.objects.link(o)
    from mathutils import Vector
    o.rotation_euler = (-Vector(loc)).to_track_quat('-Z', 'Y').to_euler()


def scene(res=RES, samples=48):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.samples = samples
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 6
    if os.environ.get('TEK'):
        s.render.threads_mode, s.render.threads = 'FIXED', 1
    s.render.resolution_x = s.render.resolution_y = res
    s.render.film_transparent = True
    s.render.image_settings.color_mode = 'RGBA'
    s.render.use_persistent_data = True
    s.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w')
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (.62, .58, .55, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = .7
    area((-3, 3.4, 4), 2.2, 190, (1, .93, .82))
    area((3.5, .5, 3), 1.2, 45, (.75, .85, 1))
    area((1.5, 3, -2.5), 2, 110, (1, .8, .55))
    c = bpy.data.cameras.new('c')
    c.type = 'ORTHO'
    c.ortho_scale = 2.2
    co = bpy.data.objects.new('c', c)
    co.location = (0, 0, 6)
    bpy.context.collection.objects.link(co)
    s.camera = co


if __name__ == '__main__':
    names = sys.argv[1:] or open(f'{HERE}/ikonlar.txt').read().split()
    os.makedirs(OUT, exist_ok=True)
    scene()
    for k in names:
        for o in list(bpy.data.objects):
            if 'ikon' in o:
                bpy.data.objects.remove(o)
        PIV = bpy.data.objects.new('p', None)
        PIV['ikon'] = 1
        bpy.context.collection.objects.link(PIV)
        AD = k
        OZEL[k]() if k in OZEL else build(k)
        PIV.rotation_euler = (math.radians(-14), math.radians(20), math.radians(0))
        bpy.context.scene.render.filepath = f'{OUT}/{k}.png'
        bpy.ops.render.render(write_still=True)
