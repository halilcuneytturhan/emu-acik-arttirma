"""Tarif kategorilerini (tool/recipes_src.py) tool/catalog_src/12_tarif.txt ve lib/game/recipe_data.dart olarak üretir.
Çalıştır: python3 tool/build_recipes.py && python3 tool/build_catalog.py"""
import sys
sys.path.insert(0, 'tool')
from build_catalog import slug
from recipes_src import CATS
txt = ['# Tarif kategorileri: her oyuncu her yuvadan bir malzeme toplar (python3 tool/build_recipes.py).']
dart = ["// Otomatik üretildi: tarif kategorilerinin yuvaları, malzeme renkleri ve uyumları.",
        "// Kaynak: tool/recipes_src.py -> python3 tool/build_recipes.py (ardından tool/build_catalog.py).", "",
        "part of 'recipes.dart';", "", "const Map<String, RecipeSpec> recipeSpecs = {"]
for c in CATS:
    slots = [s for s,_ in c['slots']]
    txt.append('')
    txt.append(f"@{c['id']}|{c['title']}|Yemekler|table|{c['goal']}|harmony|Değerlendirme: Şef jürisi tadımı. Her oyuncu her yuvadan ({', '.join(s.lower() for s in slots)}) bir malzeme toplar; malzemelerin birbirine uyumu puanı belirler.")
    txt += ['!taste|Lezzet|0.35|Malzemelerin tadı.', '!fill|Doyuruculuk|0.15|Ne kadar doyurduğu.',
            '!value|Fiyat/performans|0.15|Maliyetine göre değeri.',
            '!*harmony|Tarif uyumu|0.35|Her yuva dolu mu, malzemeler birbirine yakışıyor mu.']
    ids = {}
    for (n,d,h,s,sc,col) in c['items']:
        assert s in slots, (n, s)
        txt.append(f"{n}|{d}|{h}|{s}|{','.join(map(str,sc))}")
        ids[n] = f"{c['id']}.{slug(n)}"
    for s in slots:
        assert sum(1 for it in c['items'] if it[3]==s) == 5, (c['id'], s)
    dart.append(f"  '{c['id']}': RecipeSpec(")
    dart.append(f"    style: RecipeStyle.{c['style']},")
    dart.append("    slots: [" + ", ".join(f"RecipeSlot('{s}', IngredientKind.{k})" for s,k in c['slots']) + "],")
    dart.append("    colors: {")
    for (n,_,_,_,_,col) in c['items']:
        dart.append(f"      '{ids[n]}': 0xFF{col},")
    dart.append("    },")
    dart.append("    pairs: [")
    for a,b,v in c['pairs']:
        dart.append(f"      ('{ids[a]}', '{ids[b]}', {v}),")
    dart.append("    ],")
    dart.append("  ),")
dart.append("};")
open('tool/catalog_src/12_tarif.txt','w').write('\n'.join(txt)+'\n')
open('lib/game/recipe_data.dart','w').write('\n'.join(dart)+'\n')
print('ok')
