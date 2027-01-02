"""Vitrinin ışığı ve kaidesi (Cycles).

  python vitrin_render.py  -> assets/salon/{kure,kaide,kaide_isik}.webp

kure: malzeme küreleri (128'lik kareler): mat, maden, ardından yalnız parlama
olarak peluş, kumaş, cila, cam, maden ve arkadan vuran kenar ışığı. Uygulama
karakterin her noktasını yüzeyinin baktığı yöne göre bu kürelerden okur.
"""
import math, os
import bpy
import numpy as np
from PIL import Image

H = os.path.dirname(os.path.abspath(__file__)); O = f'{H}/out/vitrin'; A = f'{H}/../../assets/salon'
os.makedirs(O, exist_ok=True)


def sahne(w, h, n=48):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'; s.cycles.samples = n; s.cycles.use_denoising = True
    s.render.resolution_x, s.render.resolution_y = w, h
    s.render.film_transparent = True
    s.view_settings.view_transform = 'Standard'
    s.world = bpy.data.worlds.new('w'); s.world.use_nodes = True
    c = bpy.data.objects.new('c', bpy.data.cameras.new('c')); bpy.context.collection.objects.link(c)
    c.data.type = 'ORTHO'; s.camera = c
    return s, c


def dunya(v):
    bpy.context.scene.world.node_tree.nodes['Background'].inputs[0].default_value = (*v, 1)


def isik(yer, hedef, boy, guc, renk=(1, 1, 1), boy2=None):
    from mathutils import Vector
    l = bpy.data.lights.new('l', 'AREA'); l.energy, l.color, l.size = guc, renk, boy
    if boy2: l.shape, l.size_y = 'RECTANGLE', boy2
    o = bpy.data.objects.new('l', l); bpy.context.collection.objects.link(o)
    o.location = yer
    o.rotation_euler = (Vector(hedef) - Vector(yer)).to_track_quat('-Z', 'Y').to_euler()
    return o


def mat(c, rough=.5, metal=0., coat=0., spec=.5, sheen=0., em=None):
    m = bpy.data.materials.new('m'); m.use_nodes = True
    i = m.node_tree.nodes['Principled BSDF'].inputs
    i['Base Color'].default_value = (*c, 1)
    for k, v in (('Roughness', rough), ('Metallic', metal), ('Coat Weight', coat), ('Specular IOR Level', spec), ('Sheen Weight', sheen), ('Coat Roughness', .06)):
        i[k].default_value = v
    if em:
        i['Emission Color'].default_value = (*em, 1); i['Emission Strength'].default_value = 1.
    return m


def cek(ad):
    bpy.context.scene.render.filepath = f'{O}/{ad}.png'
    bpy.ops.render.render(write_still=True)
    return np.asarray(Image.open(f'{O}/{ad}.png').convert('RGBA')).astype(float)


def doldur(a):
    """Kürenin dışını kenar rengiyle doldurur: kenar noktaları boşluğa taşmaz."""
    n = a.shape[0]
    y, x = np.mgrid[:n, :n]
    dx, dy = (x + .5) / n * 2 - 1, (y + .5) / n * 2 - 1
    r = np.maximum(1e-6, np.hypot(dx, dy))
    k = np.minimum(1, .965 / r)
    xi = np.clip(((dx * k + 1) / 2 * n).astype(int), 0, n - 1); yi = np.clip(((dy * k + 1) / 2 * n).astype(int), 0, n - 1)
    return a[yi, xi]


