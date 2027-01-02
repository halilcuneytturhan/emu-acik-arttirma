"""Müzayede salonu parçaları: perde, masa, takoz, çerçeve ve tokmak vuruşu.

  python salon_render.py perde|masa|takoz|cerceve|tokmak ...
"""
import math, os, sys
import bpy
import numpy as np
import ikon_render as I
from mathutils import Vector

OUT = f'{I.HERE}/out/salon'
S = lambda: bpy.context.scene


def cam(x, y, scale):
    S().render.resolution_x, S().render.resolution_y = x, y
    S().camera.data.ortho_scale = scale


def render(name):
    S().render.filepath = f'{OUT}/{name}.png'
    bpy.ops.render.render(write_still=True)


def piv():
    p = bpy.data.objects.new('p', None)
    p['ikon'] = 1
    bpy.context.collection.objects.link(p)
    I.PIV = p
    return p


def ahsap(koyu=1.0, olcek=1.0, yon='x'):
    """Ceviz: uzun damar dokusu, cilalı."""
    m = bpy.data.materials.new('ceviz')
    m.use_nodes = True
    t = m.node_tree
    p = t.nodes['Principled BSDF']
    co = t.nodes.new('ShaderNodeTexCoord')
    mp = t.nodes.new('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = tuple(olcek * v for v in ((.7, 7, 7) if yon == 'x' else (7, .7, 7)))
    nz = t.nodes.new('ShaderNodeTexNoise')
    nz.inputs['Scale'].default_value = 1.6
    nz.inputs['Detail'].default_value = 9
    nz.inputs['Distortion'].default_value = 1.1
    r = t.nodes.new('ShaderNodeValToRGB')
    e = r.color_ramp.elements
    e[0].position, e[1].position = .32, .7
    e[0].color = (.028 * koyu, .010 * koyu, .005 * koyu, 1)
    e[1].color = (.19 * koyu, .070 * koyu, .028 * koyu, 1)
    b = t.nodes.new('ShaderNodeBump')
    b.inputs['Strength'].default_value = .12
    L = t.links.new
    L(co.outputs['Object'], mp.inputs[0]); L(mp.outputs[0], nz.inputs['Vector'])
    L(nz.outputs[0], r.inputs[0]); L(r.outputs[0], p.inputs['Base Color'])
    L(nz.outputs[0], b.inputs['Height']); L(b.outputs[0], p.inputs['Normal'])
    p.inputs['Roughness'].default_value = .38
    p.inputs['Coat Weight'].default_value = .5
    p.inputs['Coat Roughness'].default_value = .15
    return m


def perde():
    """Gri kadife perde: uygulamada seçili paletle renklenir."""
    cam(720, 1560, 15.6)
    piv()
    S().render.film_transparent = False
    for o in [o for o in bpy.data.objects if o.type == 'LIGHT']:
        bpy.data.objects.remove(o)
    S().world.node_tree.nodes['Background'].inputs[1].default_value = .1
    nx, ny = 560, 260
    rng = np.random.default_rng(5)
    xs, ys = np.linspace(-4.4, 4.4, nx), np.linspace(-8.4, 8.4, ny)
    X, Y = np.meshgrid(xs, ys)
    Z = np.zeros_like(X)
    warp = X + .10 * np.sin(Y * .35 + X * .8) + .05 * np.sin(Y * .9 + X * 2.1)
    for f, a in ((4.2, .30), (7.3, .13), (11.7, .05)):
        Z += a * np.sin(warp * f + rng.random() * 6 + .25 * np.sin(Y * .22))
    Z = np.sign(Z) * np.abs(Z) ** .85
    v = np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1).tolist()
    idx = np.arange(nx * ny).reshape(ny, nx)
    f = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1).reshape(-1, 4).tolist()
    m = bpy.data.materials.new('kadife')
    m.use_nodes = True
    i = m.node_tree.nodes['Principled BSDF'].inputs
    i['Base Color'].default_value = (.36, .36, .36, 1)
    i['Roughness'].default_value = .85
    i['Sheen Weight'].default_value = .8
    I.duz('perde', m, v, f, True)
    for x, p in ((-2.6, 500), (2.6, 500), (0, 900)):  # salon spotları
        l = bpy.data.lights.new('s', 'SPOT')
        l.energy, l.spot_size, l.spot_blend, l.shadow_soft_size = p * 4, math.radians(75), 1, .25
        o = bpy.data.objects.new('s', l)
        o.location = (x * 1.3, 12.5, 6.5)
        o.rotation_euler = (Vector((x * .5, 2.5, 0)) - o.location).to_track_quat('-Z', 'Y').to_euler()
        bpy.context.collection.objects.link(o)
    render('perde')


