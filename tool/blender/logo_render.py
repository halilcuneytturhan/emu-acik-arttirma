"""Emu Açık Artırma logosu: altın boru harfler, kemer (emu kuşu), tokmak ve yazı.

  python logo_render.py            (taslak: hizli)

Biçim onaylı logonunkidir; "Açık Artırma" yazısı uygulama simgesindeki
(tool/branding/app_icon.png) harflerden kabartılır. Çıktı: assets/branding.
"""
import math, os, sys
import bpy
import numpy as np
from mathutils import Vector
from PIL import Image
from scipy.ndimage import gaussian_filter, zoom
from skimage.measure import marching_cubes

HERE = os.path.dirname(os.path.abspath(__file__))
OUT, TMP = f'{HERE}/../../assets/branding', f'{HERE}/out/logo'
W, H = 406, 395
HIZLI = 'hizli' in sys.argv
PX = 406 if HIZLI else 900


def p3(x, y, z=0):
    return ((x - W / 2) / 100, (H / 2 - y) / 100, z / 100)


def mat(ad, renk, metal=0., puru=.3, coat=0., isik=0.):
    m = bpy.data.materials.new(ad)
    m.use_nodes = True
    i = m.node_tree.nodes['Principled BSDF'].inputs
    i['Base Color'].default_value = (*renk, 1)
    i['Metallic'].default_value, i['Roughness'].default_value = metal, puru
    i['Coat Weight'].default_value = coat
    i['Emission Color'].default_value, i['Emission Strength'].default_value = (*renk, 1), isik
    return m


def ekle(ad, veri, m, kat):
    o = bpy.data.objects.new(ad, veri)
    veri.materials.append(m)
    bpy.context.collection.objects.link(o)
    o['kat'] = kat
    return o


def boru(nokta, r, m, kat, z=0):
    """Uçları yuvarlak boru; nokta listesi ya doğru ya da sık örneklenmiş eğri."""
    c = bpy.data.curves.new('b', 'CURVE')
    c.dimensions, c.bevel_depth, c.bevel_resolution = '3D', r / 100, 10
    s = c.splines.new('POLY')
    s.points.add(len(nokta) - 1)
    for q, (x, y) in zip(s.points, nokta):
        q.co = (*p3(x, y, z), 1)
    ekle('b', c, m, kat)
    for x, y in (nokta[0], nokta[-1]):
        kure(x, y, z, r, m, kat)


def kure(x, y, z, r, m, kat, olcek=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r / 100, segments=48, ring_count=24, location=p3(x, y, z))
    o = bpy.context.object
    o.scale = olcek
    bpy.ops.object.shade_smooth()
    o.data.materials.append(m)
    o['kat'] = kat
    return o


def yay(*parca):
    """('L', x, y) doğru, ('C', x1, y1, x2, y2, x, y) bezier; ilk öğe başlangıç."""
    l = [parca[0]]
    for q in parca[1:]:
        a = l[-1]
        if q[0] == 'L':
            l.append(q[1:])
        else:
            b, c, d = q[1:3], q[3:5], q[5:7]
            for t in np.linspace(0, 1, 29)[1:]:
                s = 1 - t
                l.append(tuple(s ** 3 * a[i] + 3 * s * s * t * b[i] + 3 * s * t * t * c[i] + t ** 3 * d[i] for i in (0, 1)))
    return l


def silindir(a, b, r, m, kat, z=0):
    v = Vector(p3(*b, z)) - Vector(p3(*a, z))
    bpy.ops.mesh.primitive_cylinder_add(radius=r / 100, depth=v.length, vertices=64, location=(Vector(p3(*a, z)) + Vector(p3(*b, z))) / 2)
    o = bpy.context.object
    o.rotation_euler = v.to_track_quat('Z', 'Y').to_euler()
    b = o.modifiers.new('p', 'BEVEL')
    b.width, b.segments = .012, 3
    o.data.materials.append(m)
    o['kat'] = kat
    bpy.ops.object.shade_smooth_by_angle(angle=.6)


