from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter
import numpy as np
R=Path(__file__).resolve().parent.parent
W,H=512,2048
rng=np.random.default_rng(57107)
# Original geometry motif, deliberate muted dye palette and hand-worn pile.
# All texture shape/noise is authored by this source; no external imagery.
im=Image.new('RGB',(W,H),(69,29,27)); d=ImageDraw.Draw(im)
d.rectangle((7,7,W-8,H-8),fill=(47,32,28))
d.rectangle((13,13,W-14,H-14),fill=(83,55,33))
d.rectangle((23,23,W-24,H-24),fill=(41,31,29))
d.rectangle((37,37,W-38,H-38),fill=(94,46,37))
d.rectangle((48,48,W-49,H-49),fill=(67,32,30))
# Narrow muted ochre stitched twin rails. Smaller motifs sewn into border.
for x in [18,31,W-32,W-19]:d.line((x,20,x,H-21),fill=(139,95,53),width=2)
for y in [18,31,H-32,H-19]:d.line((20,y,W-21,y),fill=(139,95,53),width=2)
for y in range(65,H-45,34):
 for x in [30,W-31]:
  d.line([(x-5,y),(x,y-8),(x+5,y),(x,y+8),(x-5,y)],fill=(129,88,50),width=2)
# Weathered simple lozenges, native original tavern heraldic geometry,
# not the royal crescent runner's icon.
for cy in [245,635,1024,1413,1803]:
 cx=W//2
 for rx,ry,col,w in [(133,112,(106,68,44),3),(117,96,(147,101,55),3),(94,77,(100,59,40),2),(68,55,(123,81,46),3),(25,20,(139,93,49),2)]:
  d.line([(cx,cy-ry),(cx+rx,cy),(cx,cy+ry),(cx-rx,cy),(cx,cy-ry)],fill=col,width=w)
 for side in [-1,1]:
  x=cx+side*53
  d.line([(x,cy-20),(x+side*16,cy),(x,cy+20)],fill=(145,92,48),width=3)
 d.line((cx-15,cy,cx+15,cy),fill=(153,103,59),width=2);d.line((cx,cy-15,cx,cy+15),fill=(153,103,59),width=2)
# Texture: yarn-level alternating warp/weft plus random short fibers,
# long stain field, edge wear, no shiny/metallic gold.
a=np.asarray(im).astype(np.float32)
yy,xx=np.indices((H,W))
low=np.asarray(Image.fromarray(rng.integers(0,255,(26,7),dtype=np.uint8)).resize((W,H),Image.Resampling.BICUBIC)).astype(np.float32)/255
fiber=rng.normal(0,1,(H,W))
weave=.88+.06*np.cos(xx*np.pi*.95)+.05*np.sin(yy*np.pi*1.03)+.06*fiber
wear=.84+.30*low
center=np.exp(-((xx-W/2)/(W*.22))**2)
wear*=1.+.12*center
a*=np.clip(weave*wear,.52,1.37)[...,None]
a+=rng.normal(0,1.8,(H,W,1))
a=np.clip(a,0,255).astype(np.uint8)
dest=R/'assets/world/tavern_woven_runner_v109.jpg'
Image.fromarray(a).save(dest,quality=91,subsampling=0,optimize=True)
print(dest,dest.stat().st_size)
