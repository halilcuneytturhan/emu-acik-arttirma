"""Yaldızlı harfler (geri sayım, başlık): her harf ayrı kare, ilerleme payı JSON'a."""
import json, math, os
import bpy
import ikon_render as I
HARF = '0123456789ABCÇDEFGĞHIİJKLMNOÖPRSŞTUÜVYZ!'
OUT = f'{I.HERE}/out/harf'
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    I.scene(samples=32)
    s = bpy.context.scene
    s.render.resolution_x, s.render.resolution_y = 160, 192
    s.camera.data.ortho_scale = 1.5
    f = bpy.data.fonts.load(f'{I.HERE}/../../assets/fonts/Baloo2-800.ttf')
    g, k = I.material(I.GOLD, 0), I.material(I.WOOD, 0)
    i = g.node_tree.nodes['Principled BSDF'].inputs
    i['Metallic'].default_value, i['Roughness'].default_value = .55, .3
    i['Base Color'].default_value = (1, .74, .22, 1)
    i['Emission Color'].default_value, i['Emission Strength'].default_value = (1, .62, .12, 1), .18
    gen = {}
    for i, h in enumerate(HARF):
        obs = []
        for mat, off, ex, z in ((k, .045, .1, -.06), (g, 0, .1, .06)):
            c = bpy.data.curves.new('h', 'FONT')
            c.body, c.font, c.size, c.extrude, c.offset = h, f, 1.15, ex, off
            c.bevel_depth, c.bevel_resolution = .025, 3
            c.align_x = 'CENTER'
            c.materials.append(mat)
            o = bpy.data.objects.new('h', c)
            o.location = (0, -.4, z)
            o.rotation_euler = (math.radians(-10), math.radians(8), 0)
            bpy.context.collection.objects.link(o)
            obs.append(o)
        bpy.context.view_layer.update()
        gen[h] = round(obs[1].dimensions.x / 1.5 * 192, 1)
        s.render.filepath = f'{OUT}/{i:02d}.png'
        bpy.ops.render.render(write_still=True)
        for o in obs:
            bpy.data.objects.remove(o)
    json.dump(gen, open(f'{OUT}/gen.json', 'w'), ensure_ascii=False)
