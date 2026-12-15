"""Original 32px ingredient and dish cells for the Golden Brick Road."""
import json
from pathlib import Path
from PIL import Image, ImageDraw

INK, CREAM, GOLD = '#321836', '#fff5c7', '#ffbd34'
MINT, JADE, RED = '#4ff5b2', '#067a66', '#f53656'


def food(name):
    cell = Image.new('RGBA', (32, 32))
    d = ImageDraw.Draw(cell)

    def star(x, y, color):
        d.polygon([(x,y-4),(x+1,y-1),(x+4,y),(x+1,y+1),
                   (x,y+4),(x-1,y+1),(x-4,y),(x-1,y-1)], fill=color)
        d.point((x,y), fill=CREAM)

    if name.startswith('drink'):
        tint = {'drink_coffee':'#8b4161','drink_latte':'#41c6ee',
                'drink_milkshake':'#fa639b','drink_matcha_latte':JADE}[name]
        d.ellipse((4,24,28,29), fill=INK)
        d.ellipse((6,23,26,27),fill=GOLD)
        d.rectangle((13,18,18,24), fill=GOLD)
        d.ellipse((3,3,27,23),fill=INK)
        d.ellipse((5,5,25,21),fill=tint)
        d.rectangle((3,3,27,10),fill=INK)
        d.rectangle((4,5,26,11),fill=GOLD)
        d.ellipse((4,2,26,9),fill=CREAM,outline=INK)
        d.ellipse((7,4,23,8),fill=tint)
        star(15,15,CREAM)
        d.line((7,12,9,16),fill=CREAM,width=2)
    elif name=='tomato_raw':
        d.polygon([(3,12),(9,7),(22,7),(28,13),(26,23),(16,29),(6,23)],fill='#a2144a',outline=INK,width=2)
        d.polygon([(5,13),(10,9),(22,9),(26,14),(18,24),(8,21)],fill=RED)
        d.polygon([(7,12),(11,8),(20,9),(14,16)],fill='#ff8c74')
        d.polygon([(5,5),(14,7),(19,1),(19,6),(26,4),(20,11),(11,10)],fill=MINT,outline=JADE)
        star(10,15,CREAM)
    elif name in ('tomato_chopped','plate_salad'):
        if name=='plate_salad':
            d.ellipse((1,10,30,27),fill=CREAM,outline=JADE,width=3)
            d.ellipse((4,7,27,21),fill=MINT,outline=INK)
        for x,y in [(12,10),(21,12),(8,18),(18,19)]:
            d.polygon([(x-5,y),(x-2,y-5),(x+4,y-3),(x+5,y+4),(x-4,y+4)],fill=RED,outline=INK)
            d.line((x-2,y-3,x+2,y-2),fill='#ffb49a',width=2)
    elif name.startswith('patty'):
        tint = '#ff86a0' if name=='patty_raw' else '#aa4b38'
        d.ellipse((2,9,29,26),fill='#67263c',outline=INK,width=2)
        d.ellipse((2,6,29,21),fill=tint,outline=INK,width=2)
        for x in (10,16,22):
            d.line((x+2,10,x-3,17),fill='#ffe0be' if name=='patty_raw' else '#632336',width=2)
    else:
        d.ellipse((2,15,29,28),fill='#e58c2d',outline=INK,width=2)
        if name!='bun':
            d.ellipse((1,11,30,24),fill='#88413a',outline=INK,width=2)
            d.rectangle((3,13,28,18),fill=RED if name=='plate_full' else MINT)
        y = 9 if name=='bun' else 3
        d.ellipse((2,y,29,y+14),fill=GOLD,outline=INK,width=2)
        d.line((8,y+5,13,y+3),fill=CREAM,width=2)
        star(19,y+7,CREAM)
    star(26,5,GOLD)
    return cell


def build():
    directory = Path(__file__).resolve().parents[1]/'assets/images/items'
    names = ['tomato_raw','tomato_chopped','patty_raw','patty_cooked','bun',
             'plate_salad','plate_burger','plate_full','drink_coffee','drink_latte',
             'drink_milkshake','drink_matcha_latte']
    atlas = Image.new('RGBA',(192,64))
    tiles = {}
    for i,name in enumerate(names):
        x,y = tiles[name] = [i%6,i//6]
        atlas.paste(food(name),(32*x,32*y))
    atlas.save(directory/'oz_pantry.png')
    (directory/'oz_pantry.json').write_text(json.dumps(dict(tile_size=32,tiles=tiles),indent=2)+'\n')
