from pathlib import Path
from PIL import Image,ImageFilter
import numpy as np
R=Path(__file__).resolve().parent.parent
src=R/'assets/actors/pilot_goblin_scout_T_Goblin_Skin_Warpaint.png'
p=np.asarray(Image.open(src).convert('RGBA')).astype(np.float32)/255
h,w=p.shape[:2];rng=np.random.default_rng(59111)
def noise(nx,ny):
 raw=Image.fromarray(rng.integers(0,256,(ny,nx),dtype=np.uint8))
 return np.asarray(raw.resize((w,h),Image.Resampling.BICUBIC)).astype(np.float32)/255-.5
r,g,b=p[:,:,0],p[:,:,1],p[:,:,2]
# Green skin only; preserve all existing face/paint/eye atlas design.
mask=np.clip((g-r)*22,0,1)*np.clip((g-b)*12,0,1)*np.clip((g-.16)*10,0,1)
mottle=noise(24,24);grain=noise(160,160);micro=rng.normal(0,.014,(h,w))
lum=.2126*r+.7152*g+.0722*b
# A weathered desaturated olive with localized natural dry skin mottling.
skin=np.stack([.82*r+.18*lum+.055,.80*g+.20*lum+.025,.84*b+.16*lum+.055],-1)
variation=(mottle*.11+grain*.038+micro)
skin+=variation[...,None]*np.array([1.05,.89,.72],np.float32)
out=p.copy();out[:,:,:3]=p[:,:,:3]*(1-mask[...,None])+np.clip(skin,0,1)*mask[...,None]
dest=R/'assets/actors/scout_weathered_skin_v111.png';Image.fromarray(np.uint8(np.clip(out*255+.5,0,255))).save(dest,optimize=True)
# Fine non-directional low-amplitude skin detail baked as tangent normal.
# Use same mask and no deep relief from painted color edges.
height=(noise(96,96)*.055+noise(300,300)*.025+rng.normal(0,.004,(h,w)))
dx=(np.roll(height,-1,1)-np.roll(height,1,1))*2.4*mask
dy=(np.roll(height,-1,0)-np.roll(height,1,0))*2.4*mask
n=np.stack([-dx,dy,np.ones_like(dx)],-1);n=n/np.linalg.norm(n,axis=2,keepdims=True)
Image.fromarray(np.uint8(np.clip((n*.5+.5)*255+.5,0,255))).resize((512,512),Image.Resampling.LANCZOS).save(R/'assets/actors/scout_skin_pores_v111.png',optimize=True)
print(dest,dest.stat().st_size)
