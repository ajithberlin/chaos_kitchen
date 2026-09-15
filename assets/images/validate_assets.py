"""Validate chaos_kitchen pixel assets: size/alpha/empty-cell check + checkerboard previews."""
import sys, os
from PIL import Image, ImageDraw
BASE=os.path.join(os.path.dirname(__file__))
os.makedirs(os.path.join(BASE,"previews"), exist_ok=True)
SHEETS={"tiles/kitchen_tiles.png":(32,32),"tiles/kitchen_dishes_tiles.png":(32,32),
        "tiles/cafe_dishes_tiles.png":(32,32),
        "items/items.png":(32,32),"items/dishes_items.png":(32,32),
        "items/cafe_drinks.png":(32,32),
        "characters/cat.png":(48,48),"characters/dog.png":(48,48),
        "characters/raccoon.png":(48,48),"characters/chicken.png":(48,48),
        "effects/knife_cutting.png":(48,48),"effects/wash_bubbles.png":(48,48),
        "effects/sprint_wind.png":(48,48),"effects/dirt_sprint.png":(48,48),
        "ui/icons.png":(32,32)}
def checker(w,h,s=16):
    bg=Image.new("RGBA",(w,h)); dr=ImageDraw.Draw(bg)
    for y in range(0,h,s):
        for x in range(0,w,s):
            dr.rectangle([x,y,x+s-1,y+s-1],fill=(200,200,200,255) if (x//s+y//s)%2==0 else (140,140,140,255))
    return bg
ok=True
for rel,cell in SHEETS.items():
    p=os.path.join(BASE,rel); im=Image.open(p)
    assert im.mode=="RGBA", f"{rel}: not RGBA"
    w,h=im.size; assert w%cell[0]==0 and h%cell[1]==0, f"{rel}: {w}x{h} not multiple of {cell}"
    cols,rows=w//cell[0],h//cell[1]; px=im.load(); empty=[]
    for r in range(rows):
        for c in range(cols):
            if not any(px[x,y][3] for y in range(r*cell[1],(r+1)*cell[1]) for x in range(c*cell[0],(c+1)*cell[0])):
                empty.append((c,r))
    print(f"{rel}: {w}x{h} grid {cols}x{rows} empty={empty}")
    ok = ok and not empty
    sc=3 if cell[0]==32 else 2
    bg=checker(w*sc,h*sc); bg.paste(im.resize((w*sc,h*sc),Image.NEAREST),(0,0))
    bg.save(os.path.join(BASE,"previews",os.path.basename(rel)))
print("ALL OK" if ok else "EMPTY CELLS FOUND"); sys.exit(0 if ok else 1)
