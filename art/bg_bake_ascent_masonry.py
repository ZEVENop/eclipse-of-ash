"""Bake licensed native CC0 stone grain into the original gate UV pattern.
One texture fetch; keep original dark mortar and authored layout. Quilt only
small high-frequency patches from actual stone faces, not photographic mortar.
Run from project root. No network or external asset download."""
from pathlib import Path
from PIL import Image, ImageFilter
import numpy as np
p=Path(__file__).resolve().parents[1]
size=512
orig=Image.open(p/'assets/world/gatehouse_AshMasonry.png').convert('RGB').resize((size,size),Image.Resampling.LANCZOS)
stone=Image.open(p/'assets/pbr/castle_brick_01_diff.jpg').convert('L').resize((size,size),Image.Resampling.LANCZOS)
a=np.asarray(orig,dtype=np.float32)/255.
y=a@np.array([.299,.587,.114],dtype=np.float32)
g=np.asarray(stone,dtype=np.float32)/255.
blur=np.asarray(stone.filter(ImageFilter.GaussianBlur(1.3)),dtype=np.float32)/255.
patches=[]
side=16
for yy in range(0,size-side,4):
 for xx in range(0,size-side,4):
  q=g[yy:yy+side,xx:xx+side]
  if q.min()<.36 or not .43<q.mean()<.70 or not .015<q.std()<.072:continue
  detail=q-blur[yy:yy+side,xx:xx+side]
  patches.append(detail-detail.mean())
assert len(patches)>30,'Licensed grain samples unavailable'
rng=np.random.default_rng(7304)
grain=np.zeros((size,size),dtype=np.float32)
weight=np.zeros_like(grain)
w=np.hanning(side+2)[1:-1].astype(np.float32)
w=w[:,None]*w[None,:]
for yy in range(0,size,8):
 for xx in range(0,size,8):
  q=patches[int(rng.integers(len(patches)))]
  q=np.rot90(q,int(rng.integers(4)))
  if rng.integers(2):q=np.fliplr(q)
  iy=np.arange(yy,yy+side)%size;ix=np.arange(xx,xx+side)%size
  grain[np.ix_(iy,ix)]+=q*w
  weight[np.ix_(iy,ix)]+=w
grain=np.clip(grain/weight*3.8,-.23,.23)
# Exact dark source mortar is never changed by the grain.
t=np.clip((y-.16)/.13,0,1);mask=t*t*(3-2*t)
out=np.clip(np.round(a*(1+mask[:,:,None]*grain[:,:,None])*255.),0,255).astype(np.uint8)
Image.fromarray(out).save(p/'assets/world/ascent_weathered_masonry_v73.png',optimize=True)
print('Quilted',len(patches),'licensed stone-face patches; source UV/mortar retained')