def kureler():
    s, c = sahne(256, 256, 96)
    c.location = (0, -5, 0); c.rotation_euler = (math.pi / 2, 0, 0); c.data.ortho_scale = 2
    bpy.ops.mesh.primitive_uv_sphere_add(segments=96, ring_count=64); k = bpy.context.object; bpy.ops.object.shade_smooth()
    def koy(m): k.data.materials.clear(); k.data.materials.append(m)
    ana = [isik((-3, -4, 4.5), (0, 0, 0), 2.6, 520), isik((4, -4, .5), (0, 0, 0), 3, 90), isik((0, -2, -4), (0, 0, 0), 4, 60)]
    ark = [isik((3.2, 2.6, 2.2), (0, 0, 0), 2, 700), isik((-3.4, 2.8, .4), (0, 0, 0), 1.6, 260)]
    def ac(g, v):
        for o in g: o.hide_render = not v
    ac(ark, False)
    T = []
    dunya((.17, .17, .18)); koy(mat((.5, .5, .5), .9, spec=0)); d = doldur(cek('mat'))[..., :3].mean(-1)
    d = 250 * np.clip(d / np.percentile(d, 99.5), 0, 1) ** .9
    T.append(np.dstack([d, d, d, np.full_like(d, 255)]))
    # Maden: karanlık stüdyoda uzun ışık kutuları
    dunya((.16, .15, .15))
    ek = [isik((-3.2, -2, 1.5), (0, 0, 0), 1., 260, boy2=5), isik((3.4, -1.5, 1), (0, 0, 0), .7, 150, boy2=5), isik((0, -2.5, -3.6), (0, 0, 0), 5, 120, boy2=1)]
    koy(mat((.6, .6, .6), .34, 1)); d = doldur(cek('maden'))[..., :3].mean(-1)
    d = 84 + np.clip(d / np.percentile(d, 98), 0, 1) ** .8 * 171
    T.append(np.dstack([d, d, d, np.full_like(d, 255)]))
    def parla(ad, m, g, taban=6):
        koy(m); d = doldur(cek(ad))[..., :3].mean(-1)
        d = np.clip((d - taban) * g, 0, 255)
        T.append(np.dstack([np.full(d.shape + (3,), 255.), d]))
    ac(ek, False); ana[2].hide_render = True; dunya((.05, .05, .05))
    parla('pelus', mat((0, 0, 0), .75, spec=.35, sheen=.35), .75, 12)
    parla('kumas', mat((0, 0, 0), .7, spec=.3), .7, 12)
    ana[1].hide_render = True
    parla('cila', mat((0, 0, 0), .24, spec=.6, coat=.6), .95)
    ac(ek[:2], True)
    parla('cam', mat((0, 0, 0), .08, spec=.8, coat=1), 1.)
    parla('maden_p', mat((1, 1, 1), .14, 1), .62, 105)
    ac(ek, False); ac(ana, False); ac(ark, True); dunya((0, 0, 0))
    parla('kenar', mat((.6, .6, .6), .55, spec=.5), 1.0, 0)
    im = Image.new('RGBA', (128 * 8, 128))
    for i, t in enumerate(T):
        im.paste(Image.fromarray(np.clip(t, 0, 255).astype('uint8')).resize((128, 128), Image.LANCZOS), (128 * i, 0))
    im.save(f'{A}/kure.webp', quality=92, alpha_quality=95, method=6, exact=True)


