from pathlib import Path
from PIL import Image,ImageFilter
import numpy as np
R=Path(__file__).resolve().parent.parent
W=H=768
rng=np.random.default_rng(61113)
yy,xx=np.indices((H,W),dtype=np.float32)
def noise(nx,ny):
 a=np.asarray(Image.fromarray(rng.integers(0,256,(ny,nx),dtype=np.uint8)).resize((W,H),Image.Resampling.BICUBIC)).astype(np.float32)/255-.5
 return a
# Existing credited CC0 stone scan's high frequency mineral detail; no
# copyrighted reference image, no change to any original texture.
rock=np.asarray(Image.open(R/'assets/pbr/lichen_rock_diff.jpg').convert('RGB').resize((W,H))).astype(np.float32)/255
rock_luma=rock.mean(2)
blur=np.asarray(Image.fromarray(np.uint8(rock_luma*255)).filter(ImageFilter.GaussianBlur(7))).astype(np.float32)/255
grain=(rock_luma-blur)*.5+noise(160,160)*.07+noise(320,320)*.035
macro=noise(20,24)*.12
# Repeatable irregular ashlar courses, offset every other row. Use cell
# hashed colors and fine warp; thin grey mortar, not drawn black outlines.
jitter_x=noise(34,30)*3.0;jitter_y=noise(29,37)*2.7
row=np.floor((yy+jitter_y)/(H/8)).astype(int)
v=np.mod((yy+jitter_y),H/8)
offset=(row%2)*W/10
u=np.mod(xx+offset+jitter_x,W/5)
col=np.floor((xx+offset+jitter_x)/(W/5)).astype(int)
r0=np.mod(row,8);c0=np.mod(col,5)
colors=rng.uniform(-.055,.055,(8,5))
tone=colors[r0,c0]
edge=np.minimum.reduce([u,W/5-u,v,H/8-v])
# Irregular worn/chipped stone edges, thin raised bed.
width=2.0+np.clip(noise(90,90)+.5,0,1)*2.0
brick=np.clip((edge-width)/3.5,0,1)
stone=np.stack([.48+tone+macro+grain,.49+tone+macro+grain,.49+tone+macro+grain],-1)
mortar=np.stack([.26+macro*.25+grain*.15,.27+macro*.25+grain*.15,.28+macro*.25+grain*.15],-1)
edge_wear=np.exp(-((edge-width-3.0)/3.2)**2)*.045
stone+=edge_wear[...,None]*.6
# Subtle discolored damp patches and real scanned spots with no perfect flat surfaces.
patch=np.clip(noise(14,17)+.20,0,1)*.10
stone-=patch[...,None]*np.array([.55,.45,.30],np.float32)
out=mortar*(1-brick[...,None])+stone*brick[...,None]
out=np.clip(out,0,1)
Image.fromarray(np.uint8(out*255+.5)).save(R/'assets/world/weathered_ashlar_v113.jpg',quality=92,subsampling=0,optimize=True)
height=brick*.65+grain*.23+macro*.13
dx=(np.roll(height,-1,1)-np.roll(height,1,1))*.8;dy=(np.roll(height,-1,0)-np.roll(height,1,0))*.8
n=np.stack([-dx,dy,np.ones_like(dx)],-1);n=n/np.linalg.norm(n,axis=2,keepdims=True)
Image.fromarray(np.uint8(np.clip((n*.5+.5)*255+.5,0,255))).save(R/'assets/world/weathered_ashlar_normal_v113.png',optimize=True)
print('authored ashlar',W,H)
