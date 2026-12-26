"""Generate original, seamless solar photosphere cells and sunspot penumbrae.
NASA LOLA elevation normal map is an offline conversion of the credited
public-domain CGI Moon Kit height JPEG; no runtime asset downloads.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

root=Path(__file__).resolve().parents[1]/"assets"/"sky"
rng=np.random.default_rng(21052013)
w,h=1024,512
Y,X=np.mgrid[:h,:w].astype(np.float32)
pts=rng.uniform([0,0],[w,h],size=(8500,2))
tree=cKDTree(pts,boxsize=[w,h])
d,_=tree.query(np.stack([X,Y],axis=-1),k=2)
lanes=np.clip((d[...,1]-d[...,0])/2.45,0,1)
gran=.53+.35*np.sqrt(lanes)
large=gaussian_filter(rng.normal(size=(h,w)),sigma=6,mode="wrap")
large=large/max(1e-5,float(large.std()))
small=gaussian_filter(rng.normal(size=(h,w)),sigma=1.1,mode="wrap")
small=small/max(1e-5,float(small.std()))
gran+=.035*large+.025*small
# Physically inspired dark umbra and softer penumbra of magnetically active
# regions; several irregular clusters, far smaller than the solar globe.
for cx,cy,sx,sy in [(540,196,17,10),(566,206,8,5),(375,285,13,8),(780,316,16,8),(790,306,9,5),(230,182,9,5),(510,343,8,6)]:
    dx=(X-cx+w*.5)%w-w*.5
    dy=(Y-cy+h*.5)%h-h*.5
    uneven=.15*small
    r2=(dx/sx)**2+(dy/sy)**2+uneven
    penumbra=np.clip(1-r2/2.9,0,1)
    umbra=np.clip(1-r2/.56,0,1)
    gran*=1-.47*penumbra-.40*umbra
img=np.uint8(np.clip(gran,0,1)*255)
Image.fromarray(img).convert('RGB').save(root/"solar_granulation_v13.jpg",quality=93)
height=np.asarray(Image.open(root/"lunar_lola_height_v13.jpg").convert("L"),dtype=np.float32)/255.
# Longitude/latitude tangent-space relief from the real LRO heights.
# Slight exaggeration is deliberate at fantasy viewing distance.
dx=(np.roll(height,-1,axis=1)-np.roll(height,1,axis=1))*.5
dy=np.gradient(height,axis=0)
n=np.stack([-dx*5.8,-dy*5.8,np.ones_like(height)],axis=-1)
n/=np.maximum(1e-6,np.linalg.norm(n,axis=-1,keepdims=True))
Image.fromarray(np.uint8(np.clip(n*.5+.5,0,1)*255)).save(root/"lunar_lola_relief_v13.png",optimize=True)
print("Generated solar granulation and real lunar relief textures",img.shape,height.shape)