def kaide():
    """Ceviz ve pirinç kaide. Tabla merkezi görüntünün (512, 150) noktasında, yarıçapı 420 piksel."""
    W_, H_ = 1024, 460
    s, c = sahne(W_, H_, 96)
    egim = math.asin(.24)
    olcek = 1024 / 420  # birim = tabla yarıçapı
    c.data.ortho_scale = olcek
    merk = (H_ / 2 - 150) / 420  # tabla merkezi ortanın bu kadar üstünde
    c.rotation_euler = (math.pi / 2 - egim, 0, 0)
    ileri = np.array([0, math.cos(egim), -math.sin(egim)]); yuk = np.array([0, math.sin(egim), math.cos(egim)])
    c.location = tuple(-ileri * 6 - yuk * merk)
    dunya((.2, .18, .17))
    isik((-2.5, -4, 4), (0, 0, 0), 2, 420, (1, .93, .82)); isik((3.5, -3, 1.2), (0, 0, -.2), 1.4, 130, (1, .86, .7), 3); isik((0, .5, 5), (0, 0, 0), 1.5, 260); isik((-4, -1.5, .3), (0, 0, -.2), .6, 90, boy2=3)
    ceviz = mat((.13, .05, .022), .28, coat=.8)
    nt = ceviz.node_tree; p = nt.nodes['Principled BSDF']
    tx = nt.nodes.new('ShaderNodeTexNoise'); mp = nt.nodes.new('ShaderNodeMapping'); tc = nt.nodes.new('ShaderNodeTexCoord'); cr = nt.nodes.new('ShaderNodeValToRGB')
    mp.inputs['Scale'].default_value = (1.2, 1.2, 16); tx.inputs['Scale'].default_value = 2.6; tx.inputs['Detail'].default_value = 7
    cr.color_ramp.elements[0].color = (.055, .018, .008, 1); cr.color_ramp.elements[1].color = (.25, .1, .042, 1); cr.color_ramp.elements[0].position, cr.color_ramp.elements[1].position = .35, .68
    nt.links.new(tc.outputs['Object'], mp.inputs['Vector']); nt.links.new(mp.outputs['Vector'], tx.inputs['Vector']); nt.links.new(tx.outputs['Fac'], cr.inputs['Fac']); nt.links.new(cr.outputs['Color'], p.inputs['Base Color'])
    pirinc = mat((1, .66, .22), .2, 1)
    kadife = mat((.045, .006, .012), .9, spec=.1)
    em = mat((0, 0, 0), em=(1, 1, 1))
    def torna(pr, m):
        import bmesh
        n = 160; me = bpy.data.meshes.new('t')
        v = [(r * math.cos(a), r * math.sin(a), z) for r, z in pr for a in np.arange(n) * 2 * math.pi / n]
        f = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(pr) - 1) for i in range(n)]
        me.from_pydata(v, [], f); me.materials.append(m); me.shade_smooth()
        o = bpy.data.objects.new('t', me); bpy.context.collection.objects.link(o)
        md = o.modifiers.new('e', 'EDGE_SPLIT'); md.split_angle = math.radians(35)
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        return o
    torna([(0, 0), (.86, 0)], kadife)
    torna([(.855, .0), (.86, .012), (.9, .012), (.905, 0)], pirinc)
    torna([(.9, -.002), (.95, -.002)], ceviz)
    torna([(.945, -.01), (.95, .01), (.985, .01), (1, -.01), (1, -.05), (.985, -.06)], pirinc)
    torna([(.985, -.06), (.975, -.14)], ceviz)
    sr = torna([(.96, -.145), (.96, -.185)], em)
    torna([(.985, -.14), (.96, -.145)], pirinc); torna([(.96, -.185), (1.03, -.19), (1.045, -.2), (1.045, -.22), (1.03, -.23)], pirinc)
    torna([(1.03, -.23), (1.07, -.25), (1.09, -.29), (1.09, -.37), (1.1, -.39)], ceviz)
    torna([(1.1, -.39), (1.14, -.395), (1.15, -.41), (1.15, -.44), (1.13, -.455), (0, -.455)], pirinc)
    for k in range(36):
        a = k * math.pi / 18
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=.018, location=(1.09 * math.cos(a), 1.09 * math.sin(a), -.33)); bpy.context.object.data.materials.append(pirinc); bpy.ops.object.shade_smooth()
    nodes = em.node_tree.nodes['Principled BSDF'].inputs
    nodes['Emission Strength'].default_value = 0
    Image.fromarray(cek('kaide').astype('uint8')).save(f'{A}/kaide.webp', quality=90, method=6)
    for o in bpy.data.objects:
        if o.type == 'LIGHT': o.hide_render = True
    dunya((0, 0, 0)); nodes['Emission Strength'].default_value = 5
    d = cek('kaide_isik'); v = np.clip(d[..., :3].max(-1) * 1.5, 0, 255) * d[..., 3] / 255
    Image.fromarray(np.dstack([np.full(v.shape + (3,), 255.), v]).astype('uint8')).save(f'{A}/kaide_isik.webp', quality=85, alpha_quality=90, method=6, exact=True)


import sys
for f in (kureler, kaide):
    if len(sys.argv) < 2 or f.__name__ in sys.argv[1:]: f()
