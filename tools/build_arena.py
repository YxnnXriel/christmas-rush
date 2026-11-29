#!/usr/bin/env python3
"""Construit une arène depuis assets/maps/<nom>/cells.txt + layout.json :
terrain.png (tuiles PixelLab posées selon leurs coins Wang), échelles, portail, manifest.json.
Usage : tools/build_arena.py <dossier_map> <tileset.png> <metadata.json>"""
import json, sys, os
from PIL import Image
D, TS, META = sys.argv[1], sys.argv[2], sys.argv[3]
T = 32
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
m = json.load(open(META))
ts = Image.open(TS).convert('RGBA')
look = {}
for t in m['tileset_data']['tiles']:
    c = t['corners']; b = t['bounding_box']
    look[tuple(c[k] == 'lower' for k in ('NW', 'NE', 'SW', 'SE'))] = ts.crop((b['x'], b['y'], b['x'] + b['width'], b['y'] + b['height']))
cells = {}; W = H = 0
for line in open(f'{D}/cells.txt'):
    r, row = line.split(); r = int(r); H = max(H, r + 1); W = max(W, len(row))
    for c, ch in enumerate(row):
        if ch in 'TLJ': cells[(c, r)] = 1
img = Image.new('RGBA', (W * T, H * T + T))
f = lambda c, r: (c, r) in cells
for j in range(-1, H):
    for i in range(-1, W):
        key = (f(i, j), f(i + 1, j), f(i, j + 1), f(i + 1, j + 1))
        if not any(key): continue
        x, y = i * T + T // 2, j * T + T // 2
        img.alpha_composite(look[key].crop((max(0, -x), max(0, -y), T, T)), (max(0, x), max(0, y)))
img.save(f'{D}/terrain.png')
lay = json.load(open(f'{D}/layout.json'))
piece = Image.open(f'{ROOT}/assets/levels/grinch_village/objects/wooden_ladder.png').convert('RGBA')
objs = []
for i, (col, top, bot) in enumerate(lay['ladders']):
    y0 = top * T - 16; h = bot * T - y0
    lad = Image.new('RGBA', (32, h)); y = 0
    while y < h:
        lad.alpha_composite(piece.crop((0, 0, 32, min(96, h - y))), (0, y)); y += 96
    fn = f'ladder_{i}.png'; lad.save(f'{D}/objects/{fn}')
    objs.append({"name": f"Wooden Ladder {i+1}", "filename": fn, "layer": 0, "flip_h": False,
                 "boundingBox": {"x": col * T, "y": y0, "width": 32, "height": h},
                 "groundBounds": {"x": col * T, "y": bot * T - 8, "width": 32, "height": 8}})
portal = Image.open(f'{ROOT}/assets/maps/north_pole_arena/objects/golden_portal.png')
portal.save(f'{D}/objects/golden_portal.png')
objs.append({"name": "Golden Portal", "filename": "golden_portal.png", "layer": 0, "flip_h": False,
             "boundingBox": {"x": 0, "y": 0, "width": 96, "height": 96}, "groundBounds": {"x": 0, "y": 88, "width": 96, "height": 8}})
json.dump({"objects": objs}, open(f'{D}/objects/manifest.json', 'w'), indent=1)
# aperçu : fond x3 centré + terrain + échelles
bg = Image.open(f'{D}/background.png').convert('RGBA')
bg = bg.resize((bg.width * 3, bg.height * 3), Image.NEAREST)
pw, ph = W * T, H * T
prev = Image.new('RGBA', (pw, ph), (7, 11, 28, 255))
prev.alpha_composite(bg.crop(((bg.width - pw) // 2, (bg.height - ph) // 2, (bg.width - pw) // 2 + pw, (bg.height - ph) // 2 + ph)))
dark = Image.new('RGBA', img.size); dark.paste(img)
prev.alpha_composite(img.crop((0, 0, pw, ph)))
for o in objs[:-1]:
    b = o['boundingBox']; prev.alpha_composite(Image.open(f"{D}/objects/{o['filename']}").convert('RGBA'), (b['x'], b['y']))
prev.save(f'{D}/preview.png')
print('ok', D, W, H)