def yazi(m, kat):
    """Simgedeki yazıyı maskeleyip kabartır."""
    im = np.asarray(Image.open(f'{HERE}/../branding/app_icon.png').convert('RGB')).astype(float)
    k = im.shape[0] / 700
    a = im[int(585 * k):int(652 * k), int(246 * k):int(630 * k)]
    d = np.clip((a[..., 0] - 70) / 90, 0, 1)
    sat, sut = np.where(d.max(1) > .5)[0], np.where(d.max(0) > .5)[0]
    d = np.pad(d[sat[0]:sat[-1] + 1, sut[0]:sut[-1] + 1], 4)
    d = gaussian_filter(zoom(d, 3, order=3), 1.5)
    h, w = d.shape
    en = 400 / 100
    st = en / (w - 24)
    nz = 22
    z = np.linspace(-1, 1, nz)
    # Kenarı pahlı kabartma: derinlik arttıkça eşik yükselir.
    hac = d[..., None] - (.3 + .2 * np.clip((np.abs(z) - .55) / .45, 0, 1) ** 2 + 2 * (np.abs(z) > .95))
    v, f, *_ = marching_cubes(hac.astype(np.float32), 0)
    co = np.stack([(v[:, 1] - w / 2) * st, (h / 2 - v[:, 0]) * st, (v[:, 2] / (nz - 1) * 2 - 1) * .09], 1)
    co[:, 1] += p3(0, 364)[1]
    me = bpy.data.meshes.new('yazi')
    me.from_pydata(co.tolist(), [], f.tolist())
    me.update()
    a, b, c = co[f[:, 0]], co[f[:, 1]], co[f[:, 2]]
    if np.einsum('ij,ij->', a, np.cross(b, c)) < 0:
        me.flip_normals()
    me.shade_smooth()
    ekle('yazi', me, m, kat)


def isik(ad, yer, boy, guc, renk):
    l = bpy.data.lights.new(ad, 'AREA')
    l.size, l.energy, l.color = boy, guc, renk
    o = bpy.data.objects.new(ad, l)
    o.location = yer
    o.rotation_euler = (-Vector(yer)).to_track_quat('-Z', 'Y').to_euler()
    bpy.context.collection.objects.link(o)


