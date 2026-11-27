#!/usr/bin/env python3
"""Rebuild six food worlds from preserved AI sheets using the asset skills.

Requires Pillow, numpy, scipy. Runtime PNGs are losslessly optimized; sources
are outside Flutter's asset bundle. No network or generation needed to rebuild.
"""
import argparse
import importlib.util
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SKILL = ROOT / '.agents/skills/tile-object-extractor/scripts'
NAMES = ['cooker', 'crate_raw', 'crate_side', 'crate_green', 'sauce',
         'extra', 'raw', 'cooked', 'dish_a', 'dish_b', 'dish_c',
         'table', 'chair', 'sign', 'lamp', 'plant']
WORLDS = [
    dict(theme='pancake', world='Pancake Shop', name='Maple Morning',
         colors=['#dbb989', '#efd5a8', '#438b86'],
         foods=['pancake_batter', 'strawberries', 'blueberries', 'maple_syrup', 'butter', 'pancakes'],
         recipes=[('Strawberry Stack', [5, 1]), ('Blueberry Stack', [5, 2]), ('Maple Butter Stack', [5, 3, 4])]),
    dict(theme='singapore', world='Singapore Shops', name='Kopitiam Corner',
         colors=['#b7d2bc', '#eee0ba', '#237d75'],
         foods=['chicken_raw', 'fragrant_rice', 'cucumber', 'kaya_toast', 'kopi', 'chicken_poached'],
         recipes=[('Hainanese Chicken Rice', [5, 1, 2]), ('Kaya Toast', [3]), ('Kopi Breakfast', [3, 4])]),
    dict(theme='chinese', world='Chinese Shops', name='Lantern Lane',
         colors=['#c7aa82', '#debf96', '#a83433'],
         foods=['dumplings_raw', 'noodles', 'bok_choy', 'soy_sauce', 'chili_oil', 'dumplings_steamed'],
         recipes=[('Garden Dumplings', [5, 2]), ('Chili Dumplings', [5, 4]), ('Dumpling Noodles', [5, 1, 2])]),
    dict(theme='hotpot', world='Hotpot', name='Bubbling Courtyard',
         colors=['#846653', '#ac8b68', '#932f3e'],
         foods=['beef_raw', 'mushrooms', 'napa_cabbage', 'tofu', 'chili_dip', 'beef_cooked'],
         recipes=[('Mushroom Beef Pot', [5, 1]), ('Tofu Beef Pot', [5, 3]), ('Spicy Garden Pot', [5, 2, 4])]),
    dict(theme='burger', world='Crown Grill', name='Flame-Grilled Rush',
         colors=['#e7c79b', '#ae5a37', '#da6228'],
         foods=['crown_patty_raw', 'sesame_bun', 'cheddar', 'pickles', 'fries', 'crown_patty_grilled'],
         recipes=[('Flame Classic', [5, 1]), ('Crown Cheeseburger', [5, 1, 2]), ('Pickle Crown', [5, 1, 2, 3])]),
    dict(theme='hawker', world='Hawker Center', name='Satay Street',
         colors=['#b5c5be', '#d9dfcb', '#218e96'],
         foods=['satay_raw', 'hawker_rice', 'hawker_cucumber', 'peanut_sauce', 'sambal', 'satay_grilled'],
         recipes=[('Satay Rice', [5, 1]), ('Peanut Satay', [5, 2, 3]), ('Sambal Satay', [5, 1, 4])]),
]


def write_json(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, indent=2) + '\n')


def run(script, *args):
    subprocess.run([sys.executable, str(SKILL / script), *map(str, args)], check=True)


def tile(color, edge):
    im = Image.new('RGBA', (32, 32), color)
    d = ImageDraw.Draw(im)
    d.line([(0, 0), (31, 0)], fill=edge)
    d.line([(0, 0), (0, 31)], fill=edge)
    return im