def masa():
    """Müzayede masası: ceviz kenar, pirinç şerit, ortada yeşil çuha."""
    cam(720, 1560, 15.3)
    S().render.film_transparent = True
    S().world.node_tree.nodes['Background'].inputs[1].default_value = .25
    w = ahsap(1.0, .55, 'y')
    bpy.ops.mesh.primitive_plane_add(size=1)
    cu = bpy.context.object
    cu.scale = (8, 16, 1)
    c = bpy.data.materials.new('cuha'); c.use_nodes = True
    t = c.node_tree; p = t.nodes['Principled BSDF']
    nz = t.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value = 60; nz.inputs['Detail'].default_value = 6
    co = t.nodes.new('ShaderNodeTexCoord')
    r = t.nodes.new('ShaderNodeValToRGB')
    r.color_ramp.elements[0].color = (.006, .040, .022, 1)
    r.color_ramp.elements[1].color = (.018, .095, .052, 1)
    b = t.nodes.new('ShaderNodeBump'); b.inputs['Strength'].default_value = .35
    t.links.new(co.outputs['Generated'], nz.inputs[0]) if False else t.links.new(co.outputs['Window'], nz.inputs[0])
    t.links.new(nz.outputs[0], r.inputs[0]); t.links.new(r.outputs[0], p.inputs['Base Color'])
    t.links.new(nz.outputs[0], b.inputs['Height']); t.links.new(b.outputs[0], p.inputs['Normal'])
    p.inputs['Roughness'].default_value = .95
    cu.data.materials.append(c)
    g = I.material(I.GOLD, 0)

    def kutu(x, y, sx, sy, sz, mat, bev):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, sz / 2))
        o = bpy.context.object
        o.scale = (sx, sy, sz)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        m = o.modifiers.new('b', 'BEVEL'); m.width = bev; m.segments = 5
        o.data.materials.append(mat)
        bpy.ops.object.shade_smooth()
    for s in (-1, 1):
        kutu(s * 3.62, 0, .5, 17, .42, w, .14)
        kutu(s * 3.33, 0, .07, 14.5, .12, g, .03)
    wx = ahsap(1.0, .55, 'x')
    kutu(0, 7.6, 9, .8, .42, wx, .14)
    kutu(0, -7.6, 9, .8, .42, wx, .14)
    kutu(0, 7.14, 6.7, .07, .12, g, .03)
    kutu(0, -7.14, 6.7, .07, .12, g, .03)
    I.area((0, 3, 7), 4, 500, (1, .9, .74))
    render('masa')
    cu.hide_render = True
    render('kenar')


def takoz():
    """Tokmağın vurulduğu yuvarlak takoz, tam tepeden. Ortası boş kalır (tutar yazısı)."""
    cam(512, 512, 2.12)
    p = piv()
    w, g = ahsap(1.35, 1.1), I.material(I.GOLD, 0)
    o = I.torna([(.98, -.2), (1.04, -.12), (1.04, .06), (.98, .14), (.9, .16), (.86, .12)], w, seg=128)
    o.rotation_euler = (math.radians(90), 0, 0)
    o = I.torna([(.875, .05), (.875, .15), (.85, .18), (.815, .18), (.79, .14), (.79, .05)], g, seg=128)
    o.rotation_euler = (math.radians(90), 0, 0)
    o = I.torna([(.8, .0), (.8, .05), (.001, .05)], ahsap(.45, .9), seg=128)
    o.rotation_euler = (math.radians(90), 0, 0)
    render('takoz')


