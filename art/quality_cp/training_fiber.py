"""Original tileable, mobile-sized woven straw fibres for royal practice
dummy padding. No source image, model or external download."""
from pathlib import Path
import sys,numpy as np
from PIL import Image,ImageDraw,ImageFilter
root=Path(sys.argv[1]);out=root/'assets/world';out.mkdir(parents=True,exist_ok=True)
N=256;rng=np.random.default_rng(7331)
# Build an original periodic fibre height/color field with a cool aged
# foundation, layered warm straw streaks and occasional dark bindings.
base=rng.normal(0,7,(N,N))
im=Image.fromarray(np.uint8(np.clip(120+base,0,255)),'L').convert('RGB');draw=ImageDraw.Draw(im)
for i in range(1850):
 x,y=rng.uniform(0,N,2);length=rng.uniform(8,40);dx=rng.uniform(-5,5)
 tone=int(rng.integers(68,202));color=(tone,tone,tone);width=1 if rng.random()<.91 else 2
 for ox in [-N,0,N]:
  for oy in [-N,0,N]:
   draw.line((x+ox,y+oy,x+dx+ox,y+length+oy),fill=color,width=width)
h=np.asarray(im.convert('L')).astype(np.float32)/255.
# Preserve periodic texture; fine rough fibre instead of bright yellow toy.
noise=(h-.47)*1.0
tint=np.array([139.,111.,74.],np.float32)
c=np.clip(tint[None,None,:]+noise[:,:,None]*np.array([99.,81.,59.]),0,255).astype(np.uint8)
Image.fromarray(c).save(out/'royal_training_straw_v1.png',compress_level=9)

# Original concentric weathered practice target, the same straw fibres
# visible behind faded dyed rings; no external artwork.
yy,xx=np.mgrid[:N,:N];rr=np.sqrt((xx-(N-1)/2.)**2+(yy-(N-1)/2.)**2)/(N/2)
edge=rng.normal(0,.008,(N,N));r=rr+edge
pigments=np.array([[143,110,68],[91,65,41],[170,148,103],[87,77,62],[154,80,54],[191,145,68]],np.float32)
idx=np.digitize(1-r,[.09,.25,.42,.59,.77]);idx=np.clip(idx,0,len(pigments)-1)
target=np.clip(pigments[idx]+(h-.49)[:,:,None]*np.array([82.,68.,48.]),0,255).astype(np.uint8)
Image.fromarray(target).save(out/'royal_training_target_v1.png',compress_level=9)