def optimize(im, path):
    # Palette PNG retains binary transparency and limits GPU source-file size.
    im.quantize(colors=64, method=Image.Quantize.FASTOCTREE,
                dither=Image.Dither.NONE).save(path, optimize=True, compress_level=9)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--compressor', type=Path,
                        default=Path.home() / '.agents/skills/pixel-file-compressor/scripts/compress_image.py')
    args = parser.parse_args()
    spec = importlib.util.spec_from_file_location('extract', SKILL / 'extract_objects.py')
    extractor = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(extractor)
    index_path = ROOT / 'assets/content/content_index.json'
    index = json.loads(index_path.read_text())
    tile_defs, items, recipes, reports = [], [], [], []
    original = Image.open(ROOT / 'assets/images/tiles/cafe_dishes_tiles.png').convert('RGBA')
    original_index = json.loads((ROOT / 'assets/images/tiles/cafe_dishes_tiles.json').read_text())['tiles']
    for wi, world in enumerate(WORLDS, 2):
        theme = world['theme']
        source = ROOT / f'assets/world_sources/{theme}.png'
        src = Image.open(source).convert('RGBA')
        alpha_mode = extractor.has_alpha_background(np.array(src))
        prefix = lambda name: f'{theme}_{name}'
        definitions = []
        with tempfile.TemporaryDirectory(prefix=f'{theme}_') as tmp:
            tmp = Path(tmp)
            cells = tmp / 'cells'
            cells.mkdir()
            # All six inspected sheets follow the same four-by-four layout.
            extracted = {}
            for i, name in enumerate(NAMES):
                x, y = i % 4, i // 4
                rect = (x * src.width // 4, y * src.height // 4,
                        (x+1) * src.width // 4, (y+1) * src.height // 4)
                im, note = extractor.extract(src, (name, *rect, 1, 1),
                                             (255, 0, 255), 65, 32, 2, alpha_mode=alpha_mode)
                if im is None:
                    raise ValueError(f'{theme}/{name}: {note}')
                extracted[name] = im
            # Kaya is represented by its toast dish rather than a jam jar:
            # this dispenser serves prepared toast, it does not cook chicken.
            if theme == 'singapore':
                extracted['sauce'] = extracted['dish_b'].copy()
            a, b, accent = world['colors']
            floors = [tile(a, b), tile(b, a)]
            # Keep every outer edge identical for repeatable seamless ground.
            for fi, im in enumerate(floors):
                d = ImageDraw.Draw(im)
                d.rectangle((0, 0, 31, 31), outline=a)
                if theme in ('singapore', 'chinese'):
                    d.polygon([(16, 12), (20, 16), (16, 20), (12, 16)], fill=accent)
                elif theme in ('pancake', 'hotpot'):
                    for yy in (10, 21):
                        d.line([(1, yy), (30, yy)], fill=b if fi == 0 else a)
                optimize(im, cells / f'floor_{"ab"[fi]}.png')
            wall = tile(accent, '#493c36')
            ImageDraw.Draw(wall).rectangle((2, 4, 29, 24), fill=b, outline=a, width=2)
            optimize(wall, cells / 'wall.png')
            for name in ['counter', 'sink', 'plate_stack', 'serving_window', 'trash_bin', 'plating_counter']:
                col, row = original_index[name]
                im = original.crop((col*32, row*32, col*32+32, row*32+32))
                optimize(im, cells / f'{name}.png')

            # Food art remains transparent; props sit on the world's floor.
            for name, im in extracted.items():
                if name in ['cooker', 'crate_raw', 'crate_side', 'crate_green', 'table', 'chair', 'sign', 'lamp', 'plant']:
                    bg = floors[0].copy()
                    bg.alpha_composite(im)
                    im = bg
                optimize(im, cells / f'{prefix(name)}.png')
            # Side ingredients use crop-to-content from their ingredient crates.
            # Restrict to the upper food region; the wooden crate is not an item.
            for name in ['crate_side', 'crate_green']:
                im = extracted[name]
                bbox = im.getbbox()
                cut = im.crop((bbox[0], bbox[1], bbox[2], bbox[1] + max(1, (bbox[3]-bbox[1])*3//5)))
                cut.thumbnail((26, 24), Image.Resampling.NEAREST)
                food = Image.new('RGBA', (32, 32))
                food.alpha_composite(cut, ((32-cut.width)//2, (32-cut.height)//2))
                optimize(food, cells / f'{prefix(name + "_food")}.png')
            # Four native-pixel animation cels: steam, simmer bubbles, light,
            # flame flicker and a rotating hawker fan. No large textures at runtime.
            for kind in ['cooker', 'lamp', 'sign']:
                frames = []
                for f in range(4):
                    im = floors[0].copy()
                    obj = extracted[kind].copy()
                    if kind == 'lamp' and theme == 'hawker':
                        obj = obj.rotate(f*30, resample=Image.Resampling.NEAREST)
                    im.alpha_composite(obj)
                    d = ImageDraw.Draw(im)
                    if kind == 'cooker':
                        for xx in (10, 19):
                            yy = 10 - ((f*2 + xx) % 8)
                            d.line([(xx, yy+3), (xx+1, yy+1), (xx, yy)], fill='#f9edcf', width=1)
                        if theme in ('burger', 'hawker'):
                            d.polygon([(8, 24), (9, 20-f%2*2), (12, 24)], fill='#ffa735')
                        if theme == 'hotpot':
                            d.ellipse((12+f, 15, 14+f, 17), outline='#ffe6a0')
                    elif kind == 'lamp' and theme != 'hawker':
                        d.rectangle((14, 23, 17, 24), fill=['#f8d88c', '#fff4c9', '#ffe7a2', '#fff4c9'][f])
                    elif kind == 'sign':
                        d.point((6+f*5, 6), fill='#fff3bb')
                        d.point((25-f*5, 26), fill='#fff3bb')
                    name = prefix(f'{kind}_{f}')
                    optimize(im, cells / f'{name}.png')
                    frames.append(name)
                definition = dict(id=prefix(kind), sprite=frames[0], walkable=False,
                                  animation=dict(frames=frames, fps=4))
                if kind == 'cooker':
                    definition.update(canHoldItem=True, station=dict(type='cooker'))
                definitions.append(definition)

            foods = world['foods']
            food_sprites = ['raw', 'crate_side_food', 'crate_green_food', 'sauce', 'extra', 'cooked']
            for j, food in enumerate(foods):
                item = dict(id=food, sprite=prefix(food_sprites[j]), platable=j != 0)
                if j == 0:
                    item['cook'] = dict(stages=[dict(at=5+wi%3, becomes=foods[5]),
                                               dict(at=13, becomes=foods[5], warn=True),
                                               dict(at=18, becomes=prefix('burnt'), message='Burnt!')])
                items.append(item)
            items.append(dict(id=prefix('burnt'), sprite='patty_burnt', platable=False))
            for j, kind in enumerate(['crate_raw', 'crate_side', 'crate_green', 'sauce', 'extra']):
                definitions.append(dict(id=prefix(kind), sprite=prefix(kind), walkable=False,
                                        station=dict(type='dispenser', item=foods[j])))
            for kind in ['table', 'chair', 'plant']:
                definitions.append(dict(id=prefix(kind), sprite=prefix(kind), walkable=False))
            for j, (label, required) in enumerate(world['recipes']):
                recipes.append(dict(id=prefix(f'recipe_{j+1}'), label=label,
                                    requires=[foods[k] for k in required],
                                    baseScore=60+len(required)*20, timeLimit=100,
                                    weight=3-j, plateSprite=prefix(f'dish_{"abc"[j]}')))
            tile_defs.extend(definitions)
            atlas_path = ROOT / f'assets/images/tiles/{theme}_world.png'
            gid_path = ROOT / f'assets/maps/{theme}_gids.json'
            run('pack_tileset.py', '--in-dir', cells, '--out', atlas_path, '--map', gid_path)
            optimize(Image.open(atlas_path).convert('RGBA'), atlas_path)
            gm = json.loads(gid_path.read_text())
            sidecar = dict(tile_size=32, columns=gm['columns'], tiles={
                n: [(t['gid']-1) % gm['columns'], (t['gid']-1)//gm['columns']]
                for n, t in gm['tiles'].items()})
            write_json(atlas_path.with_suffix('.json'), sidecar)
            run('validate_assets.py', '--in-dir', cells, '--atlas', atlas_path,
                '--report', ROOT / f'docs/worlds/{theme}_asset_report.json', '--min-score', 80)

            # 24x16 kitchens: distinct work islands and spacious dining areas.
            width, height = 24, 16
            grid = [['#' if x in (0,width-1) or y in (0,height-1) else '.'
                     for x in range(width)] for y in range(height)]
            legend = {'#':'wall', '.':'floor_a', ',':'floor_b', '1':'spawn', '2':'spawn',
                      'C':'counter', 'K':'sink', 'L':'plate_stack', 'W':'serving_window',
                      'X':'trash_bin', 'p':'plating_counter',
                      **{ch:prefix(kind) for ch, kind in zip('SABDEFOHNq',
                         ['cooker','crate_raw','crate_side','crate_green','sauce','extra',
                          'table','chair','sign','plant'])}, 'l':prefix('lamp')}
            def put(x,y,ch):
                grid[y][x] = ch
            for y in range(1,height-1):
                for x in range(1,width-1):
                    if (x+y)%2 == 0: put(x,y,',')
            for x,ch in [(2,'N'),(6,'l'),(11,'N'),(17,'l'),(21,'q')]: put(x,1,ch)
            # A continuous prep bar visually connects the ingredient stations;
            # every station remains accessible from both long aisles.
            for x in range(2,21): put(x,3,'C')
            # All source stations have an open southern approach.
            for x,ch in zip([2,5,8,11,14,17,20], 'ABDEFLK'): put(x,3,ch)
            layouts = [
                [(4,6,'S'),(5,6,'C'),(9,6,'p'),(13,6,'S'),(17,6,'W')],
                [(3,6,'S'),(3,7,'C'),(8,6,'p'),(14,6,'S'),(19,6,'W')],
                [(5,6,'S'),(6,6,'C'),(11,7,'p'),(16,6,'S'),(20,7,'W')],
                [(5,6,'S'),(11,6,'S'),(17,6,'S'),(8,8,'p'),(20,8,'W')],
                [(4,6,'S'),(7,6,'S'),(10,6,'C'),(13,6,'p'),(18,6,'W')],
                [(3,6,'S'),(4,6,'C'),(10,6,'S'),(11,6,'p'),(17,6,'S'),(20,6,'W')],
            ]
            for x,y,ch in layouts[wi-2]: put(x,y,ch)
            for x,y,ch in layouts[wi-2]:
                if ch in 'SpW' and grid[y][x+1] in '.,': put(x+1,y,'C')
            put(2,8,'1'); put(21,8,'2'); put(21,13,'X')
            for x,y in [(4,11),(10,11),(17,11)]:
                put(x,y,'O'); put(x+1,y,'H'); put(x,y+1,'H')
            for x,y in [(2,13),(8,13),(15,13),(21,10)]: put(x,y,'q')
            if theme == 'hawker':
                for x in (3,10,17): put(x,5,'N')
            level = dict(id=f'{wi}-1', name=world['name'], worldName=world['world'],
                         tileset=theme, legend=legend, map=[''.join(r) for r in grid],
                         duration=235 if theme == 'hawker' else 210, starThresholds=[160,360,600],
                         orderPool=[prefix(f'recipe_{j}') for j in (1,2,3)],
                         orderInterval=dict(start=18, end=13), movers=[], decor=[])
            level_path = f'assets/content/levels/{wi}-1_{theme}.json'
            write_json(ROOT / level_path, level)
            if level_path not in index['levelFiles']: index['levelFiles'].append(level_path)
            sheet = dict(name=prefix('tiles'), role='tiles', theme=theme,
                         image=str(atlas_path.relative_to(ROOT)),
                         index=str(atlas_path.with_suffix('.json').relative_to(ROOT)))
            index['sheets'] = [s for s in index['sheets'] if s['name'] != sheet['name']] + [sheet]
            defs = {d['id']:d for d in definitions}
            stamps, collisions, objects = [], [], []
            for y,row in enumerate(grid):
                for x,ch in enumerate(row):
                    logical = legend[ch]
                    if logical == 'spawn':
                        objects.append(dict(name='spawn', type='spawn', cell=[x,y]))
                        logical = 'floor_a'
                    sprite = defs.get(logical, {}).get('sprite', logical)
                    stamps.append(dict(layer='ground' if ch in '.,12' else 'streets',
                                       tile=sprite, at=[x,y]))
                    if ch not in '.,12': collisions.append([x,y,1,1])
            layout = dict(name=theme, cols=width, rows=height,
                          fills=[dict(layer='ground', tile='floor_a', rect=[0,0,width,height])],
                          stamps=stamps, collisions=collisions, objects=objects)
            layout_path = ROOT / f'assets/maps/{theme}_spec.json'
            write_json(layout_path, layout)
            map_path = ROOT / f'assets/maps/{theme}.json'
            shutil.copy2(atlas_path, ROOT / f'assets/maps/{theme}_tiles.png')
            shutil.copy2(atlas_path.with_suffix('.json'), ROOT / f'assets/maps/{theme}_tiles.json')
            run('build_tilemap.py', '--layout', layout_path, '--gid-map', gid_path,
                '--tileset-image', f'{theme}_tiles.png', '--out', map_path)
            tiled = json.loads(map_path.read_text())
            # This repository uses Flame, not Bonfire. Use the layer names
            # expected by its existing tools/tmj_to_level.dart importer.
            for layer in tiled['layers']:
                layer['name'] = {'ground':'Ground', 'streets':'Structures',
                                 'deco':'Decor'}.get(layer['name'], layer['name'])
            tiled['tilesets'][0]['tiles'] = [dict(id=gm['tiles'][d['sprite']]['gid']-1,
                animation=[dict(tileid=gm['tiles'][n]['gid']-1, duration=250)
                           for n in d['animation']['frames']])
                for d in definitions if 'animation' in d]
            write_json(map_path, tiled)
            # Map previews render precisely the same layout and animation cels.
            frames = []
            for f in range(4):
                preview = Image.new('RGBA', (width*32,height*32))
                for y,row in enumerate(grid):
                    for x,ch in enumerate(row):
                        logical = legend[ch]
                        logical = 'floor_a' if logical == 'spawn' else logical
                        d = defs.get(logical, {})
                        name = d['animation']['frames'][f] if 'animation' in d else d.get('sprite',logical)
                        preview.alpha_composite(floors[0], (x*32,y*32))
                        preview.alpha_composite(Image.open(cells/f'{name}.png').convert('RGBA'),(x*32,y*32))
                frames.append(preview.convert('RGB'))
            preview_path = ROOT / f'assets/images/ui/generated/levels/{theme}_preview.png'
            frames[0].save(preview_path, optimize=True)
            frames[0].save(preview_path.with_suffix('.gif'), save_all=True,
                           append_images=frames[1:], duration=250, loop=0, optimize=True)
            if args.compressor.exists():
                subprocess.run([sys.executable, str(args.compressor), str(preview_path),
                                str(preview_path), '--size', '768x512', '--no-crop'], check=True)
            reports.append(dict(world=theme, sourceBytes=source.stat().st_size,
                                atlasBytes=atlas_path.stat().st_size,
                                atlasSize=list(Image.open(atlas_path).size),
                                alphaMode=alpha_mode, recipes=3))
    for key, filename, data in [('tileFiles','tiles/worlds.tiles.json',dict(tiles=tile_defs)),
                                ('itemFiles','items/worlds.items.json',dict(items=items)),
                                ('recipeFiles','recipes/worlds.recipes.json',dict(recipes=recipes))]:
        path = f'assets/content/{filename}'
        write_json(ROOT/path, data)
        if path not in index[key]: index[key].append(path)
    write_json(index_path, index)
    write_json(ROOT/'docs/worlds/build_report.json', reports)
    print('Built six worlds, 18 recipes, 42 items, animated atlases and Tiled maps.')


if __name__ == '__main__':
    main()