def cerceve():
    """Tablo çerçevesi (9 parça esner): yaldızlı oyma, köşe süslü. Ortası saydam."""
    cam(480, 480, 2.0)
    piv()
    g = I.material(I.GOLD, 0)
    g.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = .3
    # Profil (içten dışa genişlik, yükseklik); gönye birleşimli dört kenar.
    prof = [(.60, .0), (.60, .06), (.63, .09), (.66, .05), (.70, .05), (.76, .13), (.83, .2), (.89, .17), (.91, .1), (.94, .1), (.97, .13), (.985, .1), (.985, 0)]
    v, f = [], []
    for r, h in prof:
        v += [(-r, -r, h), (r, -r, h), (r, r, h), (-r, r, h)]
    for j in range(len(prof) - 1):
        for k in range(4):
            a, b = j * 4 + k, j * 4 + (k + 1) % 4
            f.append((a, b, b + 4, a + 4))
    o = I.duz('cer', g, v, f)
    b = o.modifiers.new('b', 'BEVEL'); b.width = .012; b.segments = 3; b.limit_method = 'ANGLE'
    d = bpy.data.materials.new('koyu'); d.use_nodes = True
    # Köşe rozetleri
    for sx in (-1, 1):
        for sy in (-1, 1):
            for k in range(6):
                a = k * math.pi / 3
                bpy.ops.mesh.primitive_uv_sphere_add(radius=.05, location=(sx * .83 + .062 * math.cos(a), sy * .83 + .062 * math.sin(a), .2))
                bpy.context.object.data.materials.append(g); bpy.ops.object.shade_smooth()
            bpy.ops.mesh.primitive_uv_sphere_add(radius=.05, location=(sx * .83, sy * .83, .235))
            bpy.context.object.data.materials.append(g); bpy.ops.object.shade_smooth()
    render('cerceve')


KARE = 14


def tokmak():
    """Vuruş: tokmak kalkar, iner, takoza çarpar, hafif seker. 14 kare."""
    cam(300, 300, 3.15)
    S().cycles.samples = 40
    p = piv()
    w, g = ahsap(1.5, 1.2, 'y'), I.material(I.GOLD, 0)
    I.torna([(.07, -.1), (.075, -.6), (.1, -1.15), (.115, -1.5), (.1, -1.62), (.05, -1.68)], w)
    I.torna([(.085, -.98), (.11, -.96), (.11, -.92), (.085, -.9)], g)
    I.torna([(.3, -.62), (.35, -.57), (.35, -.38), (.27, -.32), (.27, .32), (.35, .38), (.35, .57), (.3, .62)], w, rot=90)
    for s in (-.32, .32):
        I.torna([(.28, -.05), (.305, -.03), (.305, .03), (.28, .05)], g, at=(s, 0, 0), rot=90)
    # Kol sağ alttan gelir; baş takozun ortasına iner.
    acilar = [-20, -32, -39, -42, -40, -22, 0, 0, -7, -10, -6, 0, 0, 0]
    for k, a in enumerate(acilar):
        t = math.radians(a)
        # Elin durduğu nokta (kolun ucu) sabit: baş onun çevresinde döner.
        el = Vector((1.05, -.95, 0))
        yon = math.radians(52) + t
        bas = el + 1.55 * Vector((-math.sin(yon), math.cos(yon), 0))
        p.location = bas + Vector((.1, .25, 0))
        p.rotation_euler = (math.radians(-12), math.radians(14), yon)
        render(f'tokmak_{k:02d}')


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for a in sys.argv[1:]:
        I.scene(samples=64)
        globals()[a]()
