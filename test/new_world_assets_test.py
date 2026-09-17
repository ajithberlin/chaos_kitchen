"""Asset/export contract checks. Run: python3 -m unittest test/new_world_assets_test.py"""
import json
from pathlib import Path
import unittest
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
THEMES = ('pancake', 'singapore', 'chinese', 'hotpot', 'burger', 'hawker')


class FoodWorldAssetsTest(unittest.TestCase):
    def test_tiled_maps_match_runtime_and_have_live_animation(self):
        tile_defs = {d['id']: d for d in json.loads(
            (ROOT/'assets/content/tiles/worlds.tiles.json').read_text())['tiles']}
        for world, theme in enumerate(THEMES, 2):
            with self.subTest(theme=theme):
                tiled = json.loads((ROOT/f'assets/maps/{theme}.json').read_text())
                level = json.loads((ROOT/f'assets/content/levels/{world}-1_{theme}.json').read_text())
                ts = tiled['tilesets'][0]
                atlas_path = ROOT/'assets/maps'/ts['image']
                atlas = Image.open(atlas_path).convert('RGBA')
                sidecar = json.loads(atlas_path.with_suffix('.json').read_text())
                self.assertEqual(atlas.size, (ts['imagewidth'], ts['imageheight']))
                for dimension in atlas.size:
                    self.assertEqual(dimension & (dimension-1), 0)
                self.assertLess(atlas_path.stat().st_size, 20000)
                self.assertEqual(set(atlas.getchannel('A').getdata()), {0, 255})
                def cell(name):
                    x, y = sidecar['tiles'][name]
                    return atlas.crop((x*32,y*32,(x+1)*32,(y+1)*32))
                # Both floor variants meet at identical edges, including mixed pairs.
                for a in ('floor_a', 'floor_b'):
                    for b in ('floor_a', 'floor_b'):
                        aa, bb = cell(a), cell(b)
                        self.assertEqual(aa.crop((31,0,32,32)).tobytes(), bb.crop((0,0,1,32)).tobytes())
                        self.assertEqual(aa.crop((0,31,32,32)).tobytes(), bb.crop((0,0,32,1)).tobytes())
                self.assertEqual(len(ts['tiles']), 3)
                for animated in ts['tiles']:
                    frames = []
                    for frame in animated['animation']:
                        i = frame['tileid']
                        x,y = i % ts['columns']*32, i // ts['columns']*32
                        frames.append(atlas.crop((x,y,x+32,y+32)).tobytes())
                        self.assertEqual(frame['duration'], 250)
                    self.assertGreater(len(set(frames)), 1)
                layers = {l['name']:l for l in tiled['layers']}
                self.assertFalse(layers['Decor']['visible'])
                ids = [o['id'] for l in tiled['layers'] if l['type']=='objectgroup' for o in l['objects']]
                self.assertEqual(len(ids), len(set(ids)))
                self.assertGreater(tiled['nextobjectid'], max(ids))
                self.assertTrue(all(o['type']=='' for o in layers['collisions']['objects']))
                for y, row in enumerate(level['map']):
                    for x, ch in enumerate(row):
                        logical = level['legend'][ch]
                        if logical == 'spawn': logical = 'floor_a'
                        sprite = tile_defs.get(logical, {}).get('sprite', logical)
                        col,r = sidecar['tiles'][sprite]
                        i = y*tiled['width']+x
                        actual = layers['Structures']['data'][i] or layers['Ground']['data'][i]
                        self.assertEqual(actual, 1+col+r*ts['columns'])


if __name__ == '__main__':
    unittest.main()