def main():
    os.makedirs(TMP, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.samples = 24 if HIZLI else 96
    s.cycles.use_denoising = True
    s.render.film_transparent = True
    s.render.resolution_x, s.render.resolution_y = PX, round(PX * H / W)
    s.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w')
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (.5, .36, .22, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = .55
    isik('ana', (-3, 4, 5), 3, 330, (1, .95, .85))
    isik('serit', (0, 5, 1.5), 1.2, 160, (1, 1, 1))
    isik('on', (1, 1, 9), 6, 260, (1, .93, .8))
    isik('kenar', (4, -2, 3), 2, 90, (1, .6, .35))
    cam = bpy.data.objects.new('k', bpy.data.cameras.new('k'))
    bpy.context.collection.objects.link(cam)
    cam.location = (0, 0, 10)
    cam.data.type, cam.data.ortho_scale = 'ORTHO', 4.06
    s.camera = cam

    altin = mat('altin', (1, .56, .08), .55, .2, .6, .1)
    krem = mat('krem', (1, .76, .36), .4, .22, .7, .1)
    koyu = mat('koyu', (.012, .008, .01), 0, .08, 1)
    beyaz = mat('beyaz', (1, 1, 1), 0, .3, 0, 1)
    gaga = mat('gaga', (.95, .25, .02), 0, .3, .8)
    ceviz = mat('ceviz', (.24, .07, .02), 0, .28, 1)
    isilti = mat('isilti', (1, .8, .35), .3, .25, 0, .7)

    for x, y in ((106, 187), (96, 240), (106, 297)):
        boru([(20, y), (x - 5, y)], 15, krem, 'emu')
    boru([(138, 190), (138, 300)], 16, krem, 'emu')
    boru([(139, 189), (200, 266)], 15.5, krem, 'emu', 1)
    boru([(200, 266), (262, 189)], 15.5, krem, 'emu', 1)
    boru([(262, 243), (262, 300)], 16, krem, 'emu')
    boru(yay((314, 190), ('L', 314, 262), ('C', 314, 284, 322, 294, 333, 299)), 16, krem, 'emu')
    boru(yay((386, 226), ('L', 386, 262), ('C', 386, 284, 378, 294, 368, 299)), 16, krem, 'emu')

    boru(yay((139, 138), ('L', 139, 90), ('C', 139, 46, 170, 22, 212, 22), ('C', 254, 22, 280, 50, 281, 88), ('L', 281, 116),
             ('C', 282, 124, 288, 125, 300, 124), ('L', 322, 122), ('C', 356, 122, 380, 146, 383, 178)), 19, altin, 'arc')
    g = kure(137, 44, 8, 13, gaga, 'arc', (1.5, .62, .7))
    g.rotation_euler = (0, 0, math.radians(8))
    kure(172, 31, 15, 10, koyu, 'arc', (1, 1.1, .7))
    kure(168.5, 27, 23, 3, beyaz, 'arc')
    # Tokmak
    u = Vector((.72, .69))
    d = lambda k, n=0: (345 + u.x * k - u.y * n, 32 + u.y * k + u.x * n)
    e = lambda n, k=0: (345 + u.y * n + u.x * k, 32 - u.x * n + u.y * k)
    silindir(d(6), d(56), 4.6, ceviz, 'arc', 4)
    silindir(d(50), d(57), 5.8, altin, 'arc', 4)
    silindir(e(-21), e(21), 13.5, ceviz, 'arc', 8)
    for n in (-20, 14):
        silindir(e(n), e(n + 6), 15, altin, 'arc', 8)
    for x, y, r in ((312, 42, 11), (382, 15, 8), (394, 94, 8)):
        n = 8
        v = [p3(x + math.sin(i * math.pi / n * 2) * (r if i % 2 == 0 else r * .28), y - math.cos(i * math.pi / n * 2) * (r if i % 2 == 0 else r * .28), 0) for i in range(n)]
        v += [p3(x, y, 4), p3(x, y, -4)]
        me = bpy.data.meshes.new('i')
        me.from_pydata(v, [], [(i, (i + 1) % n, n) for i in range(n)] + [((i + 1) % n, i, n + 1) for i in range(n)])
        ekle('i', me, isilti, 'arc')
    yazi(altin, 'word')

    for kat in ('emu', 'arc', 'word'):
        for o in bpy.data.objects:
            if 'kat' in o:
                o.hide_render = o['kat'] != kat
        s.render.filepath = f'{TMP}/{kat}.png'
        bpy.ops.render.render(write_still=True)
    paketle()


def golge(im, r, guc, dy):
    """Koyu kontur ve yumuşak gölge: her zeminde okunur."""
    a = np.asarray(im.split()[3]).astype(float) / 255
    b = np.clip(gaussian_filter(a, r * .45) * 2.6, 0, 1) * .9
    g = np.roll(gaussian_filter(a, r * 2.2), int(dy), 0) * guc
    k = np.maximum(b, g)
    alt = Image.fromarray(np.dstack([np.full_like(k, v) for v in (30, 12, 6)] + [k * 255]).clip(0, 255).astype(np.uint8), 'RGBA')
    alt.alpha_composite(im)
    return alt


def paketle():
    k = PX / W
    l = {}
    for kat in ('emu', 'arc', 'word'):
        l[kat] = golge(Image.open(f'{TMP}/{kat}.png').convert('RGBA'), 3 * k, .55, 3 * k)
        if not HIZLI:
            l[kat].resize((812, 790), Image.LANCZOS).save(f'{OUT}/logo_layer_{kat}.webp', quality=88, method=6)
    tum = Image.new('RGBA', l['emu'].size)
    for kat in ('arc', 'emu', 'word'):
        tum.alpha_composite(l[kat])
    n = 1024
    yy, xx = np.mgrid[0:n, 0:n] / n - .5
    q = np.clip(1 - np.hypot(xx, yy + .08) * 1.5, 0, 1)[..., None] ** 1.3
    z = (np.array([12, 9, 12]) + q * np.array([92, 20, 30])).astype(np.uint8)
    rozet = Image.fromarray(z, 'RGB').convert('RGBA')
    t = tum.resize((760, round(760 * H / W)), Image.LANCZOS)
    rozet.alpha_composite(t, ((n - t.width) // 2, (n - t.height) // 2))
    rozet.save(f'{TMP}/rozet.png')
    if not HIZLI:
        rozet.convert('RGB').resize((512, 512), Image.LANCZOS).save(f'{OUT}/logo_512.webp', quality=88, method=6)
        w = l['word']
        w = w.crop((0, round(330 * k), w.width, w.height))
        w.resize((640, round(640 * w.height / w.width)), Image.LANCZOS).save(f'{OUT}/logo_word.webp', quality=90, method=6)


if __name__ == '__main__':
    main()
